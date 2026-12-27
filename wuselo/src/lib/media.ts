import { Meldung } from '@/lib/meldung'
import {
  ALL_FORMATS, AudioBufferSink, AudioBufferSource, BlobSource, BufferTarget, CanvasSink, CanvasSource, Conversion, Input,
  Mp4OutputFormat, Output, QUALITY_HIGH, WebMOutputFormat, getFirstEncodableAudioCodec, getFirstEncodableVideoCodec,
} from 'mediabunny'

export const MAX_SEKUNDEN = 60
export const BREITE = 720
export const HOEHE = 1280
const FPS = 30

// ───────────── Bildaufbau: dieselbe Funktion für Vorschau, Titelbild und fertiges Video ─────────────

type Ctx = CanvasRenderingContext2D | OffscreenCanvasRenderingContext2D
export type TextEbene = { id: string; text: string; x: number; y: number; groesse: number; farbe: string; kasten: boolean }

/** Filter nur mit Mischmodi, weil Safari den Canvas-Filter nicht unterstützt. */
const voll = (c: Ctx, modus: GlobalCompositeOperation, farbe: string | CanvasGradient, staerke = 1) => {
  c.globalCompositeOperation = modus
  c.globalAlpha = staerke
  c.fillStyle = farbe
  c.fillRect(0, 0, BREITE, HOEHE)
}
const selbst = (c: Ctx, modus: GlobalCompositeOperation, staerke: number) => {
  c.globalCompositeOperation = modus
  c.globalAlpha = staerke
  c.drawImage(c.canvas, 0, 0)
}
const verlauf = (c: Ctx, a: string, b: string) => {
  const g = c.createLinearGradient(0, 0, BREITE, HOEHE)
  g.addColorStop(0, a)
  g.addColorStop(1, b)
  return g
}
const vignette = (c: Ctx, staerke: number) => {
  const g = c.createRadialGradient(BREITE / 2, HOEHE / 2, HOEHE * 0.3, BREITE / 2, HOEHE / 2, HOEHE * 0.62)
  g.addColorStop(0, '#ffffff')
  g.addColorStop(1, '#333333')
  voll(c, 'multiply', g, staerke)
}
export const FILTER: { id: string; name: string; malen: (c: Ctx) => void }[] = [
  { id: 'ohne', name: 'Ohne', malen: () => {} },
  { id: 'sonne', name: 'Sonne', malen: (c) => { voll(c, 'soft-light', '#ff9a2e', 0.6); selbst(c, 'screen', 0.12) } },
  { id: 'frost', name: 'Frost', malen: (c) => { voll(c, 'soft-light', '#3aa8ff', 0.6); selbst(c, 'screen', 0.15) } },
  { id: 'kraeftig', name: 'Kräftig', malen: (c) => selbst(c, 'overlay', 0.55) },
  { id: 'grau', name: 'Grau', malen: (c) => voll(c, 'saturation', '#808080') },
  { id: 'krimi', name: 'Krimi', malen: (c) => { voll(c, 'saturation', '#808080'); selbst(c, 'overlay', 0.7); vignette(c, 0.9) } },
  { id: 'album', name: 'Album', malen: (c) => { voll(c, 'saturation', '#808080', 0.45); voll(c, 'multiply', '#ffe2b0', 0.8); voll(c, 'lighten', '#3b2440', 1); vignette(c, 0.4) } },
  { id: 'wald', name: 'Wald', malen: (c) => { voll(c, 'soft-light', '#2fae6b', 0.6); vignette(c, 0.4) } },
  { id: 'disko', name: 'Disko', malen: (c) => { voll(c, 'color', verlauf(c, '#ff6b2c', '#3b4bff'), 0.5); selbst(c, 'overlay', 0.4) } },
  { id: 'traum', name: 'Traum', malen: (c) => { selbst(c, 'screen', 0.35); voll(c, 'soft-light', '#ffc4e1', 0.5) } },
]

const SCHRIFT = '"Baloo 2 Variable", system-ui, sans-serif'
const zeilen = (t: TextEbene) => t.text.split('\n')
export function textMasse(c: Ctx, t: TextEbene) {
  c.font = `700 ${t.groesse}px ${SCHRIFT}`
  const w = Math.max(...zeilen(t).map((z) => c.measureText(z).width))
  return { w: w + t.groesse * 0.7, h: zeilen(t).length * t.groesse * 1.15 + t.groesse * 0.3 }
}

let mini: HTMLCanvasElement | undefined
export function maleBild(c: Ctx, quelle: CanvasImageSource, sw: number, sh: number, filter: string, texte: TextEbene[]) {
  c.save()
  c.globalCompositeOperation = 'source-over'
  c.globalAlpha = 1
  const cover = Math.max(BREITE / sw, HOEHE / sh)
  // Hochformat füllt den Bildschirm, Querformat steht vor einem weichen Hintergrund.
  if (sw / sh > 0.8) {
    mini ??= Object.assign(document.createElement('canvas'), { width: 18, height: 32 })
    const m = mini.getContext('2d')!
    const k = Math.max(18 / sw, 32 / sh)
    m.drawImage(quelle, (18 - sw * k) / 2, (32 - sh * k) / 2, sw * k, sh * k)
    c.imageSmoothingEnabled = true
    c.imageSmoothingQuality = 'high'
    c.drawImage(mini, 0, 0, BREITE, HOEHE)
    c.fillStyle = 'rgba(0,0,0,.35)'
    c.fillRect(0, 0, BREITE, HOEHE)
    const h = (sh * BREITE) / sw
    c.drawImage(quelle, 0, (HOEHE - h) / 2, BREITE, h)
  } else c.drawImage(quelle, (BREITE - sw * cover) / 2, (HOEHE - sh * cover) / 2, sw * cover, sh * cover)
  FILTER.find((f) => f.id === filter)?.malen(c)
  c.globalCompositeOperation = 'source-over'
  c.globalAlpha = 1
  c.textAlign = 'center'
  c.textBaseline = 'middle'
  for (const t of texte) {
    const { w, h } = textMasse(c, t)
    const x = t.x * BREITE, y = t.y * HOEHE
    if (t.kasten) {
      c.fillStyle = t.farbe
      c.beginPath()
      c.roundRect(x - w / 2, y - h / 2, w, h, t.groesse * 0.35)
      c.fill()
      c.fillStyle = hell(t.farbe) ? '#12211d' : '#ffffff'
    } else {
      c.lineWidth = t.groesse * 0.16
      c.lineJoin = 'round'
      c.strokeStyle = hell(t.farbe) ? 'rgba(10,20,17,.85)' : 'rgba(255,255,255,.9)'
      c.fillStyle = t.farbe
    }
    zeilen(t).forEach((z, i, a) => {
      const ty = y + (i - (a.length - 1) / 2) * t.groesse * 1.15 + t.groesse * 0.06
      if (!t.kasten) c.strokeText(z, x, ty)
      c.fillText(z, x, ty)
    })
  }
  c.restore()
}
function hell(hex: string) {
  const n = parseInt(hex.slice(1), 16)
  return (n >> 16) * 0.3 + ((n >> 8) & 255) * 0.59 + (n & 255) * 0.11 > 140
}

// ───────────── Hilfen ─────────────

const ctxKlasse = () => window.AudioContext ?? (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext
export const neuerAudioContext = () => new (ctxKlasse())()

/** Kameraaufnahmen haben keine Längenangabe; neu verpackt lassen sie sich sauber spulen. */
export async function verpackeNeu(blob: Blob): Promise<Blob> {
  try {
    const mp4 = blob.type.includes('mp4')
    const output = new Output({ format: mp4 ? new Mp4OutputFormat() : new WebMOutputFormat(), target: new BufferTarget() })
    const conv = await Conversion.init({ input: new Input({ source: new BlobSource(blob), formats: ALL_FORMATS }), output, showWarnings: false })
    if (!conv.isValid) return blob
    await conv.execute()
    return new Blob([(output.target as BufferTarget).buffer!], { type: mp4 ? 'video/mp4' : 'video/webm' })
  } catch {
    return blob
  }
}

export async function ladeVideo(blob: Blob, el: HTMLVideoElement): Promise<{ dauer: number; breite: number; hoehe: number }> {
  el.src = URL.createObjectURL(blob)
  await ereignis(el, 'loadeddata', 20000).catch(() => { throw new Meldung('Dieses Video kann dein Browser nicht öffnen.') })
  let dauer = el.duration
  if (!Number.isFinite(dauer)) {
    dauer = await new Input({ source: new BlobSource(blob), formats: ALL_FORMATS }).computeDuration().catch(() => 0)
    if (!dauer) {
      el.currentTime = 1e7
      await ereignis(el, 'seeked', 10000).catch(() => {})
      dauer = el.currentTime
      el.currentTime = 0
    }
  }
  if (!el.videoWidth || !(dauer > 0)) throw new Meldung('Diese Datei enthält kein lesbares Video.')
  return { dauer, breite: el.videoWidth, hoehe: el.videoHeight }
}

function ereignis(el: HTMLElement, name: string, ms: number) {
  return new Promise<void>((ok, fail) => {
    const ende = (f: () => void) => () => {
      clearTimeout(t)
      el.removeEventListener(name, gut)
      el.removeEventListener('error', schlecht)
      f()
    }
    const gut = ende(ok), schlecht = ende(() => fail(new Error('Medienfehler')))
    const t = setTimeout(schlecht, ms)
    el.addEventListener(name, gut)
    el.addEventListener('error', schlecht)
  })
}
export async function springe(el: HTMLVideoElement, t: number) {
  if (Math.abs(el.currentTime - t) < 0.01 && el.readyState >= 2) return
  const p = ereignis(el, 'seeked', 5000).catch(() => {})
  el.currentTime = t
  await p
}

/** Kleine Bilder für die Zeitleiste. */
export async function zeitleiste(blob: Blob, dauer: number, n = 10): Promise<string[]> {
  const el = Object.assign(document.createElement('video'), { muted: true, playsInline: true, preload: 'auto' })
  await ladeVideo(blob, el)
  const c = Object.assign(document.createElement('canvas'), { width: 54, height: 96 })
  const x = c.getContext('2d')!
  const k = Math.max(54 / el.videoWidth, 96 / el.videoHeight)
  const out: string[] = []
  for (let i = 0; i < n; i++) {
    await springe(el, ((i + 0.5) / n) * dauer)
    x.drawImage(el, (54 - el.videoWidth * k) / 2, (96 - el.videoHeight * k) / 2, el.videoWidth * k, el.videoHeight * k)
    out.push(c.toDataURL('image/jpeg', 0.6))
  }
  URL.revokeObjectURL(el.src)
  return out
}

export const alsJpeg = (c: HTMLCanvasElement, q = 0.82) =>
  new Promise<Blob>((ok, fail) => c.toBlob((b) => (b ? ok(b) : fail(new Meldung('Das Bild konnte nicht erstellt werden.'))), 'image/jpeg', q))

export async function titelbild(el: HTMLVideoElement, t: number, filter: string, texte: TextEbene[]) {
  await springe(el, t)
  const c = Object.assign(document.createElement('canvas'), { width: BREITE, height: HOEHE })
  maleBild(c.getContext('2d')!, el, el.videoWidth, el.videoHeight, filter, texte)
  return alsJpeg(c)
}

export async function quadrat(datei: Blob, px = 320): Promise<Blob> {
  const bild = await createImageBitmap(datei).catch(() => { throw new Meldung('Dieses Bild kann dein Browser nicht öffnen.') })
  const c = Object.assign(document.createElement('canvas'), { width: px, height: px })
  const s = Math.min(bild.width, bild.height)
  c.getContext('2d')!.drawImage(bild, (bild.width - s) / 2, (bild.height - s) / 2, s, s, 0, 0, px, px)
  return alsJpeg(c, 0.88)
}

// ───────────── Fertiges Video berechnen ─────────────

export type Auftrag = {
  quelle: Blob; start: number; ende: number; filter: string; texte: TextEbene[]
  musik: AudioBuffer | null; originalLaut: number; musikLaut: number
}

export async function rechne(a: Auftrag, fortschritt: (p: number) => void, abbruch: AbortSignal): Promise<Blob> {
  if ('VideoEncoder' in window && 'VideoDecoder' in window) {
    try {
      const b = await schnell(a, fortschritt, abbruch)
      if (b) return b
    } catch (e) {
      if (abbruch.aborted) throw e
      console.warn('Schneller Weg nicht möglich, nehme Echtzeit', e)
    }
  }
  return echtzeit(a, fortschritt, abbruch)
}
const pruefe = (s: AbortSignal) => { if (s.aborted) throw new DOMException('Abgebrochen', 'AbortError') }

/** Mit WebCodecs, meist schneller als die Videolänge. */
async function schnell(a: Auftrag, fortschritt: (p: number) => void, abbruch: AbortSignal): Promise<Blob | null> {
  const input = new Input({ source: new BlobSource(a.quelle), formats: ALL_FORMATS })
  const spur = await input.getPrimaryVideoTrack()
  if (!spur || !(await spur.canDecode())) return null
  const ton = await input.getPrimaryAudioTrack()
  if (ton && a.originalLaut > 0 && !(await ton.canDecode())) return null

  const opt = { width: BREITE, height: HOEHE, bitrate: 2_800_000 }
  const avc = await getFirstEncodableVideoCodec(['avc'], opt)
  const aac = await getFirstEncodableAudioCodec(['aac'], { numberOfChannels: 2, sampleRate: 48000 })
  const mp4 = !!avc && !!aac // Beides zusammen läuft überall; sonst WebM.
  const videoCodec = mp4 ? avc : await getFirstEncodableVideoCodec(['vp9', 'vp8'], opt)
  const audioCodec = mp4 ? aac : await getFirstEncodableAudioCodec(['opus'], { numberOfChannels: 2, sampleRate: 48000 })
  if (!videoCodec || !audioCodec) return null

  const dauer = a.ende - a.start
  const canvas = Object.assign(document.createElement('canvas'), { width: BREITE, height: HOEHE })
  const c = canvas.getContext('2d', { alpha: false })!
  const target = new BufferTarget()
  const output = new Output({ format: mp4 ? new Mp4OutputFormat({ fastStart: 'in-memory' }) : new WebMOutputFormat(), target })
  const bildQuelle = new CanvasSource(canvas, { codec: videoCodec, bitrate: opt.bitrate, keyFrameInterval: 1 })
  output.addVideoTrack(bildQuelle, { frameRate: FPS })
  const klang = await mische(a, ton ? new AudioBufferSink(ton) : null, dauer, abbruch)
  const tonQuelle = klang && new AudioBufferSource({ codec: audioCodec, bitrate: QUALITY_HIGH })
  if (tonQuelle) output.addAudioTrack(tonQuelle)
  await output.start()
  try {
    const bilder = async () => {
      let letzter = -1
      for await (const { canvas: bild, timestamp, duration } of new CanvasSink(spur, { poolSize: 2 }).canvases(a.start, a.ende)) {
        pruefe(abbruch)
        // Auf ein 30er-Raster legen und überzählige Bilder auslassen.
        const n = Math.max(0, Math.round((timestamp - a.start) * FPS))
        if (n <= letzter) continue
        maleBild(c, bild, bild.width, bild.height, a.filter, a.texte)
        const t = n / FPS
        if (t >= dauer) break
        await bildQuelle.add(t, Math.min(Math.max(duration, 1 / FPS), dauer - t))
        letzter = n
        fortschritt(Math.min(t / dauer, 0.99))
      }
      if (letzter < 0) throw new Error('Keine Bilder gelesen')
      bildQuelle.close()
    }
    await Promise.all([bilder(), tonQuelle && tonQuelle.add(klang!).then(() => tonQuelle.close())])
    await output.finalize()
  } catch (e) {
    // Nicht warten: der Encoder darf im Hintergrund aufräumen, der Abbruch soll sofort wirken.
    void output.cancel().catch(() => {})
    throw e
  }
  fortschritt(1)
  return new Blob([target.buffer!], { type: mp4 ? 'video/mp4' : 'video/webm' })
}

async function mische(a: Auftrag, sink: AudioBufferSink | null, dauer: number, abbruch: AbortSignal): Promise<AudioBuffer | null> {
  const original = sink && a.originalLaut > 0
  const musik = a.musik && a.musikLaut > 0
  if (!original && !musik) return null
  const ctx = new OfflineAudioContext(2, Math.ceil(dauer * 48000), 48000)
  if (original) {
    const g = ctx.createGain()
    g.gain.value = a.originalLaut
    g.connect(ctx.destination)
    for await (const { buffer, timestamp } of sink.buffers(a.start, a.ende)) {
      pruefe(abbruch)
      const s = ctx.createBufferSource()
      s.buffer = buffer
      s.connect(g)
      const t = timestamp - a.start
      if (t >= 0) s.start(t)
      else if (-t < buffer.duration) s.start(0, -t)
    }
  }
  if (musik) {
    const g = ctx.createGain()
    g.gain.value = a.musikLaut
    const s = ctx.createBufferSource()
    s.buffer = a.musik
    s.loop = true
    s.connect(g).connect(ctx.destination)
    s.start(0)
  }
  return ctx.startRendering()
}

/** Ersatzweg für Browser ohne WebCodecs: einmal abspielen und mitschneiden. */
export async function echtzeit(a: Auftrag, fortschritt: (p: number) => void, abbruch: AbortSignal): Promise<Blob> {
  const el = Object.assign(document.createElement('video'), { playsInline: true, preload: 'auto' })
  const canvas = Object.assign(document.createElement('canvas'), { width: BREITE, height: HOEHE })
  const c = canvas.getContext('2d', { alpha: false })!
  const audio = neuerAudioContext()
  try {
    await ladeVideo(a.quelle, el)
    await springe(el, a.start)
    const ziel = audio.createMediaStreamDestination()
    const g = audio.createGain()
    g.gain.value = a.originalLaut
    audio.createMediaElementSource(el).connect(g).connect(ziel)
    const stream = canvas.captureStream(FPS)
    ziel.stream.getAudioTracks().forEach((t) => stream.addTrack(t))
    const typ = aufnahmeTyp()
    const rec = new MediaRecorder(stream, { mimeType: typ, videoBitsPerSecond: 2_800_000 })
    const teile: Blob[] = []
    rec.ondataavailable = (e) => { if (e.data.size) teile.push(e.data) }
    const fertig = new Promise<void>((ok) => { rec.onstop = () => ok() })
    const male = () => maleBild(c, el, el.videoWidth, el.videoHeight, a.filter, a.texte)
    male()
    await audio.resume()
    await el.play()
    rec.start(500)
    if (a.musik && a.musikLaut > 0) {
      const s = audio.createBufferSource(), mg = audio.createGain()
      s.buffer = a.musik
      s.loop = true
      mg.gain.value = a.musikLaut
      s.connect(mg).connect(ziel)
      s.start()
    }
    // setInterval statt requestAnimationFrame, damit es auch kurz im Hintergrund weiterläuft.
    await new Promise<void>((ok, fail) => {
      const i = setInterval(() => {
        if (abbruch.aborted) { clearInterval(i); return fail(new DOMException('Abgebrochen', 'AbortError')) }
        male()
        fortschritt(Math.min((el.currentTime - a.start) / (a.ende - a.start), 0.99))
        if (el.currentTime >= a.ende - 0.02 || el.ended) { clearInterval(i); ok() }
      }, 1000 / FPS)
    }).finally(() => { el.pause(); rec.stop() })
    await fertig
    fortschritt(1)
    return await verpackeNeu(new Blob(teile, { type: typ.split(';')[0] }))
  } finally {
    URL.revokeObjectURL(el.src)
    void audio.close()
  }
}

export function aufnahmeTyp() {
  const t = ['video/mp4;codecs=avc1.42E01E,mp4a.40.2', 'video/webm;codecs=vp9,opus', 'video/webm;codecs=vp8,opus', 'video/webm', 'video/mp4']
    .find((x) => MediaRecorder.isTypeSupported(x))
  if (!t) throw new Meldung('Dein Browser kann keine Videos aufnehmen. Lade stattdessen ein Video hoch.')
  return t
}
