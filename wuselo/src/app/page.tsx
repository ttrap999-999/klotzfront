'use client'
import Link from 'next/link'
import { useCallback, useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { VideoFeed } from '@/components/feed'
import { Laedt, Leer } from '@/components/ui'
import { folgeIch, fuerDich } from '@/lib/api'
import type { VideoRow } from '@/lib/types'

export default function Start() {
  const { me, fehler } = useApp()
  const [tab, setTab] = useState<'dich' | 'folge'>('dich')
  const [rows, setRows] = useState<VideoRow[] | null>(null)
  const [runde, setRunde] = useState(0)
  useEffect(() => {
    let an = true
    setRows(null)
    ;(tab === 'dich' ? fuerDich(me.id) : folgeIch(me.id)).then((r) => { if (an) setRows(r) }, (e) => { if (an) { fehler(e); setRows([]) } })
    return () => { an = false }
  }, [tab, me.id, runde, fehler])
  const neu = useCallback(() => setRunde((n) => n + 1), [])
  return (
    <main className={`relative min-h-0 flex-1 ${rows?.length ? 'bg-black' : ''}`}>
      {!rows ? <div className="grid h-full place-items-center"><Laedt /></div>
        : rows.length ? <VideoFeed key={tab + runde} rows={rows} />
          : <div className="grid h-full place-items-center">{tab === 'dich'
            ? <Leer titel="Hier ist noch Platz" text="Es gibt noch keine Videos. Mach den Anfang."><Link href="/neu" className="knopf knopf-haupt">Erstes Video machen</Link></Leer>
            : <Leer titel="Noch niemand da" text="Folge Leuten, dann erscheinen ihre neuen Videos hier."><Link href="/suche" className="knopf knopf-haupt">Leute finden</Link></Leer>}</div>}
      <div role="tablist" className={`pointer-events-none absolute inset-x-0 top-0 z-30 flex justify-center gap-2 pt-[max(.5rem,env(safe-area-inset-top))] ${rows?.length ? 'schatten-schrift text-white' : ''}`}>
        {([['dich', 'Für dich'], ['folge', 'Folge ich']] as const).map(([id, name]) => (
          <button key={id} role="tab" aria-selected={tab === id} onClick={() => (tab === id ? neu() : setTab(id))} className={`pointer-events-auto min-h-12 px-3 font-titel text-lg font-bold transition-opacity ${tab === id ? '' : 'opacity-70'}`}>
            {name}<span className={`mx-auto block h-1 rounded-full bg-haupt transition-all ${tab === id ? 'w-8' : 'w-0'}`} /></button>
        ))}
      </div>
    </main>
  )
}
