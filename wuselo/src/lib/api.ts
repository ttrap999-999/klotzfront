import { empfehle } from './empfehlung'
import { LocalStore } from './local-store'
import { OnlineStore } from './online-store'
import type { Comment, FollowRow, MessageRow, NotificationRow, Profile, ReportRow, Store, TargetType, Video, VideoRow, Visibility } from './types'

const url = process.env.NEXT_PUBLIC_SUPABASE_URL
const key = process.env.NEXT_PUBLIC_SUPABASE_KEY

let instance: Store | undefined
export const store = () => (instance ??= url && key ? new OnlineStore(url, key) : new LocalStore())
export const localStore = () => (store() instanceof LocalStore ? (store() as LocalStore) : null)

/** Übersetzt technische Fehler in verständliche Sätze. */
export function fehlertext(e: unknown): string {
  const x = e as { message?: string; code?: string; name?: string }
  const m = x?.message ?? ''
  if (x?.code === '23505' && m.includes('username')) return 'Dieser Nutzername ist schon vergeben.'
  if (x?.code === '23514' && m.includes('username')) return 'Der Nutzername braucht 3 bis 24 Zeichen: Kleinbuchstaben, Zahlen, Punkt, Unterstrich.'
  if (x?.code === '42501' || m.includes('row-level security')) return 'Das ist nicht erlaubt.'
  if (m.includes('Anonymous sign-ins are disabled')) return 'In Supabase ist "Anonymous sign-ins" noch ausgeschaltet.'
  if (/failed to fetch|networkerror|load failed|fetch failed/i.test(m)) return 'Keine Verbindung. Prüfe dein Internet und versuche es noch einmal.'
  if (m.includes('exceeded the maximum allowed size')) return 'Das Video ist zu groß. Kürze es und versuche es noch einmal.'
  // P0001: Meldungen aus unseren eigenen Datenbankfunktionen
  if (x?.name === 'Meldung' || x?.code === 'P0001') return m
  console.error(e)
  return 'Das hat nicht geklappt. Versuche es noch einmal.'
}

const byId = <T extends { id: string }>(rows: T[]) => new Map(rows.map((r) => [r.id, r]))
const uniq = (a: (string | null | undefined)[]) => [...new Set(a.filter((x): x is string => !!x))]

// ── Profile ──
export const profilVon = async (eq: { id: string } | { username: string }) => (await store().select('profiles', { eq }))[0] as Profile | undefined
export const profile = async (ids: string[]) => byId(await store().select('profiles', { in: { id: uniq(ids) } }))
export const sucheProfile = (text: string) => store().select('profiles', { search: { columns: ['username', 'display_name'], text }, limit: 30, order: 'followers_count' })

export async function speichereProfil(me: Profile, patch: Partial<Profile>, bild?: Blob | null) {
  const s = store()
  const p = { ...patch }
  if (bild) {
    p.avatar_path = `${me.id}/${crypto.randomUUID()}.jpg`
    await s.upload('avatars', p.avatar_path, bild)
  } else if (bild === null) p.avatar_path = null
  await s.update('profiles', { id: me.id }, p)
  if (bild !== undefined && me.avatar_path) await s.removeFiles('avatars', [me.avatar_path]).catch(() => {})
}

// ── Videos ──
export async function ergaenze(rows: VideoRow[], me: string): Promise<Video[]> {
  if (!rows.length) return []
  const s = store()
  const ids = rows.map((r) => r.id)
  const [people, likes, saves, urls] = await Promise.all([
    profile(rows.map((r) => r.user_id)),
    s.select('likes', { eq: { user_id: me }, in: { video_id: ids } }),
    s.select('saves', { eq: { user_id: me }, in: { video_id: ids } }),
    s.urls('videos', rows.flatMap((r) => [r.video_path, r.cover_path])),
  ])
  const liked = new Set(likes.map((l) => l.video_id)), saved = new Set(saves.map((l) => l.video_id))
  return rows.flatMap((r) => {
    const author = people.get(r.user_id)
    return author ? [{ ...r, author, liked: liked.has(r.id), saved: saved.has(r.id), videoUrl: urls[r.video_path], coverUrl: urls[r.cover_path] }] : []
  })
}

export async function fuerDich(me: string): Promise<VideoRow[]> {
  const s = store()
  const [videos, likes, saves, views, folge] = await Promise.all([
    s.select('videos', { eq: { visibility: 'public' }, order: 'created_at', limit: 200 }),
    s.select('likes', { eq: { user_id: me }, order: 'created_at', limit: 100 }),
    s.select('saves', { eq: { user_id: me }, order: 'created_at', limit: 100 }),
    s.select('views', { eq: { user_id: me }, order: 'created_at', limit: 300 }),
    s.select('follows', { eq: { follower_id: me, status: 'accepted' } }),
  ])
  const known = byId(videos)
  const fehlt = uniq([...likes, ...saves, ...views].map((l) => l.video_id)).filter((id) => !known.has(id)).slice(0, 100)
  for (const v of await s.select('videos', { in: { id: fehlt } })) known.set(v.id, v)
  return empfehle(videos, {
    ich: me,
    gemocht: [...likes, ...saves].flatMap((l) => known.get(l.video_id) ?? []),
    gesehen: views.flatMap((v) => { const video = known.get(v.video_id); return video ? [{ video, seconds: v.seconds }] : [] }),
    folge: new Set(folge.map((f) => f.followee_id)),
  })
}
export async function folgeIch(me: string): Promise<VideoRow[]> {
  const f = await store().select('follows', { eq: { follower_id: me, status: 'accepted' } })
  return store().select('videos', { in: { user_id: f.map((x) => x.followee_id) }, eq: { visibility: 'public' }, order: 'created_at', limit: 200 })
}
export const videosVon = (user: string) => store().select('videos', { eq: { user_id: user }, order: 'created_at', limit: 200 })
export const videosMitTag = (tag: string) => store().select('videos', { contains: { hashtags: [tag] }, eq: { visibility: 'public' }, order: 'likes_count', limit: 100 })
export const sucheVideos = (text: string) => store().select('videos', { search: { columns: ['description', 'music_title'], text }, eq: { visibility: 'public' }, order: 'likes_count', limit: 60 })
export async function markierte(art: 'likes' | 'saves', me: string) {
  const m = await store().select(art, { eq: { user_id: me }, order: 'created_at', limit: 100 })
  const v = byId(await store().select('videos', { in: { id: m.map((x) => x.video_id) } }))
  return m.flatMap((x) => v.get(x.video_id) ?? [])
}
export const setzeMarke = (art: 'likes' | 'saves', me: string, video: string, an: boolean) =>
  an ? store().insert(art, { user_id: me, video_id: video }).catch(ignoriereDoppelt) : store().remove(art, { user_id: me, video_id: video })
const ignoriereDoppelt = (e: { code?: string }) => { if (e?.code !== '23505') throw e }

export const zaehleWiedergabe = (me: string, video: string, seconds: number) =>
  store().insert('views', { user_id: me, video_id: video, seconds: Math.min(Math.round(seconds * 10) / 10, 600) }).catch(() => {})

export const findeHashtags = (text: string) =>
  uniq((text.match(/#[\p{L}\p{N}_]+/gu) ?? []).map((t) => t.slice(1).toLowerCase())).slice(0, 10)

export async function veroeffentliche(me: string, d: { video: Blob; cover: Blob; duration: number; description: string; hashtags: string[]; visibility: Visibility; music_title: string | null }) {
  const s = store()
  const id = crypto.randomUUID()
  const video_path = `${me}/${id}.${d.video.type.includes('mp4') ? 'mp4' : 'webm'}`
  const cover_path = `${me}/${id}.jpg`
  try {
    await Promise.all([s.upload('videos', video_path, d.video), s.upload('videos', cover_path, d.cover)])
    await s.insert('videos', {
      id, user_id: me, video_path, cover_path, duration: Math.round(d.duration * 100) / 100, description: d.description,
      hashtags: d.hashtags, visibility: d.visibility, music_title: d.music_title,
    })
  } catch (e) {
    await s.removeFiles('videos', [video_path, cover_path]).catch(() => {})
    throw e
  }
  return id
}
export const aendereVideo = (id: string, p: { description: string; hashtags: string[]; visibility: Visibility }) => store().update('videos', { id }, p)
export async function loescheVideo(v: VideoRow) {
  if (!v.video_path.startsWith('/')) await store().removeFiles('videos', [v.video_path, v.cover_path])
  await store().remove('videos', { id: v.id })
}

// ── Kommentare ──
export async function kommentare(video: string): Promise<Comment[]> {
  const rows = await store().select('comments', { eq: { video_id: video }, order: 'created_at', ascending: true, limit: 500 })
  const people = await profile(rows.map((r) => r.user_id))
  return rows.flatMap((r) => { const author = people.get(r.user_id); return author ? [{ ...r, author }] : [] })
}
export const kommentiere = (me: string, video: string, body: string, parent: string | null) =>
  store().insert('comments', { user_id: me, video_id: video, body: body.trim(), parent_id: parent })

// ── Folgen und blockieren ──
export const beziehung = async (me: string, other: string) => {
  const [f, b] = await Promise.all([
    store().select('follows', { eq: { follower_id: me, followee_id: other } }), store().select('blocks', { eq: { user_id: me, blocked_id: other } }),
  ])
  return { folge: (f[0]?.status ?? null) as FollowRow['status'] | null, blockiert: b.length > 0 }
}
export const folge = (me: string, other: string) => store().insert('follows', { follower_id: me, followee_id: other }).catch(ignoriereDoppelt)
export const entfolge = (me: string, other: string) => store().remove('follows', { follower_id: me, followee_id: other })
export const nimmAn = (me: string, follower: string) => store().update('follows', { follower_id: follower, followee_id: me }, { status: 'accepted' })
export async function folgeListe(me: string, art: 'follower' | 'folge') {
  const rows = await store().select('follows', { eq: { [art === 'follower' ? 'followee_id' : 'follower_id']: me, status: 'accepted' }, order: 'created_at' })
  const ids = rows.map((r) => (art === 'follower' ? r.follower_id : r.followee_id))
  const p = await profile(ids)
  return ids.flatMap((id) => p.get(id) ?? [])
}
export const blockiere = (me: string, other: string) => store().insert('blocks', { user_id: me, blocked_id: other }).catch(ignoriereDoppelt)
export const entblocke = (me: string, other: string) => store().remove('blocks', { user_id: me, blocked_id: other })
export async function blockierte(me: string) {
  const rows = await store().select('blocks', { eq: { user_id: me } })
  return [...(await profile(rows.map((r) => r.blocked_id))).values()]
}

// ── Nachrichten und Mitteilungen ──
export type Unterhaltung = { person: Profile; letzte: MessageRow; ungelesen: number }
export async function unterhaltungen(me: string): Promise<Unterhaltung[]> {
  const rows = await store().select('messages', { order: 'created_at', limit: 1000 })
  const map = new Map<string, { letzte: MessageRow; ungelesen: number }>()
  for (const m of rows) {
    const other = m.sender_id === me ? m.recipient_id : m.sender_id
    const u = map.get(other) ?? { letzte: m, ungelesen: 0 }
    if (m.recipient_id === me && !m.read_at) u.ungelesen++
    map.set(other, u)
  }
  const people = await profile([...map.keys()])
  return [...map].flatMap(([id, u]) => { const person = people.get(id); return person ? [{ person, ...u }] : [] })
}
export const nachrichten = async (other: string) =>
  (await store().select('messages', { anyEq: { sender_id: other, recipient_id: other }, order: 'created_at', limit: 300 })).reverse()
export const sende = (me: string, to: string, body: string, video: string | null = null) =>
  store().insert('messages', { sender_id: me, recipient_id: to, body: body.trim(), video_id: video })
export const alsGelesen = (me: string, from: string) =>
  store().update('messages', { recipient_id: me, sender_id: from, read_at: null }, { read_at: new Date().toISOString() })

export type Mitteilung = NotificationRow & { actor: Profile | null; coverUrl: string | null }
export async function mitteilungen(me: string): Promise<Mitteilung[]> {
  const rows = await store().select('notifications', { eq: { user_id: me }, order: 'created_at', limit: 100 })
  const [people, videos] = await Promise.all([profile(rows.map((r) => r.actor_id ?? '')), store().select('videos', { in: { id: uniq(rows.map((r) => r.video_id)) } })])
  const urls = await store().urls('videos', videos.map((v) => v.cover_path))
  const covers = new Map(videos.map((v) => [v.id, urls[v.cover_path]]))
  return rows.filter((r) => !r.actor_id || people.has(r.actor_id))
    .map((r) => ({ ...r, actor: people.get(r.actor_id ?? '') ?? null, coverUrl: covers.get(r.video_id ?? '') ?? null }))
}
export async function ungelesen(me: string) {
  const [m, n] = await Promise.all([
    store().select('messages', { eq: { recipient_id: me, read_at: null }, limit: 100 }), store().select('notifications', { eq: { user_id: me, read_at: null }, limit: 100 }),
  ])
  return { nachrichten: m.length, mitteilungen: n.length }
}
export const mitteilungenGelesen = (me: string) => store().update('notifications', { user_id: me, read_at: null }, { read_at: new Date().toISOString() })

// ── Melden und Moderation ──
export const melde = (me: string, target_type: TargetType, target_id: string, reason: string, details: string) =>
  store().insert('reports', { reporter_id: me, target_type, target_id, reason, details }).catch(ignoriereDoppelt)

export type Fall = { key: string; type: TargetType; targetId: string; meldungen: ReportRow[]; video?: Video; comment?: Comment; person?: Profile }
export async function faelle(me: string, status: 'open' | 'closed'): Promise<Fall[]> {
  const s = store()
  const rows = await s.select('reports', { eq: { status }, order: 'created_at', limit: 300 })
  const ids = (t: TargetType) => uniq(rows.filter((r) => r.target_type === t).map((r) => r.target_id))
  const [v, c] = await Promise.all([s.select('videos', { in: { id: ids('video') } }), s.select('comments', { in: { id: ids('comment') } })])
  const [videos, people] = await Promise.all([ergaenze(v, me), profile([...ids('profile'), ...c.map((x) => x.user_id)])])
  const vm = byId(videos), cm = byId(c)
  const out = new Map<string, Fall>()
  for (const r of rows) {
    const k = `${r.target_type}:${r.target_id}`
    if (!out.has(k)) {
      const video = vm.get(r.target_id), com = cm.get(r.target_id)
      const author = com && people.get(com.user_id)
      out.set(k, {
        key: k, type: r.target_type, targetId: r.target_id, meldungen: [], video, comment: com && author ? { ...com, author } : undefined,
        person: r.target_type === 'profile' ? people.get(r.target_id) : video?.author ?? author,
      })
    }
    out.get(k)!.meldungen.push(r)
  }
  return [...out.values()]
}
export const schliesse = (f: Fall) => store().update('reports', { target_type: f.type, target_id: f.targetId, status: 'open' }, { status: 'closed' })
