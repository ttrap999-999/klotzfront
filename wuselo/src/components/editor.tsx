'use client'
import { Meldung } from '@/lib/meldung'
import { useRouter } from 'next/navigation'
import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { findeHashtags, veroeffentliche } from '@/lib/api'
import { zeit } from '@/lib/format'
import { BREITE, FILTER, HOEHE, MAX_SEKUNDEN, ladeVideo, maleBild, neuerAudioContext, rechne, springe, textMasse, titelbild, zeitleiste, type TextEbene } from '@/lib/media'
import { MUSIK, baueMusik } from '@/lib/musik'
import type { Visibility } from '@/lib/types'
import { useApp } from './app'
import { HashtagFeld } from './hashtags'
import { Icon, Wusel, type IconName } from './icons'
import { Haken } from './onboarding'
import { Frage, Kopf, Laedt, Wahl } from './ui'

type Musik = { name: string; puffer: AudioBuffer; id: string }
const FARBEN = ['#ffffff', '#12211d', '#ff6b2c', '#ffd23e', '#5fe0b0', '#4aa3ff', '#ff5c8a']
const MIN = 1

export function Editor({ quelle, zurueck }: { quelle: Blob; zurueck: () => void }) {
  const { me, fehler, melden } = useApp()
  const router = useRouter()
  const film = useRef<HTMLVideoElement>(null)
  const flaeche = useRef<HTMLCanvasElement>(null)
  const [dauer, setDauer] = useState(0)
  const [problem, setProblem] = useState('')
  const [bilder, setBilder] = useState<string[]>([])
  const [start, setStart] = useState(0)
  const [ende, setEnde] = useState(0)
  const [filter, setFilter] = useState('ohne')
  const [texte, setTexte] = useState<TextEbene[]>([])
  const [gewaehlt, setGewaehlt] = useState<string | null>(null)
  const [musik, setMusik] = useState<Musik | null>(null)
  const [originalLaut, setOriginalLaut] = useState(1)
  const [musikLaut, setMusikLaut] = useState(0.6)
  const [werkzeug, setWerkzeug] = useState<'schnitt' | 'text' | 'filter' | 'musik'>('schnitt')
  const [laeuft, setLaeuft] = useState(true)
  const [schritt, setSchritt] = useState<'schnitt' | 'details'>('schnitt')
  const [verlassen, setVerlassen] = useState(false)
  // Details
  const [titelZeit, setTitelZeit] = useState(0)
  const [beschreibung, setBeschreibung] = useState('')
  const [tags, setTags] = useState<string[]>([])
  const [sicht, setSicht] = useState<Visibility>('public')
  const [arbeit, setArbeit] = useState<{ was: string; p: number } | null>(null)
  const abbruch = useRef<AbortController | null>(null)

  // Aktueller Stand für die Zeichenschleife
  const s = useRef({ start, ende, filter, texte, gewaehlt, laeuft, schritt, titelZeit, werkzeug })
  s.current = { start, ende, filter, texte, gewaehlt, laeuft, schritt, titelZeit, werkzeug }

  useEffect(() => {
    let weg = false
    const el = film.current!
    ladeVideo(quelle, el).then(({ dauer: d }) => {
      if (weg) return
      setDauer(d)
      setEnde(Math.min(d, MAX_SEKUNDEN))
      void zeitleiste(quelle, d).then((b) => { if (!weg) setBilder(b) }, () => {})
    }, (e) => { if (!weg) setProblem((e as Error).message) })
    void document.fonts.load('700 40px "Baloo 2 Variable"')
    return () => { weg = true; URL.revokeObjectURL(el.src) }
  }, [quelle])

  // ── Ton der Vorschau ──
  const ton = useRef<{ ctx: AudioContext; gain: GainNode; quelle: AudioBufferSourceNode | null } | null>(null)
  const musikStopp = useCallback(() => { try { ton.current?.quelle?.stop() } catch { /* lief nicht */ } if (ton.current) ton.current.quelle = null }, [])
  const musikStart = useCallback((ab = 0) => {
    musikStopp()
    if (!musik) return
    ton.current ??= (() => { const ctx = neuerAudioContext(); const gain = ctx.createGain(); gain.connect(ctx.destination); return { ctx, gain, quelle: null } })()
    void ton.current.ctx.resume()
    const q = ton.current.ctx.createBufferSource()
    q.buffer = musik.puffer
    q.loop = true
    q.connect(ton.current.gain)
    q.start(0, ab % musik.puffer.duration)
    ton.current.quelle = q
  }, [musik, musikStopp])
  useEffect(() => { if (ton.current) ton.current.gain.gain.value = musikLaut }, [musikLaut, musik])
  useEffect(() => { const el = film.current; if (el) { el.volume = originalLaut; el.muted = originalLaut === 0 } }, [originalLaut])
  useEffect(() => () => { musikStopp(); void ton.current?.ctx.close(); ton.current = null }, [musikStopp])

  // ── Abspielen zwischen Anfang und Ende ──
  const spielt = laeuft && schritt === 'schnitt' && dauer > 0 && !arbeit
  const musikRef = useRef(musikStart)
  musikRef.current = musikStart
  useEffect(() => {
    const el = film.current!
    if (!spielt) { el.pause(); musikStopp(); return }
    void (async () => {
      if (el.currentTime < s.current.start || el.currentTime >= s.current.ende - 0.05) await springe(el, s.current.start)
      await el.play().catch(async (e: DOMException) => { if (e.name === 'NotAllowedError') { el.muted = true; await el.play().catch(() => setLaeuft(false)) } })
      if (!el.paused) musikRef.current(el.currentTime - s.current.start)
    })()
  }, [spielt, musikStopp, musik])
  useEffect(() => {
    if (!dauer) return
    let id = 0
    const c = flaeche.current!.getContext('2d', { alpha: false })!
    const el = film.current!
    const tick = () => {
      id = requestAnimationFrame(tick)
      const a = s.current
      if (!el.paused && (el.currentTime >= a.ende - 0.02 || el.currentTime < a.start - 0.3 || el.ended)) {
        el.currentTime = a.start
        if (el.ended) void el.play()
        musikRef.current()
      }
      if (el.readyState < 2) return
      maleBild(c, el, el.videoWidth, el.videoHeight, a.filter, a.texte)
      const t = a.schritt === 'schnitt' && a.werkzeug === 'text' && a.texte.find((x) => x.id === a.gewaehlt)
      if (t) {
        const { w, h } = textMasse(c, t)
        c.save()
        c.strokeStyle = '#5fe0b0'
        c.lineWidth = 4
        c.setLineDash([14, 10])
        c.strokeRect(t.x * BREITE - w / 2 - 8, t.y * HOEHE - h / 2 - 8, w + 16, h + 16)
        c.restore()
      }
    }
    tick()
    return () => cancelAnimationFrame(id)
  }, [dauer])

  // ── Texte ──
  const ebene = texte.find((t) => t.id === gewaehlt)
  const aendere = (p: Partial<TextEbene>) => setTexte((a) => a.map((t) => (t.id === gewaehlt ? { ...t, ...p } : t)))
  const neuerText = () => {
    const t: TextEbene = { id: crypto.randomUUID(), text: 'Dein Text', x: 0.5, y: 0.3 + (texte.length % 4) * 0.1, groesse: 72, farbe: '#ffffff', kasten: false }
    setTexte([...texte, t])
    setGewaehlt(t.id)
  }
  const zieh = useRef<{ id: string; dx: number; dy: number; weg: boolean } | null>(null)
  const punkt = (e: React.PointerEvent) => { const r = flaeche.current!.getBoundingClientRect(); return { x: (e.clientX - r.left) / r.width, y: (e.clientY - r.top) / r.height } }
  const runter = (e: React.PointerEvent) => {
    const p = punkt(e)
    const c = flaeche.current!.getContext('2d')!
    const t = [...texte].reverse().find((t) => { const m = textMasse(c, t); return Math.abs(p.x - t.x) * BREITE < m.w / 2 + 24 && Math.abs(p.y - t.y) * HOEHE < m.h / 2 + 24 })
    if (!t) { zieh.current = null; return }
    flaeche.current!.setPointerCapture(e.pointerId)
    setGewaehlt(t.id)
    setWerkzeug('text')
    zieh.current = { id: t.id, dx: t.x - p.x, dy: t.y - p.y, weg: false }
  }
  const bewegt = (e: React.PointerEvent) => {
    const z = zieh.current
    if (!z) return
    const p = punkt(e)
    z.weg = true
    setTexte((a) => a.map((t) => (t.id === z.id ? { ...t, x: Math.min(0.97, Math.max(0.03, p.x + z.dx)), y: Math.min(0.97, Math.max(0.03, p.y + z.dy)) } : t)))
  }
  const hoch = () => { if (!zieh.current) setLaeuft((l) => !l); setTimeout(() => { zieh.current = null }) }

  // ── Schnitt ──
  const setzeGrenze = (art: 'start' | 'ende', t: number) => {
    const el = film.current!
    if (art === 'start') {
      const n = Math.max(0, Math.min(t, ende - Math.min(MIN, dauer)))
      setStart(n)
      if (ende - n > MAX_SEKUNDEN) setEnde(n + MAX_SEKUNDEN)
      el.currentTime = n
    } else {
      const n = Math.min(dauer, Math.max(t, start + Math.min(MIN, dauer)))
      setEnde(n)
      if (n - start > MAX_SEKUNDEN) setStart(n - MAX_SEKUNDEN)
      el.currentTime = Math.max(0, n - 0.05)
    }
  }

  // ── Titelbild ──
  const weiter = () => { setLaeuft(false); setGewaehlt(null); setTitelZeit((t) => Math.min(Math.max(t, start), ende - 0.05)); setSchritt('details') }
  useEffect(() => { if (schritt === 'details' && !arbeit) void springe(film.current!, titelZeit) }, [schritt, titelZeit, arbeit])

  async function posten() {
    const ac = (abbruch.current = new AbortController())
    setArbeit({ was: 'Video wird fertig gemacht', p: 0 })
    try {
      const cover = await titelbild(film.current!, titelZeit, filter, texte)
      const video = await rechne({ quelle, start, ende, filter, texte, musik: musik?.puffer ?? null, originalLaut, musikLaut },
        (p) => setArbeit({ was: 'Video wird fertig gemacht', p }), ac.signal)
      if (video.size > 50 * 1024 * 1024) throw new Meldung('Das Video ist zu groß. Kürze es und versuche es noch einmal.')
      setArbeit({ was: 'Wird gespeichert', p: 1 })
      await veroeffentliche(me.id, {
        video, cover, duration: Math.min(ende - start, 60), description: beschreibung.trim(), visibility: sicht,
        hashtags: [...new Set([...findeHashtags(beschreibung), ...tags])].slice(0, 10), music_title: musik && musikLaut > 0 ? musik.name : null,
      })
      melden(sicht === 'public' ? 'Dein Video ist da!' : 'Gespeichert, nur du siehst es.')
      router.replace('/profil')
    } catch (e) {
      setArbeit(null)
      if ((e as Error).name !== 'AbortError') fehler(e)
    }
  }

  if (problem) return (
    <div className="grid flex-1 place-content-center justify-items-center gap-4 p-8 text-center"><Wusel width={90} height={90} /><h1 className="text-2xl">Das hat nicht geklappt</h1><p className="text-leise">{problem}</p>
      <button className="knopf knopf-haupt" onClick={zurueck}>Anderes Video wählen</button></div>
  )
  const werkzeuge: [typeof werkzeug, IconName, string][] = [['schnitt', 'schere', 'Kürzen'], ['text', 'text', 'Text'], ['filter', 'filter', 'Filter'], ['musik', 'note', 'Musik']]
  return (
    <>
      <video ref={film} playsInline preload="auto" className="pointer-events-none absolute h-px w-px opacity-0" />
      <header className="flex shrink-0 items-center px-2 pt-[env(safe-area-inset-top)]">
        <button aria-label="Zurück" className="grid h-14 w-12 place-items-center" onClick={() => (schritt === 'details' ? (setSchritt('schnitt'), setLaeuft(true)) : setVerlassen(true))}><Icon name="zurueck" /></button>
        <h1 className="flex-1 text-xl">{schritt === 'schnitt' ? 'Bearbeiten' : 'Veröffentlichen'}</h1>
        {schritt === 'schnitt' && <button className="knopf knopf-haupt min-h-11" disabled={!dauer} onClick={weiter}>Weiter</button>}
      </header>
      <div className={schritt === 'schnitt' ? 'flex min-h-0 flex-1 flex-col' : 'rollen flex min-h-0 flex-1 flex-col gap-5 p-4'}>
        <div className={schritt === 'schnitt' ? 'relative grid min-h-0 flex-1 place-items-center p-2' : 'flex items-center gap-4'}>
          {!dauer && <div className="absolute inset-0 grid place-items-center"><Laedt text="Video wird geöffnet" /></div>}
          <canvas ref={flaeche} width={BREITE} height={HOEHE} role="img" aria-label="Vorschau. Tippen hält an, Texte lassen sich ziehen." onPointerDown={schritt === 'schnitt' ? runter : undefined} onPointerMove={schritt === 'schnitt' ? bewegt : undefined} onPointerUp={schritt === 'schnitt' ? hoch : undefined}
            className={`touch-none rounded-3xl bg-black ${schritt === 'schnitt' ? 'max-h-full min-h-0 max-w-full' : 'w-32 shrink-0 rounded-2xl'} ${dauer ? '' : 'opacity-0'}`} style={schritt === 'schnitt' ? { height: '100%', objectFit: 'contain', aspectRatio: '9 / 16', width: 'auto' } : {}} />
          {schritt === 'schnitt' && !laeuft && <Icon name="play" width={72} height={72} className="pointer-events-none absolute text-white drop-shadow-lg" />}
          {schritt === 'details' && <label className="flex-1 font-semibold">Titelbild<span className="block text-sm font-normal text-leise">Schieb zur schönsten Stelle.</span>
            <input type="range" className="mt-3 h-10 w-full accent-[var(--haupt)]" min={start} max={Math.max(start, ende - 0.05)} step={0.05} value={titelZeit} onChange={(e) => setTitelZeit(Number(e.target.value))} /></label>}
        </div>

        {schritt === 'schnitt' ? <>
          <div className="shrink-0 px-4 pt-2" style={{ minHeight: '10.5rem' }}>
            {werkzeug === 'schnitt' && <Schnittleiste {...{ dauer, start, ende, bilder, film }} setze={setzeGrenze} />}
            {werkzeug === 'filter' && <div className="ohne-leiste -mx-4 flex gap-3 overflow-x-auto px-4 py-1">
              {FILTER.map((f) => <button key={f.id} aria-pressed={filter === f.id} onClick={() => setFilter(f.id)} className="grid shrink-0 justify-items-center gap-1 text-sm font-semibold"><FilterBild film={film} id={f.id} an={filter === f.id} />{f.name}</button>)}</div>}
            {werkzeug === 'text' && (ebene ? <div className="grid gap-2">
              <div className="flex gap-2"><textarea aria-label="Text" rows={1} maxLength={120} className="feld resize-none" value={ebene.text} onFocus={(e) => e.target.value === 'Dein Text' && e.target.select()} onChange={(e) => aendere({ text: e.target.value })} />
                <button aria-label="Text löschen" className="knopf knopf-neben px-3" onClick={() => { setTexte(texte.filter((t) => t.id !== gewaehlt)); setGewaehlt(null) }}><Icon name="muell" /></button>
                <button className="knopf knopf-haupt" onClick={() => setGewaehlt(null)}>Fertig</button></div>
              <div className="flex justify-between">{FARBEN.map((f) => <button key={f} aria-label={`Farbe ${f}`} aria-pressed={ebene.farbe === f} onClick={() => aendere({ farbe: f })} className="grid h-11 w-11 place-items-center"><span className={`h-8 w-8 rounded-full border-2 border-linie ${ebene.farbe === f ? 'ring-3 ring-akzent' : ''}`} style={{ background: f }} /></button>)}</div>
              <div className="flex items-center gap-3"><label className="flex flex-1 items-center gap-2 text-sm font-semibold">Größe<input type="range" min={36} max={160} value={ebene.groesse} onChange={(e) => aendere({ groesse: Number(e.target.value) })} className="h-10 min-w-0 flex-1 accent-[var(--haupt)]" /></label>
                <button aria-pressed={ebene.kasten} className={`min-h-11 rounded-xl px-3 text-sm font-bold ${ebene.kasten ? 'bg-akzent text-bg' : 'bg-flaeche2'}`} onClick={() => aendere({ kasten: !ebene.kasten })}>Kasten</button></div>
            </div> : <div className="grid gap-2 text-center"><button className="knopf knopf-neben" disabled={texte.length >= 8} onClick={neuerText}><Icon name="plus" />Text hinzufügen</button>
              <p className="text-sm text-leise">{texte.length ? 'Tippe einen Text im Video an, um ihn zu ändern. Zieh ihn an die richtige Stelle.' : 'Texte kannst du im Video mit dem Finger verschieben.'}</p></div>)}
            {werkzeug === 'musik' && <MusikWahl {...{ musik, setMusik, originalLaut, setOriginalLaut, musikLaut, setMusikLaut }} weiterSpielen={() => setLaeuft(true)} />}
          </div>
          <div role="tablist" className="grid shrink-0 grid-cols-4 border-t border-linie pb-[env(safe-area-inset-bottom)]">
            {werkzeuge.map(([id, icon, name]) => <button key={id} role="tab" aria-selected={werkzeug === id} onClick={() => setWerkzeug(id)} className={`grid h-16 place-content-center justify-items-center text-xs font-bold ${werkzeug === id ? 'text-link' : 'text-leise'}`}><Icon name={icon} />{name}</button>)}
          </div>
        </> : <>
          <label className="font-semibold">Beschreibung<textarea className="feld mt-1 font-normal" rows={3} maxLength={300} placeholder="Worum geht es?" value={beschreibung} onChange={(e) => setBeschreibung(e.target.value)} />
            <span className="block text-right text-sm font-normal text-leise">{beschreibung.length} von 300</span></label>
          <HashtagFeld tags={tags} setze={setTags} />
          <div><p className="mb-1 font-semibold">Wer darf das sehen?</p><Wahl name="Wer darf das sehen?" wahl={sicht} setze={setSicht} liste={[['public', me.is_private ? 'Follower' : 'Öffentlich'], ['private', 'Nur ich']]} />
            {me.is_private && sicht === 'public' && <p className="mt-2 text-sm text-leise">Dein Konto ist privat. Nur Leute, die du angenommen hast, sehen das Video.</p>}</div>
          <button className="knopf knopf-haupt mt-auto shrink-0 text-lg" onClick={posten}>Veröffentlichen</button>
        </>}
      </div>
      {arbeit && <div role="alertdialog" aria-label={arbeit.was} className="anim-ein absolute inset-0 z-40 grid place-content-center justify-items-center gap-4 bg-bg p-8 text-center">
        <Wusel rennt width={120} height={120} /><h2 className="text-2xl">{arbeit.was}</h2>
        <progress className="sr-only" max={1} value={arbeit.p} /><div className="h-3 w-64 overflow-hidden rounded-full bg-flaeche2"><div className="h-full bg-haupt transition-[width]" style={{ width: `${arbeit.p * 100}%` }} /></div>
        <p className="text-leise tabular-nums">{Math.round(arbeit.p * 100)} %. Lass Wuselo so lange offen.</p>
        {arbeit.p < 1 && <button className="knopf knopf-neben" onClick={() => abbruch.current?.abort()}>Abbrechen</button>}
      </div>}
      {verlassen && <Frage titel="Video verwerfen?" text="Deine Änderungen gehen verloren." ja="Verwerfen" onJa={zurueck} zu={() => setVerlassen(false)} />}
    </>
  )
}

function FilterBild({ film, id, an }: { film: React.RefObject<HTMLVideoElement | null>; id: string; an: boolean }) {
  const ref = useRef<HTMLCanvasElement>(null)
  useEffect(() => {
    const el = film.current!
    if (el.readyState < 2) return
    const gross = Object.assign(document.createElement('canvas'), { width: BREITE, height: HOEHE })
    maleBild(gross.getContext('2d')!, el, el.videoWidth, el.videoHeight, id, [])
    ref.current!.getContext('2d')!.drawImage(gross, 0, HOEHE * 0.22, BREITE, BREITE, 0, 0, 144, 144)
  }, [film, id])
  return <canvas ref={ref} width={144} height={144} className={`h-18 w-18 rounded-2xl bg-flaeche2 ${an ? 'ring-3 ring-haupt' : ''}`} />
}

function Schnittleiste({ dauer, start, ende, bilder, setze, film }: { dauer: number; start: number; ende: number; bilder: string[]; setze: (a: 'start' | 'ende', t: number) => void; film: React.RefObject<HTMLVideoElement | null> }) {
  const leiste = useRef<HTMLDivElement>(null)
  const nadel = useRef<HTMLDivElement>(null)
  const pz = (t: number) => `${(t / (dauer || 1)) * 100}%`
  useEffect(() => {
    let id = 0
    const tick = () => { id = requestAnimationFrame(tick); if (nadel.current && film.current) nadel.current.style.left = pz(film.current.currentTime) }
    tick()
    return () => cancelAnimationFrame(id)
  }, [dauer]) // eslint-disable-line react-hooks/exhaustive-deps
  const griff = (art: 'start' | 'ende', t: number) => (
    <div role="slider" tabIndex={0} aria-label={art === 'start' ? 'Anfang' : 'Ende'} aria-valuemin={0} aria-valuemax={Math.round(dauer * 10) / 10} aria-valuenow={Math.round(t * 10) / 10} aria-valuetext={`${t.toFixed(1)} Sekunden`}
      className={`absolute inset-y-0 z-10 grid w-11 cursor-ew-resize touch-none place-items-center ${art === 'start' ? '-translate-x-full pl-5' : 'pr-5'}`} style={{ left: pz(t) }}
      onPointerDown={(e) => e.currentTarget.setPointerCapture(e.pointerId)}
      onPointerMove={(e) => { if (!e.currentTarget.hasPointerCapture(e.pointerId)) return; const r = leiste.current!.getBoundingClientRect(); setze(art, ((e.clientX - r.left) / r.width) * dauer) }}
      onKeyDown={(e) => { const d = e.key === 'ArrowRight' ? 0.5 : e.key === 'ArrowLeft' ? -0.5 : 0; if (d) { e.preventDefault(); setze(art, t + d) } }}>
      <span className={`grid h-full w-6 place-items-center bg-haupt ${art === 'start' ? 'rounded-l-xl' : 'rounded-r-xl'}`}><span className="h-6 w-1 rounded bg-auf-haupt" /></span>
    </div>
  )
  return (
    <div>
      <p className="mb-2 flex justify-between text-sm font-semibold"><span>Zieh an den Rändern</span><span className="tabular-nums text-leise">{(ende - start).toLocaleString('de-DE', { minimumFractionDigits: 1, maximumFractionDigits: 1 })} s</span></p>
      <div className="px-6"><div ref={leiste} className="relative h-18">
        <div className="flex h-full overflow-hidden rounded bg-flaeche2">{bilder.map((b, i) => <img key={i} src={b} alt="" className="h-full min-w-0 flex-1 object-cover" draggable={false} />)}</div>
        <div className="absolute inset-y-0 left-0 bg-bg/75" style={{ width: pz(start) }} /><div className="absolute inset-y-0 right-0 bg-bg/75" style={{ width: pz(dauer - ende) }} />
        <div className="absolute inset-y-0 border-y-4 border-haupt" style={{ left: pz(start), width: pz(ende - start) }} />
        <div ref={nadel} className="absolute inset-y-0 w-0.5 bg-white shadow" />
        {griff('start', start)}{griff('ende', ende)}
      </div></div>
      <p className="mt-2 text-center text-sm text-leise">{zeit(start)} bis {zeit(ende)}{dauer > MAX_SEKUNDEN && ', höchstens 60 Sekunden'}</p>
    </div>
  )
}

function MusikWahl({ musik, setMusik, originalLaut, setOriginalLaut, musikLaut, setMusikLaut, weiterSpielen }: {
  musik: Musik | null; setMusik: (m: Musik | null) => void; originalLaut: number; setOriginalLaut: (n: number) => void; musikLaut: number; setMusikLaut: (n: number) => void; weiterSpielen: () => void
}) {
  const { fehler } = useApp()
  const [laedt, setLaedt] = useState('')
  const [recht, setRecht] = useState(false)
  const datei = useRef<HTMLInputElement>(null)
  const cache = useMemo(() => new Map<string, AudioBuffer>(), [])
  const nimm = async (id: string, name: string) => {
    if (musik?.id === id) return setMusik(null)
    setLaedt(id)
    try { if (!cache.has(id)) cache.set(id, await baueMusik(id)); setMusik({ id, name, puffer: cache.get(id)! }); weiterSpielen() } catch (e) { fehler(e) }
    setLaedt('')
  }
  const eigene = async (f: File | undefined) => {
    if (!f) return
    setLaedt('eigen')
    try {
      if (f.size > 40e6) throw new Meldung('Die Musikdatei ist zu groß.')
      const ctx = new OfflineAudioContext(2, 48000, 48000)
      const puffer = await ctx.decodeAudioData(await f.arrayBuffer()).catch(() => { throw new Meldung('Diese Musikdatei kann dein Browser nicht öffnen.') })
      setMusik({ id: 'eigen', name: f.name.replace(/\.[^.]+$/, '').slice(0, 80) || 'Eigene Musik', puffer })
      weiterSpielen()
    } catch (e) { fehler(e) }
    setLaedt('')
  }
  const regler = (name: string, v: number, setze: (n: number) => void, aus?: boolean) => <label className="flex min-w-0 flex-1 items-center gap-2 text-sm font-semibold">{name}<input type="range" min={0} max={1} step={0.05} value={v} disabled={aus} onChange={(e) => setze(Number(e.target.value))} className="h-10 min-w-0 flex-1 accent-[var(--haupt)]" /></label>
  return (
    <div className="grid grid-cols-[minmax(0,1fr)] gap-1">
      <div className="ohne-leiste -mx-4 flex gap-2 overflow-x-auto px-4">
        {MUSIK.map((m) => <button key={m.id} aria-pressed={musik?.id === m.id} onClick={() => nimm(m.id, m.name)} className={`min-h-14 shrink-0 rounded-2xl px-4 text-left ${musik?.id === m.id ? 'bg-haupt text-auf-haupt' : 'bg-flaeche2'}`}><span className="block font-bold">{laedt === m.id ? 'Lädt' : m.name}</span><span className="block text-xs">{m.stimmung}</span></button>)}
      </div>
      <div className="flex gap-4">{regler('Original', originalLaut, setOriginalLaut)}{regler('Musik', musikLaut, setMusikLaut, !musik)}</div>
      <div className="flex items-center gap-2 text-sm"><div className="flex-1"><Haken an={recht} setze={setRecht}>Meine Datei ist selbst gemacht oder lizenzfrei</Haken></div>
        <button className="knopf knopf-neben px-3 text-sm" disabled={!recht || !!laedt} onClick={() => datei.current!.click()}><Icon name="hochladen" width={20} height={20} />{musik?.id === 'eigen' ? 'Ändern' : 'Datei'}</button></div>
      {musik?.id === 'eigen' && <button className="min-h-11 truncate text-left text-sm font-semibold" onClick={() => setMusik(null)}>{musik.name} entfernen</button>}
      <input ref={datei} type="file" accept="audio/*" className="hidden" aria-label="Eigene Musik" onChange={(e) => { void eigene(e.target.files?.[0]); e.target.value = '' }} />
    </div>
  )
}
