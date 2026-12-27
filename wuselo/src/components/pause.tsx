'use client'
import { useEffect, useState } from 'react'
import { Wusel } from './icons'

const KEY = 'wuselo.pause'
export const pausenMinuten = () => Number(localStorage.getItem(KEY) ?? 0)
export const setzePause = (min: number) => { localStorage.setItem(KEY, String(min)); window.dispatchEvent(new Event(KEY)) }

/** Zählt nur Zeit, in der Wuselo sichtbar ist. Nach fünf Minuten Abwesenheit beginnt die Zählung neu. */
export function PausenErinnerung() {
  const [zeigen, setZeigen] = useState(0)
  useEffect(() => {
    let min = pausenMinuten(), sek = 0, weg = 0
    const neu = () => { min = pausenMinuten(); sek = 0; setZeigen(0) }
    const sicht = () => {
      if (document.hidden) weg = Date.now()
      else if (weg && Date.now() - weg > 300000) sek = 0
    }
    const i = setInterval(() => {
      if (!min || document.hidden) return
      if (++sek >= min * 60) { sek = 0; setZeigen(min) }
    }, 1000)
    window.addEventListener(KEY, neu)
    document.addEventListener('visibilitychange', sicht)
    return () => { clearInterval(i); window.removeEventListener(KEY, neu); document.removeEventListener('visibilitychange', sicht) }
  }, [])
  useEffect(() => { if (zeigen) document.querySelectorAll('video').forEach((v) => v.pause()) }, [zeigen])
  if (!zeigen) return null
  return (
    <div role="alertdialog" aria-label="Zeit für eine Pause" className="anim-ein absolute inset-0 z-40 grid place-content-center justify-items-center gap-4 bg-bg p-8 text-center">
      <Wusel width={120} height={120} />
      <h2 className="text-3xl">Zeit für eine Pause</h2>
      <p className="text-leise">Du schaust seit {zeigen} Minuten. Streck dich, trink etwas, schau kurz in die Ferne.</p>
      <button autoFocus className="knopf knopf-haupt" onClick={() => setZeigen(0)}>Weiter geht’s</button>
      <p className="text-sm text-leise">Du kannst die Erinnerung in den Einstellungen ändern.</p>
    </div>
  )
}
