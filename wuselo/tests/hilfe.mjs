import { execFileSync } from 'node:child_process'
import { existsSync, mkdirSync } from 'node:fs'
import path from 'node:path'
import { chromium, devices } from 'playwright-core'

export const AUS = path.resolve(import.meta.dirname, '../test-results')
mkdirSync(AUS, { recursive: true })
export const start = () => chromium.launch({
  executablePath: process.env.CHROME ?? (existsSync('/opt/pw-browsers/chromium') ? '/opt/pw-browsers/chromium' : undefined),
  args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream', '--autoplay-policy=no-user-gesture-required'],
})
export async function handy(browser, opt = {}) {
  const ctx = await browser.newContext({ ...devices['Pixel 7'], locale: 'de-DE', deviceScaleFactor: 1, permissions: ['camera', 'microphone', 'clipboard-read', 'clipboard-write'], ...opt })
  const p = await ctx.newPage()
  p.fehler = []
  p.on('pageerror', (e) => p.fehler.push('Ausnahme: ' + e.message))
  p.on('console', (m) => { if (m.type() === 'error') p.fehler.push('Konsole: ' + m.text() + ' ' + m.location().url) })
  p.setDefaultTimeout(5000)
  return p
}
export const testvideo = (name, sek, groesse) => {
  const f = path.join(AUS, name)
  if (!existsSync(f)) execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'lavfi', '-i', `testsrc2=s=${groesse}:r=15:d=${sek}`, '-f', 'lavfi', '-i', `sine=f=440:d=${sek}`, '-c:v', 'libvpx', '-deadline', 'realtime', '-cpu-used', '8', '-b:v', '300k', '-c:a', 'libopus', f])
  return f
}
let gut = 0, schlecht = 0
export async function pruefe(name, f) {
  const t = Date.now()
  try { await f(); gut++; console.log(`ok   ${name} (${Date.now() - t} ms)`) } catch (e) { schlecht++; console.log(`FEHLER ${name}: ${String(e.message).split('\n').slice(0, 6).join(' | ')}`); return false }
  return true
}
export const schluss = () => { console.log(`${gut} bestanden, ${schlecht} fehlgeschlagen`); process.exitCode = schlecht ? 1 : 0 }
export async function profil(p, name, jahr = '1995') {
  await p.getByLabel('Tag').fill('14'); await p.getByLabel('Monat').fill('5'); await p.getByLabel('Jahr').fill(jahr)
  if (name) await p.getByLabel('Dein Name bei Wuselo').fill(name)
  const e = p.getByText('Meine Eltern erlauben mir')
  if (await e.isVisible()) await e.click()
  await p.getByText('Ich halte mich an die').click({ position: { x: 5, y: 5 } })
  await p.getByRole('button', { name: 'Loswuseln' }).click()
  await p.getByRole('navigation').waitFor()
}
export const aktiv = (p) => p.locator('article:not([aria-hidden=true])')
export const spielt = (p) => p.waitForFunction(() => [...document.querySelectorAll('.feed video')].some((v) => !v.paused && v.currentTime > 0.15))
export async function wische(p) {
  const c = await p.context().newCDPSession(p)
  const t = (type, y) => c.send('Input.dispatchTouchEvent', { type, touchPoints: y === undefined ? [] : [{ x: 150, y }] })
  await t('touchStart', 600)
  for (let y = 565; y >= 145; y -= 35) { await t('touchMove', y); await p.waitForTimeout(16) }
  await t('touchEnd')
  await p.waitForTimeout(800)
}
