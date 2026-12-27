// Erzeugt die Demo-Clips und App-Symbole. Aufruf: node scripts/demo-videos.mjs (braucht ffmpeg und Chromium)
import { spawn, execFileSync } from 'node:child_process'
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import path from 'node:path'
import ts from 'typescript'
import { chromium } from 'playwright-core'

const require = createRequire(import.meta.url)
const root = path.resolve(import.meta.dirname, '..')
const tmp = mkdtempSync(path.join(tmpdir(), 'wuselo-'))
const lade = (datei) => {
  const js = ts.transpileModule(readFileSync(path.join(root, datei), 'utf8'), { compilerOptions: { module: 'commonjs', target: 'es2022', jsx: 'react-jsx' } }).outputText
  const m = { exports: {} }
  new Function('module', 'exports', 'require', js)(m, m.exports, require)
  return m.exports
}
const { Wusel, FELL } = lade('src/components/icons.tsx')
const svg = (p) => require('react-dom/server').renderToStaticMarkup(require('react').createElement(Wusel, p))
const pfad = existsSync('/opt/pw-browsers/chromium') ? '/opt/pw-browsers/chromium' : undefined
const browser = await chromium.launch({ executablePath: process.env.CHROME ?? pfad })

// ── Symbole ──
async function symbol(datei, px, rund, anteil) {
  const p = await browser.newPage({ viewport: { width: px, height: px } })
  await p.setContent(`<body style="margin:0"><div style="width:${px}px;height:${px}px;display:grid;place-items:center;background:#0f3d33;border-radius:${rund}">${svg({ width: px * anteil, height: px * anteil })}</div>`)
  await p.screenshot({ path: path.join(root, 'public/icons', datei), omitBackground: true })
  await p.close()
}
await Promise.all([symbol('icon-192.png', 192, '24%', 0.86), symbol('icon-512.png', 512, '24%', 0.86), symbol('maskable-512.png', 512, '0', 0.62), symbol('icon-48.png', 48, '24%', 0.9), symbol('apple-touch-icon.png', 180, '0', 0.78)])

// ── Clips ──
const W = 540, H = 960, FPS = 24, SEK = 8
const zeichner = () => {
  const { W, H, SEK, FELL } = window.P
  const c = Object.assign(document.createElement('canvas'), { width: W, height: H })
  const x = c.getContext('2d')
  const TAU = Math.PI * 2, sin = Math.sin, cos = Math.cos
  const rnd = (n) => { const v = sin(n * 127.1) * 43758.5; return v - Math.floor(v) }
  const mod = (a, b) => ((a % b) + b) % b
  const flaeche = (a, b) => { const g = x.createLinearGradient(0, 0, 0, H); g.addColorStop(0, a); g.addColorStop(1, b); x.fillStyle = g; x.fillRect(0, 0, W, H) }
  const kreis = (a, b, r, f) => { x.fillStyle = f; x.beginPath(); x.arc(a, b, Math.max(r, 0), 0, TAU); x.fill() }
  const fell = new Path2D(FELL)
  // phase: Schritte, damit die Füße laufen
  const wusel = (cx, cy, gr, phase, dreh = 0) => {
    x.save(); x.translate(cx, cy); x.rotate(dreh); x.scale(gr, gr); x.translate(-50, -50)
    x.strokeStyle = '#7a2a07'; x.lineWidth = 6; x.lineCap = x.lineJoin = 'round'
    ;[[28, 74], [40, 79], [52, 80], [64, 78], [74, 72]].forEach(([a, b], i) => { const s = sin(phase * TAU + i * 1.9); x.beginPath(); x.moveTo(a, b); x.lineTo(a + s * 8, b + 11 - Math.max(0, cos(phase * TAU + i * 1.9)) * 5); x.lineTo(a + s * 8 + 7, b + 11 - Math.max(0, cos(phase * TAU + i * 1.9)) * 5); x.stroke() })
    x.translate(0, -Math.abs(sin(phase * TAU)) * 3)
    x.fillStyle = x.strokeStyle = '#ff6b2c'; x.lineWidth = 3; x.fill(fell); x.stroke(fell)
    const blink = mod(phase, 14) < 0.5 ? 0.1 : 1
    for (const a of [43, 68]) { x.save(); x.translate(a, 37); x.scale(1, blink); kreis(0, 0, 9.5, '#fff'); kreis(3, 1, 4.5, '#12211d'); x.restore() }
    x.fillStyle = x.strokeStyle = '#12211d'; x.beginPath(); x.moveTo(51, 51); x.lineTo(51, 65); x.lineTo(64, 58); x.closePath(); x.fill(); x.stroke()
    x.restore()
  }
  const huegel = (y, h, f, versatz, n) => { x.fillStyle = f; x.beginPath(); x.moveTo(0, H); for (let i = 0; i <= W; i += 6) x.lineTo(i, y + sin(((i + versatz) / W) * TAU * n) * h + sin(((i + versatz) / W) * TAU * n * 2 + 1) * h * 0.4); x.lineTo(W, H); x.fill() }
  const szenen = {
    'wusel-lauf'(t) {
      const u = t / SEK
      flaeche('#ffd9a0', '#ff9f7a')
      kreis(400, 230, 85, '#fff3d6')
      huegel(520, 45, '#e27d60', u * W, 1); huegel(620, 35, '#a8506a', u * W * 2, 1); huegel(735, 16, '#5d3a63', u * W * 4, 1)
      x.fillStyle = '#2e2440'
      for (let i = 0; i < 12; i++) { const a = mod(i * 113 - u * W * 5.02, 1356) - 200; const h = 60 + rnd(i) * 90; x.beginPath(); x.moveTo(a, 800); x.lineTo(a + 32, 800 - h); x.lineTo(a + 64, 800); x.fill() }
      x.fillRect(0, 795, W, 170)
      const hops = Math.max(0, sin(u * TAU * 2 - 1)) ** 2 * 170
      x.fillStyle = 'rgba(0,0,0,.3)'; x.beginPath(); x.ellipse(260, 822, 90 - hops * 0.2, 14, 0, 0, TAU); x.fill()
      wusel(260, 740 - hops, 2.1, t * 3.5, hops ? -0.12 : 0.05)
      for (let i = 0; i < 6; i++) { const a = mod(t * 2 + i / 6, 1); if (hops < 5) kreis(170 - a * 150, 815 - a * 30 * rnd(i), 14 * (1 - a), 'rgba(255,220,190,.55)') }
    },
    'huepfball'(t) {
      flaeche('#0c4a52', '#0a2730')
      const beat = t * 2
      const f = ['#ff6b2c', '#5fe0b0', '#ffd23e', '#ff8fab', '#8ad4ff']
      f.forEach((farbe, i) => {
        const p = [1, 0.5, 2, 1, 0.5][i], ph = mod(beat * p + [0, 0, 0, 0.5, 0.25][i], 1), a = 70 + i * 100, hoehe = [330, 560, 170, 330, 560][i]
        const y = 760 - 4 * ph * (1 - ph) * hoehe, tr = Math.max(0, 1 - Math.min(ph, 1 - ph) * 9)
        x.fillStyle = farbe; x.globalAlpha = 0.25 + tr * 0.75; x.beginPath(); x.roundRect(a - 40, 800 + tr * 12, 80, 22, 11); x.fill()
        x.globalAlpha = 1
        for (let k = 5; k > 0; k--) { const q = mod(ph - k * 0.02 * p, 1); if (q < ph) { x.globalAlpha = 0.1; kreis(a, 760 - 4 * q * (1 - q) * hoehe, 32 - k * 2, farbe) } }
        x.globalAlpha = 1
        x.save(); x.translate(a, y); x.scale(1 + tr * 0.25, 1 - tr * 0.25); kreis(0, 0, 34, farbe); kreis(-11, -12, 9, 'rgba(255,255,255,.55)'); x.restore()
        if (tr > 0) { x.strokeStyle = farbe; x.lineWidth = 4; x.globalAlpha = tr; x.beginPath(); x.ellipse(a, 812, 50 + (1 - tr) * 60, 14 + (1 - tr) * 14, 0, 0, TAU); x.stroke(); x.globalAlpha = 1 }
      })
    },
    'nachtzug'(t) {
      const u = t / SEK
      flaeche('#101b3d', '#30305f')
      kreis(410, 190, 42, '#f6e7b4'); kreis(428, 178, 38, '#141f42')
      for (const [n, f, v, y0] of [[9, '#1d2750', 1, 560], [8, '#141b3a', 2, 640]]) for (let i = 0; i < n * 2; i++) {
        const br = (W / n), a = mod(i * br - u * W * v, W * 2) - br, h = 120 + rnd(i % n + v * 9) * 190
        x.fillStyle = f; x.fillRect(a, y0 - h, br - 4, h + 300)
        for (let q = 0; q < 24; q++) if (rnd((i % n) * 31 + q + v) > 0.5) { x.fillStyle = rnd(q + i % n) > 0.4 ? '#ffc861' : '#ff935c'; x.globalAlpha = v / 2.2; x.fillRect(a + 8 + (q % 4) * (br - 14) / 4, y0 - h + 14 + Math.floor(q / 4) * 26, 7, 11) } x.globalAlpha = 1
      }
      for (let i = 0; i < 4; i++) { const a = mod(i * 270 - u * 1080 * 3, 1080) - 130; const g = x.createRadialGradient(a, 420, 0, a, 420, 120); g.addColorStop(0, 'rgba(255,214,140,.9)'); g.addColorStop(1, 'rgba(255,214,140,0)'); x.fillStyle = g; x.fillRect(a - 120, 300, 240, 240); x.fillStyle = '#0b1026'; x.fillRect(a - 3, 420, 6, 400) }
      x.strokeStyle = 'rgba(190,210,255,.4)'; x.lineWidth = 2
      for (let i = 0; i < 60; i++) { const l = 25 + rnd(i) * 40, y = mod(rnd(i + 5) * 800 + u * 800 * (2 + i % 3), 800), a = mod(rnd(i + 9) * W - y * 0.5, W); x.beginPath(); x.moveTo(a, y); x.lineTo(a - l * 0.5, y + l); x.stroke() }
      // Fensterrahmen
      x.fillStyle = '#26352f'; x.beginPath(); x.rect(0, 0, W, H); x.roundRect(36, 90, W - 72, 640, 50); x.fill('evenodd')
      x.fillStyle = '#1a2723'; x.fillRect(0, 760, W, 200); x.fillStyle = '#35493f'; x.fillRect(0, 748 + sin(t * 9 * TAU / 4) * 1.5, W, 16)
      wusel(390, 690 + sin(t * TAU / 2) * 3, 1.5, 0.75)
      x.fillStyle = '#e8efe9'; x.beginPath(); x.roundRect(120, 684, 62, 64, 10); x.fill(); x.strokeStyle = '#e8efe9'; x.lineWidth = 9; x.beginPath(); x.arc(186, 714, 15, -1.4, 1.4); x.stroke()
      x.strokeStyle = 'rgba(255,255,255,.35)'; x.lineWidth = 5; for (const k of [0, 1]) { x.beginPath(); for (let i = 0; i < 60; i++) x.lineTo(140 + k * 22 + sin(i / 9 + u * TAU * 3 + k) * 7 * (i / 60), 672 - i); x.stroke() }
    },
    'aquarium'(t) {
      const u = t / SEK
      flaeche('#0f8a9c', '#053043')
      for (let i = 0; i < 5; i++) { x.fillStyle = 'rgba(200,255,250,.07)'; const a = i * 130 - 40 + sin(u * TAU + i) * 40; x.beginPath(); x.moveTo(a, 0); x.lineTo(a + 70, 0); x.lineTo(a + 210, H); x.lineTo(a + 20, H); x.fill() }
      for (let i = 0; i < 9; i++) { const a = 25 + i * 62; x.strokeStyle = i % 2 ? '#1d7a55' : '#2c9f6a'; x.lineWidth = 15; x.lineCap = 'round'; x.beginPath(); for (let k = 0; k < 40; k++) x.lineTo(a + sin(k / 7 + u * TAU * 2 + i) * k * 0.7, 900 - k * (5 + rnd(i) * 6)); x.stroke() }
      x.fillStyle = '#d9b478'; x.beginPath(); x.moveTo(0, H); for (let i = 0; i <= W; i += 9) x.lineTo(i, 880 + sin(i / 60) * 14); x.lineTo(W, H); x.fill()
      const fisch = (i, f, f2, gr, y, v) => { const r = i % 2 ? -1 : 1, a = mod(rnd(i) * 800 + u * 800 * v, 800) - 130; x.save(); x.translate(r > 0 ? a : W - a, y + sin(u * TAU * 2 + i) * 18); x.scale(r * gr, gr); const w = sin(u * TAU * 12 + i) * 9
        x.fillStyle = f2; x.beginPath(); x.moveTo(-36, 0); x.lineTo(-72, -26 + w); x.lineTo(-62, w * 0.6); x.lineTo(-72, 26 + w); x.fill(); x.beginPath(); x.moveTo(-15, -20); x.quadraticCurveTo(0, -46, 22, -18); x.fill()
        x.fillStyle = f; x.beginPath(); x.ellipse(0, 0, 46, 26, 0, 0, TAU); x.fill(); x.fillStyle = f2; x.fillRect(-8, -24, 11, 48); kreis(26, -6, 8, '#fff'); kreis(28, -6, 4, '#12211d'); x.restore() }
      fisch(1, '#ffd23e', '#ff8a1f', 1.3, 230, 1); fisch(2, '#ff8fab', '#d1496b', 0.9, 370, 2); fisch(3, '#8ad4ff', '#2f7fc4', 1.6, 500, 1); fisch(4, '#ff6b2c', '#ffe1c2', 1, 640, 2); fisch(5, '#c5f2a5', '#5da344', 0.7, 150, 2); fisch(6, '#f6f1ff', '#a48ae0', 0.8, 730, 1)
      wusel(470, 850, 0.75, t * 2)
      for (let i = 0; i < 22; i++) { const p = mod(rnd(i) + u * (1 + i % 2), 1); x.strokeStyle = 'rgba(230,255,255,.6)'; x.lineWidth = 2.5; x.beginPath(); x.arc(rnd(i + 3) * W + sin(p * 14 + i) * 12, H - p * (H + 40), 4 + rnd(i + 7) * 11, 0, TAU); x.stroke() }
    },
    'lavalampe'(t) {
      const u = t / SEK
      const k = 6, w = W / k, h = H / k
      const b = window.lava ??= Object.assign(document.createElement('canvas'), { width: w, height: h }), y2 = b.getContext('2d'), im = y2.createImageData(w, h)
      const p = Array.from({ length: 8 }, (_, i) => [w * (0.5 + 0.32 * sin(u * TAU * (1 + i % 2) + i * 2.1)), h * (0.5 + 0.42 * cos(u * TAU * (i % 3 === 0 ? 2 : 1) + i * 1.3)), 9 + (i % 4) * 3])
      for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
        let s = 0; for (const [a, c2, r] of p) s += (r * r) / ((i - a) ** 2 + (j - c2) ** 2 + 1)
        const q = Math.min(1, Math.max(0, (s - 0.92) * 6)), g = j / h, gl = Math.min(1, s * 0.55), o = (j * w + i) * 4
        const hell = Math.min(1, Math.max(0, (s - 1.3) * 0.6))
        im.data[o] = (40 + gl * 70) * (1 - q) + (255) * q; im.data[o + 1] = (12 + g * 20) * (1 - q) + (80 + g * 90 + hell * 70) * q; im.data[o + 2] = (50 + gl * 20) * (1 - q) + (60 + (1 - g) * 90 + hell * 40) * q; im.data[o + 3] = 255
      }
      y2.putImageData(im, 0, 0); x.imageSmoothingQuality = 'high'; x.drawImage(b, 0, 0, W, H)
    },
    'weltraum'(t) {
      const u = t / SEK
      flaeche('#0b0f26', '#26204d')
      for (let i = 0; i < 110; i++) { const v = 1 + i % 3; x.globalAlpha = 0.4 + 0.6 * Math.abs(sin(u * TAU * 2 + i)); kreis(rnd(i) * W, mod(rnd(i + 50) * H + u * H * v, H), 0.8 + v * 0.7, '#fff') } x.globalAlpha = 1
      kreis(110, 220, 62, '#5fe0b0'); x.strokeStyle = '#ffd9a0'; x.lineWidth = 11; x.beginPath(); x.ellipse(110, 220, 108, 24, -0.35, -0.35, Math.PI + 0.35); x.stroke()
      kreis(W * 0.62, 1080, 330, '#e6dfcf'); for (const [a, b, r] of [[250, 830, 34], [400, 800, 20], [470, 880, 42], [340, 900, 26]]) kreis(a, b, r, '#cfc5b0')
      const a = u * TAU, cx = 285 + sin(a) * 90, cy = 470 + sin(a * 2) * 80
      x.save(); x.translate(cx, cy); x.rotate(cos(a) * 0.3)
      for (let i = 0; i < 9; i++) { const q = mod(t * 3 + i / 9, 1); kreis((rnd(i) - 0.5) * 34, 112 + q * 95, 20 * (1 - q), q < 0.4 ? '#ffd23e' : '#ff6b2c') }
      x.fillStyle = '#ff5c8a'; x.beginPath(); x.moveTo(-56, 40); x.lineTo(-104, 118); x.lineTo(-40, 104); x.moveTo(56, 40); x.lineTo(104, 118); x.lineTo(40, 104); x.fill()
      x.fillStyle = '#eef3f8'; x.beginPath(); x.moveTo(0, -165); x.bezierCurveTo(88, -85, 78, 60, 44, 110); x.lineTo(-44, 110); x.bezierCurveTo(-78, 60, -88, -85, 0, -165); x.fill()
      kreis(0, -18, 56, '#7f93b5'); kreis(0, -18, 47, '#bfe6ff'); x.save(); x.beginPath(); x.arc(0, -18, 47, 0, TAU); x.clip(); wusel(0, -4, 0.92, t * 1.5); x.restore(); x.restore()
    },
  }
  window.bild = (name, t) => { x.save(); szenen[name](t); x.restore(); return c.toDataURL('image/jpeg', 0.95) }
}
const wav = async (p, id) => {
  const js = ts.transpileModule(readFileSync(path.join(root, 'src/lib/musik.ts'), 'utf8'), { compilerOptions: { module: 'commonjs', target: 'es2022' } }).outputText
  const b64 = await p.evaluate(async ([js, id, sek]) => {
    const m = { exports: {} }
    new Function('module', 'exports', js)(m, m.exports)
    const b = await m.exports.baueMusik(id)
    const n = sek * 44100, out = new Float32Array(n * 2)
    for (let i = 0; i < n; i++) for (let k = 0; k < 2; k++) out[i * 2 + k] = b.getChannelData(k)[i % b.length] * Math.min(1, i / 400, (n - i) / 4000)
    const u = new Uint8Array(out.buffer); let s = ''
    for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768))
    return btoa(s)
  }, [js, id, SEK])
  const f = path.join(tmp, `${id}-${Math.random()}.f32`)
  writeFileSync(f, Buffer.from(b64, 'base64'))
  return f
}
async function clip([name, musik]) {
  const p = await browser.newPage()
  await p.evaluate((P) => { window.P = P }, { W, H, SEK, FELL })
  await p.evaluate(zeichner)
  const ton = await wav(p, musik)
  const roh = path.join(tmp, `${name}.mkv`), ziel = path.join(root, 'public/demo', name)
  const ff = spawn('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'image2pipe', '-c:v', 'mjpeg', '-r', String(FPS), '-i', '-', '-c', 'copy', roh], { stdio: ['pipe', 'inherit', 'inherit'] })
  for (let i = 0; i < FPS * SEK; i++) {
    const b = Buffer.from((await p.evaluate(([n, t]) => window.bild(n, t), [name, i / FPS])).split(',')[1], 'base64')
    if (i === 30) writeFileSync(`${ziel}.jpg`, b)
    if (!ff.stdin.write(b)) await new Promise((ok) => ff.stdin.once('drain', ok))
  }
  ff.stdin.end()
  await new Promise((ok, fail) => ff.on('close', (c) => (c ? fail(new Error('ffmpeg')) : ok())))
  await p.close()
  const ein = ['-y', '-loglevel', 'error', '-i', roh, '-f', 'f32le', '-ar', '44100', '-ac', '2', '-i', ton, '-vf', 'scale=out_range=tv,format=yuv420p', '-g', '48']
  execFileSync('ffmpeg', [...ein, '-c:v', 'libx264', '-profile:v', 'main', '-crf', '25', '-preset', 'medium', '-c:a', 'aac', '-b:a', '96k', '-movflags', '+faststart', `${ziel}.mp4`])
  execFileSync('ffmpeg', [...ein, '-c:v', 'libvpx-vp9', '-crf', '36', '-b:v', '0', '-deadline', 'good', '-cpu-used', '5', '-row-mt', '1', '-c:a', 'libopus', '-b:a', '80k', `${ziel}.webm`])
}
await Promise.all([['wusel-lauf', 'wuselschritt'], ['huepfball', 'huepfkasten'], ['nachtzug', 'laternenlicht'], ['aquarium', 'tiefsee'], ['lavalampe', 'tiefsee'], ['weltraum', 'sternenstaub']].map(clip))
await browser.close()
rmSync(tmp, { recursive: true })
