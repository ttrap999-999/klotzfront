'use client'
import { useState } from 'react'
import { melde } from '@/lib/api'
import type { TargetType } from '@/lib/types'
import { useApp } from './app'
import { Blatt } from './ui'

const GRUENDE = ['Mobbing oder Beleidigung', 'Hass oder Gewalt', 'Nacktheit oder sexuelle Inhalte', 'Gefährdung von Kindern oder Jugendlichen', 'Selbstverletzung', 'Spam oder Betrug', 'Fremde Musik oder fremdes Video', 'Etwas anderes']
const NAME: Record<TargetType, string> = { video: 'Video melden', comment: 'Kommentar melden', profile: 'Person melden' }

export function MeldenBlatt({ art, id, zu }: { art: TargetType; id: string; zu: () => void }) {
  const { me, fehler, melden } = useApp()
  const [grund, setGrund] = useState('')
  const [text, setText] = useState('')
  const [laeuft, setLaeuft] = useState(false)
  return (
    <Blatt titel={NAME[art]} zu={zu} fuss={<button disabled={!grund || laeuft} className="knopf knopf-haupt w-full" onClick={async () => {
      setLaeuft(true)
      try { await melde(me.id, art, id, grund, text.trim()); melden('Danke, wir prüfen das.'); zu() } catch (e) { fehler(e); setLaeuft(false) }
    }}>Meldung senden</button>}>
      <fieldset><legend className="mb-2 text-leise">Was stimmt nicht? Die gemeldete Person erfährt nicht, von wem die Meldung kommt.</legend>
        {GRUENDE.map((g) => <label key={g} className="flex min-h-12 items-center gap-3 font-semibold"><input type="radio" name="grund" className="h-6 w-6 accent-[var(--akzent)]" checked={grund === g} onChange={() => setGrund(g)} />{g}</label>)}
      </fieldset>
      <label className="mt-3 block font-semibold">Mehr dazu (freiwillig)<textarea className="feld mt-1 font-normal" rows={3} maxLength={500} value={text} onChange={(e) => setText(e.target.value)} /></label>
      {grund === 'Selbstverletzung' && <p className="mt-3 rounded-2xl bg-flaeche2 p-3 text-sm">Ist jemand in akuter Gefahr, ruf 112 an. Die Telefonseelsorge ist Tag und Nacht kostenlos erreichbar: <a className="font-bold underline" href="tel:08001110111">0800 111 0 111</a>.</p>}
    </Blatt>
  )
}
