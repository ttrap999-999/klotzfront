// Prüft die Zugriffsregeln gegen ein Supabase mit eingespieltem Schema (nur für Testprojekte!).
// SUPABASE_URL=... SUPABASE_KEY=... DB_URL=... node --test tests/rls.test.mjs
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { randomUUID } from 'node:crypto'
import { before, test } from 'node:test'
import { createClient } from '@supabase/supabase-js'

const { SUPABASE_URL: url, SUPABASE_KEY: key, DB_URL } = process.env
const sql = (q) => execFileSync('psql', [DB_URL, '-Atqc', q]).toString().trim()
const jahr = (n) => `${new Date().getFullYear() - n}-01-01`
async function person(alter = 30, eltern = false) {
  const db = createClient(url, key, { auth: { persistSession: false } })
  const { data, error } = await db.auth.signInAnonymously()
  assert.ifError(error)
  const id = data.user.id, name = 't' + id.replaceAll('-', '').slice(0, 18)
  const r = await db.rpc('create_profile', { p_username: name, p_display_name: name, p_birthdate: jahr(alter), p_parental_consent: eltern })
  return { db, id, name, error: r.error }
}
const film = new Blob([new Uint8Array(2000)], { type: 'video/mp4' })
async function video(p, visibility = 'public') {
  const id = randomUUID(), pfad = `${p.id}/${id}.mp4`
  assert.ifError((await p.db.storage.from('videos').upload(pfad, film, { contentType: 'video/mp4' })).error)
  const { error } = await p.db.from('videos').insert({ id, user_id: p.id, video_path: pfad, cover_path: `${p.id}/${id}.jpg`, description: 'x', hashtags: ['Test', 'test', 'Ä b'], visibility, duration: 5 })
  assert.ifError(error)
  return { id, pfad }
}
const sieht = async (p, tabelle, spalte, wert) => (await p.db.from(tabelle).select('*').eq(spalte, wert)).data?.length ?? 0
const verboten = async (r, text) => assert.ok((await r).error, text)
let a, b, c, admin
before(async () => {
  ;[a, b, c, admin] = await Promise.all([person(), person(), person(), person()])
  sql(`update public.profiles set is_admin = true where id = '${admin.id}'`)
})

test('ohne Anmeldung ist nichts lesbar', async () => {
  const db = createClient(url, key)
  for (const t of ['profiles', 'profile_details', 'videos', 'likes', 'saves', 'views', 'comments', 'follows', 'blocks', 'messages', 'notifications', 'reports']) await verboten(db.from(t).select('*'), t)
  await verboten(db.rpc('search_hashtags', { p_query: '' }))
})
test('Alter: unter 13 nie, unter 16 nur mit Eltern, unter 18 privat', async () => {
  assert.ok((await person(10, true)).error)
  assert.ok((await person(14)).error)
  const k = await person(14, true)
  assert.ifError(k.error)
  assert.equal((await k.db.from('profiles').select('is_private').eq('id', k.id).single()).data.is_private, true)
  assert.equal(await sieht(a, 'profile_details', 'user_id', k.id), 0)
  await verboten(k.db.from('profile_details').update({ birthdate: '1980-01-01' }).eq('user_id', k.id))
  await verboten(a.db.from('messages').insert({ sender_id: a.id, recipient_id: k.id, body: 'hi' }), 'Fremde an Minderjährige')
  await k.db.from('profiles').update({ is_private: false }).eq('id', k.id)
  await verboten(a.db.from('messages').insert({ sender_id: a.id, recipient_id: k.id, body: 'hi' }), 'auch bei öffentlichem Konto')
  assert.ifError((await k.db.from('follows').insert({ follower_id: k.id, followee_id: a.id })).error)
  assert.ifError((await a.db.from('messages').insert({ sender_id: a.id, recipient_id: k.id, body: 'hi' })).error)
})
test('Adminrecht, Zähler und Sperre sind nicht selbst änderbar', async () => {
  await verboten(a.db.from('profiles').update({ is_admin: true }).eq('id', a.id))
  await verboten(a.db.from('profiles').update({ followers_count: 999 }).eq('id', a.id))
  await verboten(a.db.rpc('admin_set_ban', { p_user: b.id, p_banned: true, p_reason: 'x' }))
  await a.db.from('profiles').update({ bio: 'gehackt' }).eq('id', b.id)
  assert.equal((await b.db.from('profiles').select('bio').eq('id', b.id).single()).data.bio, '')
  const v = await video(a)
  await verboten(a.db.from('videos').update({ likes_count: 99 }).eq('id', v.id))
  await verboten(b.db.from('videos').insert({ user_id: a.id, video_path: `${a.id}/x`, cover_path: `${a.id}/x`, duration: 1 }), 'im Namen anderer')
  assert.deepEqual((await a.db.from('videos').select('hashtags').eq('id', v.id).single()).data.hashtags.sort(), ['test', 'äb'])
})
test('private Videos und fremde Dateien bleiben zu', async () => {
  const v = await video(a, 'private')
  assert.equal(await sieht(a, 'videos', 'id', v.id), 1)
  assert.equal(await sieht(b, 'videos', 'id', v.id), 0)
  assert.equal(await sieht(admin, 'videos', 'id', v.id), 0)
  await verboten(b.db.storage.from('videos').createSignedUrl(v.pfad, 60), 'fremde private Datei')
  await verboten(b.db.from('videos').insert({ user_id: b.id, video_path: v.pfad, cover_path: v.pfad, duration: 1 }), 'fremden Pfad freischalten')
  await verboten(b.db.from('likes').insert({ user_id: b.id, video_id: v.id }))
  await verboten(b.db.from('comments').insert({ user_id: b.id, video_id: v.id, body: 'x' }))
  await verboten(b.db.storage.from('videos').upload(`${a.id}/boese.mp4`, film, { contentType: 'video/mp4' }))
  const o = await video(a)
  assert.ifError((await b.db.storage.from('videos').createSignedUrl(o.pfad, 60)).error)
  await b.db.storage.from('videos').remove([o.pfad])
  assert.ifError((await a.db.storage.from('videos').createSignedUrl(o.pfad, 60)).error)
  await verboten(a.db.storage.from('videos').upload(`${a.id}/x.html`, new Blob(['<script>']), { contentType: 'text/html' }))
})
test('privates Konto: erst nach Annahme sichtbar, niemand nimmt sich selbst an', async () => {
  const p = await person()
  await p.db.from('profiles').update({ is_private: true }).eq('id', p.id)
  const v = await video(p)
  assert.equal(await sieht(b, 'videos', 'id', v.id), 0)
  await verboten(b.db.from('follows').insert({ follower_id: b.id, followee_id: p.id, status: 'accepted' }))
  await b.db.from('follows').insert({ follower_id: b.id, followee_id: p.id })
  await b.db.from('follows').update({ status: 'accepted' }).eq('follower_id', b.id)
  assert.equal(await sieht(b, 'videos', 'id', v.id), 0)
  await p.db.from('follows').update({ status: 'accepted' }).eq('follower_id', b.id)
  assert.equal(await sieht(b, 'videos', 'id', v.id), 1)
  assert.equal(await sieht(c, 'follows', 'followee_id', p.id), 0)
  const { data } = await p.db.from('profiles').select('followers_count').eq('id', p.id).single()
  assert.equal(data.followers_count, 1)
  assert.equal((await b.db.from('notifications').select('*').eq('type', 'follow_accepted')).data.length, 1)
})
test('Zähler, Mitteilungen und Antworten', async () => {
  const v = await video(a)
  await b.db.from('likes').insert({ user_id: b.id, video_id: v.id })
  await b.db.from('saves').insert({ user_id: b.id, video_id: v.id })
  await b.db.from('views').insert({ user_id: b.id, video_id: v.id, seconds: 4 })
  const k = (await b.db.from('comments').insert({ user_id: b.id, video_id: v.id, body: 'hey' }).select().single()).data
  await c.db.from('comments').insert({ user_id: c.id, video_id: v.id, body: 'du', parent_id: k.id })
  const x = (await a.db.from('videos').select('*').eq('id', v.id).single()).data
  assert.deepEqual([x.likes_count, x.saves_count, x.views_count, Number(x.watch_seconds), x.comments_count], [1, 1, 1, 4, 2])
  assert.equal(await sieht(a, 'likes', 'video_id', v.id), 0)
  assert.deepEqual((await a.db.from('notifications').select('type').eq('video_id', v.id)).data.map((n) => n.type).sort(), ['comment', 'comment', 'like'])
  assert.deepEqual((await b.db.from('notifications').select('type').eq('video_id', v.id)).data.map((n) => n.type), ['reply'])
  await verboten(b.db.from('notifications').insert({ user_id: a.id, type: 'like' }))
  await c.db.from('comments').delete().eq('id', k.id)
  assert.equal(await sieht(b, 'comments', 'id', k.id), 1)
  await a.db.from('comments').delete().eq('id', k.id)
  assert.equal((await a.db.from('videos').select('comments_count').eq('id', v.id).single()).data.comments_count, 0)
  await b.db.from('likes').delete().eq('video_id', v.id)
  assert.equal((await a.db.from('videos').select('likes_count').eq('id', v.id).single()).data.likes_count, 0)
})
test('Nachrichten: nur Beteiligte, nicht fälschbar, nicht nachträglich änderbar', async () => {
  const m = (await a.db.from('messages').insert({ sender_id: a.id, recipient_id: b.id, body: 'geheim' }).select().single()).data
  assert.equal(await sieht(b, 'messages', 'id', m.id), 1)
  assert.equal(await sieht(c, 'messages', 'id', m.id), 0)
  assert.equal(await sieht(admin, 'messages', 'id', m.id), 0)
  await verboten(c.db.from('messages').insert({ sender_id: a.id, recipient_id: b.id, body: 'falsch' }))
  await verboten(b.db.from('messages').update({ body: 'anders' }).eq('id', m.id))
  await verboten(a.db.from('messages').insert({ sender_id: a.id, recipient_id: b.id, body: '  ' }))
})
test('Blockieren trennt in beide Richtungen', async () => {
  const [p, q] = await Promise.all([person(), person()])
  const v = await video(p)
  await q.db.from('follows').insert({ follower_id: q.id, followee_id: p.id })
  await p.db.from('blocks').insert({ user_id: p.id, blocked_id: q.id })
  assert.equal(await sieht(q, 'videos', 'id', v.id), 0)
  assert.equal(await sieht(q, 'profiles', 'id', p.id), 0)
  assert.equal(await sieht(q, 'blocks', 'blocked_id', q.id), 0)
  assert.equal(await sieht(p, 'follows', 'follower_id', q.id), 0)
  for (const [x, y] of [[p, q], [q, p]]) await verboten(x.db.from('messages').insert({ sender_id: x.id, recipient_id: y.id, body: 'x' }))
  await verboten(q.db.from('follows').insert({ follower_id: q.id, followee_id: p.id }))
})
test('Melden, löschen, sperren', async () => {
  const p = await person()
  const v = await video(p)
  await b.db.from('reports').insert({ reporter_id: b.id, target_type: 'video', target_id: v.id, reason: 'Spam' })
  await verboten(b.db.from('reports').insert({ reporter_id: b.id, target_type: 'video', target_id: v.id, reason: 'Spam' }), 'doppelt')
  assert.equal(await sieht(p, 'reports', 'target_id', v.id), 0)
  assert.equal(await sieht(admin, 'reports', 'target_id', v.id), 1)
  await b.db.from('videos').delete().eq('id', v.id)
  assert.equal(await sieht(p, 'videos', 'id', v.id), 1)
  assert.equal((await admin.db.storage.from('videos').remove([v.pfad])).data.length, 1)
  await admin.db.from('videos').delete().eq('id', v.id)
  assert.equal(await sieht(p, 'videos', 'id', v.id), 0)
  assert.equal((await p.db.from('notifications').select('*').eq('type', 'video_removed')).data.length, 1)
  const w = await video(p)
  assert.ifError((await admin.db.rpc('admin_set_ban', { p_user: p.id, p_banned: true, p_reason: 'Spam' })).error)
  assert.equal(await sieht(b, 'profiles', 'id', p.id), 0)
  assert.equal(await sieht(b, 'videos', 'id', w.id), 0)
  await verboten(p.db.from('comments').insert({ user_id: p.id, video_id: w.id, body: 'x' }))
  await verboten(p.db.from('messages').insert({ sender_id: p.id, recipient_id: b.id, body: 'x' }))
  await verboten(admin.db.rpc('admin_set_ban', { p_user: admin.id, p_banned: true, p_reason: '' }), 'sich selbst')
})
test('Bremse gegen Spam', async () => {
  const p = await person()
  const v = await video(p)
  const r = []
  for (let i = 0; i < 22; i++) r.push((await p.db.from('comments').insert({ user_id: p.id, video_id: v.id, body: 'x' })).error)
  assert.equal(r.filter(Boolean).length, 2)
})
test('Konto löschen entfernt alles', async () => {
  const p = await person()
  const v = await video(p), w = await video(a)
  await p.db.from('likes').insert({ user_id: p.id, video_id: w.id })
  await p.db.from('comments').insert({ user_id: p.id, video_id: w.id, body: 'x' })
  await p.db.from('messages').insert({ sender_id: p.id, recipient_id: a.id, body: 'x' })
  await p.db.from('follows').insert({ follower_id: p.id, followee_id: a.id })
  const vorher = (await a.db.from('profiles').select('followers_count').eq('id', a.id).single()).data.followers_count
  await p.db.storage.from('videos').remove([v.pfad])
  assert.ifError((await p.db.rpc('delete_my_account')).error)
  assert.equal(sql(`select (select count(*) from auth.users where id='${p.id}') + (select count(*) from public.profiles where id='${p.id}') + (select count(*) from public.videos where user_id='${p.id}') + (select count(*) from public.messages where sender_id='${p.id}') + (select count(*) from storage.objects where name like '${p.id}/%')`), '0')
  const x = (await a.db.from('videos').select('likes_count, comments_count').eq('id', w.id).single()).data
  assert.deepEqual(x, { likes_count: 0, comments_count: 0 })
  assert.equal((await a.db.from('profiles').select('followers_count').eq('id', a.id).single()).data.followers_count, vorher - 1)
})
