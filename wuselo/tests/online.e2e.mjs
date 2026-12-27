// Zwei Handys gegen ein echtes Supabase. URL=... DB_URL=... node tests/online.e2e.mjs
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import path from 'node:path'
import { AUS, aktiv, handy, profil, pruefe, schluss, spielt, start, testvideo } from './hilfe.mjs'
const { URL = 'http://localhost:3001', DB_URL } = process.env
const sql = (q) => execFileSync('psql', [DB_URL, '-Atqc', q]).toString().trim()
const film = testvideo('quer.webm', 4, '640x360')
const n = Date.now().toString(36)
const b = await start()
const [a, c] = [await handy(b), await handy(b)]
const blatt = (p) => p.locator('dialog.blatt')
const toast = (p, t) => p.getByRole('status').getByText(t).waitFor()
let link = ''

await pruefe('Beide legen ein Profil an', async () => {
  await a.goto(URL); await profil(a, `ada_${n}`)
  await c.goto(URL)
  await c.getByLabel('Dein Name bei Wuselo').fill(`ada_${n}`)
  await c.getByLabel('Tag').fill('1'); await c.getByLabel('Monat').fill('1'); await c.getByLabel('Jahr').fill('1990'); await c.getByText('Ich halte mich an die').click({ position: { x: 5, y: 5 } })
  await c.getByRole('button', { name: 'Loswuseln' }).click(); await c.getByText('schon vergeben').waitFor()
  await c.getByLabel('Dein Name bei Wuselo').fill(`cem_${n}`); await c.getByRole('button', { name: 'Loswuseln' }).click(); await c.getByRole('navigation').waitFor()
  await a.reload(); await a.getByRole('navigation').waitFor()
})
await pruefe('Video hochladen, Profilbild', async () => {
  await a.goto(URL + '/neu'); await a.getByLabel('Videodatei').setInputFiles(film); await a.getByRole('button', { name: 'Weiter', exact: true }).click()
  await a.getByLabel(/^Beschreibung/).fill(`Online ${n} #tag${n}`); await a.getByRole('button', { name: 'Veröffentlichen' }).click(); await a.getByText('Dein Video ist da!').waitFor({ timeout: 40000 })
  await a.goto(URL + '/bearbeiten'); await a.getByLabel('Profilbild').setInputFiles(path.resolve(AUS, '../public/demo/aquarium.jpg')); await a.getByAltText('Neues Profilbild').waitFor(); await a.getByRole('button', { name: 'Speichern' }).click()
  await a.waitForFunction(() => [...document.querySelectorAll('main img')].some((i) => i.src.includes('/avatars/') && i.naturalWidth === 320))
})
await pruefe('Anderes Handy: Feed, liken, folgen, kommentieren in Echtzeit', async () => {
  await c.goto(URL + `/tag?t=tag${n}`); await c.locator('main a').click(); await spielt(c); await c.waitForTimeout(700)
  await a.goto(URL + '/profil'); await a.getByRole('link', { name: new RegExp(`Online ${n}`) }).click(); await aktiv(a).getByRole('button', { name: /^Kommentare/ }).click(); await a.waitForTimeout(1200)
  await aktiv(c).getByRole('button', { name: /^Gefällt mir/ }).click(); await aktiv(c).getByRole('button', { name: /folgen$/ }).click()
  await aktiv(c).getByRole('button', { name: /^Kommentare/ }).click(); await blatt(c).getByLabel('Kommentar schreiben').fill('Hallo von Cem'); await blatt(c).getByRole('button', { name: 'Kommentar senden' }).click()
  await blatt(a).getByText('Hallo von Cem').waitFor()
  await blatt(a).locator('li').getByRole('button', { name: 'Antworten' }).click(); await blatt(a).getByLabel('Kommentar schreiben').fill('Hallo Cem'); await blatt(a).getByRole('button', { name: 'Kommentar senden' }).click()
  await blatt(c).getByText('Hallo Cem').waitFor(); await blatt(c).getByRole('button', { name: 'Schließen' }).click()
  link = new globalThis.URL(c.url()).searchParams.get('id')
})
await pruefe('"Für dich" und "Folge ich" zeigen das Video', async () => {
  await c.goto(URL); await spielt(c); await c.getByRole('tab', { name: 'Folge ich' }).click(); await c.getByText(`Online ${n}`).first().waitFor(); await spielt(c)
  await c.screenshot({ path: path.join(AUS, '30-online-feed.png') })
})
await pruefe('Link teilen', async () => {
  await aktiv(c).getByRole('button', { name: 'Teilen' }).click(); await blatt(c).getByRole('button', { name: 'Link kopieren' }).click(); await toast(c, 'Link kopiert')
  assert.match(await c.evaluate(() => navigator.clipboard.readText()), /\/video\?id=/)
})
await pruefe('Mitteilungen und Chat in Echtzeit', async () => {
  await a.goto(URL + '/postfach'); await a.getByRole('tab', { name: /Mitteilungen/ }).click(); for (const t of ['gefällt dein Video', 'folgt dir jetzt', 'hat kommentiert']) await a.getByText(t).waitFor()
  await a.goto(URL + `/chat?u=cem_${n}`); await a.getByLabel('Nachricht', { exact: true }).waitFor(); await c.goto(URL + '/suche'); await c.getByRole('navigation').waitFor(); await c.waitForTimeout(1200)
  await a.getByLabel('Nachricht', { exact: true }).fill('Ping'); await a.getByRole('button', { name: 'Senden' }).click(); await a.locator('main').getByText('Ping').waitFor()
  await c.getByRole('button', { name: /Postfach, \d+ neu/ }).waitFor()
  await c.goto(URL + `/chat?u=ada_${n}`); await c.getByText('Ping').waitFor(); await a.getByText('Gelesen').waitFor()
  await c.getByLabel('Nachricht', { exact: true }).fill('Pong'); await c.getByRole('button', { name: 'Senden' }).click(); await a.locator('main').getByText('Pong').waitFor()
})
await pruefe('Privates Video und privates Konto sind für andere zu', async () => {
  await a.goto(URL + `/video?id=${link}`); await aktiv(a).getByRole('button', { name: 'Mehr', exact: true }).click(); await blatt(a).getByRole('button', { name: /Sichtbarkeit/ }).click(); await blatt(a).getByRole('radio', { name: 'Nur ich' }).click(); await blatt(a).getByRole('button', { name: 'Speichern' }).click(); await toast(a, 'Gespeichert')
  await c.goto(URL + `/video?id=${link}`); await c.getByText('Video nicht gefunden').waitFor()
  await aktiv(a).getByRole('button', { name: 'Mehr', exact: true }).click(); await blatt(a).getByRole('button', { name: /Sichtbarkeit/ }).click(); await blatt(a).getByRole('radio', { name: 'Öffentlich' }).click(); await blatt(a).getByRole('button', { name: 'Speichern' }).click(); await aktiv(a).getByText('Nur du').waitFor({ state: 'detached' })
})
await pruefe('Melden, Admin löscht samt Datei und sperrt', async () => {
  await a.goto(URL + '/admin'); await a.getByText('Nur für Admins').waitFor()
  await a.goto(URL + `/video?id=${link}`); await spielt(a)
  await c.goto(URL + `/video?id=${link}`); await aktiv(c).getByRole('button', { name: 'Mehr', exact: true }).click(); await blatt(c).getByRole('button', { name: 'Video melden' }).click(); await c.getByLabel('Spam oder Betrug').check(); await c.getByRole('button', { name: 'Meldung senden' }).click(); await toast(c, 'Danke')
  sql(`update public.profiles set is_admin = true where username = 'cem_${n}'`)
  await c.goto(URL + '/admin'); const fall = c.locator('main li', { hasText: `ada_${n}` }).first(); await fall.getByRole('button', { name: 'Video löschen' }).click(); await blatt(c).getByRole('button', { name: 'Löschen' }).click(); await toast(c, 'Gelöscht')
  assert.equal(sql(`select count(*) from storage.objects where name like '%${link}%'`), '0')
  await a.goto(URL + '/postfach'); await a.getByRole('tab', { name: /Mitteilungen/ }).click(); await a.getByText('dein Video entfernt').waitFor()
  await c.goto(URL + `/admin?u=ada_${n}`); await c.getByRole('button', { name: 'Sperren', exact: true }).click(); await blatt(c).getByLabel(/Grund/).fill('Test'); await blatt(c).getByRole('button', { name: 'Sperren' }).click(); await toast(c, 'Gesperrt')
  await a.goto(URL); await a.getByText('Grund: Test').waitFor()
})
await pruefe('Konto löschen, auch als Gesperrte', async () => {
  await a.getByRole('button', { name: 'Profil und Daten löschen' }).click(); await a.getByRole('button', { name: 'Wirklich alles löschen' }).click(); await a.getByRole('button', { name: 'Loswuseln' }).waitFor()
  await c.goto(URL + '/einstellungen'); await c.getByRole('button', { name: /Profil und alle Daten/ }).click(); await blatt(c).getByRole('button', { name: 'Alles endgültig löschen' }).click(); await c.getByRole('button', { name: 'Loswuseln' }).waitFor()
  assert.equal(sql(`select count(*) from public.profiles where username like '%_${n}'`), '0')
})
await pruefe('Ohne Netz verständliche Meldung', async () => {
  await a.goto(URL); await a.evaluate(() => navigator.serviceWorker.ready); await a.route('**/auth/v1/**', (r) => r.abort())
  await a.getByLabel('Tag').fill('1'); await a.getByLabel('Monat').fill('1'); await a.getByLabel('Jahr').fill('1990'); await a.getByText('Ich halte mich an die').click({ position: { x: 5, y: 5 } }); await a.getByRole('button', { name: 'Loswuseln' }).click(); await a.getByText('Keine Verbindung').waitFor()
})
await pruefe('Keine unerwarteten Fehler', async () => {
  const f = [...a.fehler, ...c.fehler].filter((x) => !/rpc\/create_profile|ERR_FAILED|ERR_ABORTED|v1\/logout/.test(x)); assert.deepEqual(f, [])
})
await b.close()
schluss()
