'use client'
import { useCallback, useEffect, useRef, useState } from 'react'
import { zeit } from '@/lib/format'
import { MAX_SEKUNDEN, aufnahmeTyp, verpackeNeu } from '@/lib/media'
import { useApp } from './app'
import { Icon } from './icons'
import { Laedt } from './ui'

export function Kamera({ fertig, zu, hochladen }: { fertig: (b: Blob) => void; zu: () => void; hochladen: () => void }) {
  const { fehler } = useApp()
  const bild = useRef<HTMLVideoElement>(null)
  const strom = useRef<MediaStream | null>(null)
  const rec = useRef<MediaRecorder | null>(null)
  const [vorne, setVorne] = useState(true)
  const [problem, setProblem] = useState('')
  const [bereit, setBereit] = useState(false)
  const [stand, setStand] = useState<'aus' | 'an' | 'pause' | 'fertig'>('aus')
  const [sek, setSek] = useState(0)
  const [countdown, setCountdown] = useState(0)
  const [timer, setTimer] = useState(false)
  const verwerfen = useRef(false)

  const stopp = () => { strom.current?.getTracks().forEach((t) => t.stop()); strom.current = null }
  useEffect(() => {
    let weg = false
    setBereit(false)
    setProblem('')
    if (!navigator.mediaDevices?.getUserMedia) { setProblem('Dein Browser gibt hier keinen Zugriff auf die Kamera.'); return }
    navigator.mediaDevices.getUserMedia({
      video: { facingMode: vorne ? 'user' : 'environment', width: { ideal: 1280 }, height: { ideal: 720 }, frameRate: { ideal: 30 } },
      audio: { echoCancellation: true, noiseSuppression: true },
    }).then((s) => {
      if (weg) return s.getTracks().forEach((t) => t.stop())
      strom.current = s
      bild.current!.srcObject = s
      setBereit(true)
    }, (e: DOMException) => { if (!weg) setProblem(e.name === 'NotAllowedError' ? 'Wuselo darf deine Kamera oder dein Mikrofon nicht benutzen. Erlaube beides in den Browser-Einstellungen oder lade ein Video hoch.' : 'Die Kamera ist gerade nicht erreichbar. Vielleicht benutzt sie eine andere App.') })
    return () => { weg = true; stopp() }
  }, [vorne])
  useEffect(() => () => { verwerfen.current = true; if (rec.current?.state !== 'inactive') rec.current?.stop() }, [])

  const ende = useCallback(() => { if (rec.current && rec.current.state !== 'inactive') { setStand('fertig'); rec.current.stop() } }, [])
  useEffect(() => {
    if (stand !== 'an') return
    const seit = performance.now()
    const vorher = sek
    const i = setInterval(() => {
      const s = vorher + (performance.now() - seit) / 1000
      setSek(Math.min(s, MAX_SEKUNDEN))
      if (s >= MAX_SEKUNDEN) ende()
    }, 100)
    return () => clearInterval(i)
  }, [stand, ende]) // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => {
    if (!countdown) return
    const t = setTimeout(() => { if (countdown === 1) starte(); setCountdown(countdown - 1) }, 1000)
    return () => clearTimeout(t)
  }, [countdown]) // eslint-disable-line react-hooks/exhaustive-deps

  function starte() {
    if (!strom.current) return
    try {
      const typ = aufnahmeTyp()
      const r = new MediaRecorder(strom.current, { mimeType: typ, videoBitsPerSecond: 6_000_000 })
      const teile: Blob[] = []
      verwerfen.current = false
      r.ondataavailable = (e) => { if (e.data.size) teile.push(e.data) }
      r.onstop = async () => {
        if (verwerfen.current) return
        stopp()
        fertig(await verpackeNeu(new Blob(teile, { type: typ.split(';')[0] })))
      }
      r.start(1000)
      rec.current = r
      setSek(0)
      setStand('an')
    } catch (e) { fehler(e) }
  }
  const ausloeser = () => {
    if (countdown) return setCountdown(0)
    if (stand === 'aus') return timer ? setCountdown(3) : starte()
    if (stand === 'an') { rec.current!.pause(); setStand('pause') } else if (stand === 'pause') { rec.current!.resume(); setStand('an') }
  }
  const nochmal = () => { verwerfen.current = true; rec.current?.stop(); rec.current = null; setStand('aus'); setSek(0) }

  if (problem) return (
    <div className="grid flex-1 place-content-center justify-items-center gap-4 p-8 text-center">
      <Icon name="kamera" width={64} height={64} className="text-leise" /><h1 className="text-2xl">Keine Kamera</h1><p className="text-leise">{problem}</p>
      <button className="knopf knopf-haupt" onClick={hochladen}><Icon name="hochladen" />Video hochladen</button><button className="knopf knopf-neben" onClick={zu}>Zurück</button>
    </div>
  )
  return (
    <div className="relative flex-1 bg-black text-white">
      <video ref={bild} autoPlay muted playsInline className={`h-full w-full object-cover ${vorne ? '-scale-x-100' : ''}`} />
      <button aria-label="Kamera schließen" onClick={zu} className="absolute top-[max(.5rem,env(safe-area-inset-top))] left-2 grid h-12 w-12 place-items-center"><Icon name="zu" width={30} height={30} className="drop-shadow" /></button>
      {stand === 'aus' && <div className="absolute top-[max(.5rem,env(safe-area-inset-top))] right-2 grid gap-1">
        <button aria-label="Kamera wechseln" onClick={() => setVorne(!vorne)} className="grid h-14 w-14 place-items-center"><Icon name="drehen" width={30} height={30} className="drop-shadow" /></button>
        <button aria-pressed={timer} onClick={() => setTimer(!timer)} aria-label="3 Sekunden Vorlauf" className={`grid h-12 w-14 place-items-center rounded-2xl font-titel text-lg font-bold ${timer ? 'bg-haupt text-auf-haupt' : ''}`}>3 s</button>
      </div>}
      {countdown > 0 && <div key={countdown} className="anim-huepf absolute inset-0 grid place-items-center font-titel text-9xl font-bold drop-shadow-lg">{countdown}</div>}
      {!bereit && <div className="absolute inset-0 grid place-items-center bg-black"><Laedt text="Kamera startet" /></div>}
      {stand === 'fertig' && <div className="absolute inset-0 grid place-items-center bg-black/80"><Laedt text="Aufnahme wird vorbereitet" /></div>}
      <div className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/70 px-6 pt-10 pb-[max(1.5rem,env(safe-area-inset-bottom))]">
        <p className="mb-3 text-center font-titel text-xl font-bold tabular-nums" aria-live="off">{zeit(sek)} <span className="text-white/70">/ {zeit(MAX_SEKUNDEN)}</span></p>
        <div className="mb-5 h-1.5 overflow-hidden rounded-full bg-white/30"><div className="h-full bg-haupt" style={{ width: `${(sek / MAX_SEKUNDEN) * 100}%` }} /></div>
        <div className="grid grid-cols-3 items-center justify-items-center">
          {stand === 'pause' ? <button className="min-h-12 font-bold" onClick={nochmal}>Verwerfen</button> : stand === 'aus' ? <button className="grid min-h-12 justify-items-center text-sm font-bold" onClick={hochladen}><Icon name="hochladen" />Hochladen</button> : <span />}
          <button disabled={!bereit || stand === 'fertig'} onClick={ausloeser} aria-label={stand === 'aus' ? 'Aufnahme starten' : stand === 'an' ? 'Aufnahme anhalten' : 'Weiter aufnehmen'}
            className="grid h-20 w-20 place-items-center rounded-full ring-4 ring-white transition-transform active:scale-90"><span className={`grid place-items-center bg-haupt text-auf-haupt transition-all ${stand === 'an' ? 'h-9 w-9 rounded-xl' : 'h-16 w-16 rounded-full'}`} /></button>
          {(stand === 'an' || stand === 'pause') && sek >= 1 ? <button className="knopf knopf-haupt anim-ein" onClick={ende}>Weiter</button> : <span />}
        </div>
      </div>
    </div>
  )
}
