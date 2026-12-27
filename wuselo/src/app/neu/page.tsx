'use client'
import { Meldung } from '@/lib/meldung'
import { useRouter } from 'next/navigation'
import { useRef, useState } from 'react'
import { useApp } from '@/components/app'
import { Editor } from '@/components/editor'
import { Icon } from '@/components/icons'
import { Kamera } from '@/components/kamera'
import { Kopf } from '@/components/ui'

export default function Neu() {
  const router = useRouter()
  const { fehler } = useApp()
  const [kamera, setKamera] = useState(false)
  const [quelle, setQuelle] = useState<Blob | null>(null)
  const datei = useRef<HTMLInputElement>(null)
  const waehle = (f: File | undefined) => {
    if (!f) return
    if (f.type && !f.type.startsWith('video/')) return fehler(new Meldung('Das ist kein Video. Wähle eine Videodatei.'))
    if (f.size > 1e9) return fehler(new Meldung('Das Video ist zu groß. Höchstens 1 GB, bitte.'))
    setQuelle(f)
  }
  const feld = <input ref={datei} type="file" accept="video/*" className="hidden" aria-label="Videodatei" onChange={(e) => { waehle(e.target.files?.[0]); e.target.value = '' }} />
  if (quelle) return <Editor quelle={quelle} zurueck={() => { setQuelle(null); setKamera(false) }} />
  if (kamera) return <>{feld}<Kamera fertig={setQuelle} zu={() => setKamera(false)} hochladen={() => datei.current!.click()} /></>
  return (
    <>
      <Kopf titel="Neues Video" zurueck />
      <div className="grid flex-1 grid-rows-[1fr_1fr_auto] gap-3 p-4 pb-[max(1rem,env(safe-area-inset-bottom))]">
        <button onClick={() => setKamera(true)} className="grid place-content-center justify-items-center gap-2 rounded-[2rem] bg-haupt text-auf-haupt transition-transform active:scale-[.98]"><Icon name="kamera" width={64} height={64} /><span className="font-titel text-3xl font-bold">Aufnehmen</span><span className="font-semibold">bis zu 60 Sekunden</span></button>
        <button onClick={() => datei.current!.click()} className="grid place-content-center justify-items-center gap-2 rounded-[2rem] bg-flaeche2 transition-transform active:scale-[.98]"><Icon name="hochladen" width={64} height={64} /><span className="font-titel text-3xl font-bold">Hochladen</span><span className="text-leise">Längere Videos kannst du danach kürzen</span></button>
        <button className="min-h-12 font-semibold text-leise" onClick={() => router.push('/regeln')}>Was ist erlaubt? Regeln lesen</button>
      </div>
      {feld}
    </>
  )
}
