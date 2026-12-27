'use client'
import { useRouter, useSearchParams } from 'next/navigation'
import { Suspense, useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { VideoFeed } from '@/components/feed'
import { Icon } from '@/components/icons'
import { Laedt, Leer } from '@/components/ui'
import { markierte, store, sucheVideos, videosMitTag, videosVon } from '@/lib/api'
import type { VideoRow } from '@/lib/types'

function Inhalt() {
  const { me, fehler } = useApp()
  const router = useRouter()
  const q = useSearchParams()
  const id = q.get('id') ?? ''
  const [rows, setRows] = useState<VideoRow[] | null>(null)
  const von = q.get('von'), tag = q.get('tag'), marke = q.get('marke'), suche = q.get('suche')
  useEffect(() => {
    const liste = von ? videosVon(von) : tag ? videosMitTag(tag) : marke === 'likes' || marke === 'saves' ? markierte(marke, me.id) : suche ? sucheVideos(suche) : Promise.resolve([])
    liste.then(async (l) => (l.some((v) => v.id === id) ? l : store().select('videos', { eq: { id } }))).then(setRows, (e) => { fehler(e); setRows([]) })
  }, [id, von, tag, marke, suche, me.id, fehler])
  return (
    <main className={`relative min-h-0 flex-1 ${rows?.length ? 'bg-black' : ''}`}>
      {!rows ? <Laedt /> : rows.length ? <VideoFeed rows={rows} start={Math.max(0, rows.findIndex((r) => r.id === id))} kommentarOffen={q.has('kommentare')} />
        : <Leer titel="Video nicht gefunden" text="Es wurde gelöscht oder ist nicht für dich sichtbar." />}
      <button aria-label="Zurück" onClick={() => (history.length > 1 ? router.back() : router.push('/'))} className={`absolute top-[max(.5rem,env(safe-area-inset-top))] left-1 z-30 grid h-12 w-12 place-items-center ${rows?.length ? 'text-white drop-shadow' : ''}`}><Icon name="zurueck" width={30} height={30} /></button>
    </main>
  )
}
export default function Seite() { return <Suspense><Inhalt /></Suspense> }
