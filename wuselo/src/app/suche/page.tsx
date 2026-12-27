'use client'
import Link from 'next/link'
import { useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { Raster } from '@/components/raster'
import { Laedt, Leer, Person, Reiter } from '@/components/ui'
import { store, sucheProfile, sucheVideos } from '@/lib/api'
import type { Profile, VideoRow } from '@/lib/types'

type Art = 'leute' | 'videos' | 'tags'
type Ergebnis = { leute: Profile[]; videos: VideoRow[]; tags: { tag: string; videos: number }[] }

export default function Suche() {
  const { me, fehler } = useApp()
  const [text, setText] = useState(() => sessionStorage.getItem('wuselo.suche') ?? '')
  const [art, setArt] = useState<Art>('leute')
  const [e, setE] = useState<Ergebnis | null>(null)
  const [trend, setTrend] = useState<Ergebnis['tags']>([])
  const [neue, setNeue] = useState<Profile[]>([])
  const q = text.trim().replace(/^[#@]/, '')
  useEffect(() => {
    store().searchHashtags('').then(setTrend, fehler)
    store().select('profiles', { order: 'followers_count', limit: 12 }).then((p) => setNeue(p.filter((x) => x.id !== me.id)), () => {})
  }, [fehler, me.id])
  useEffect(() => {
    sessionStorage.setItem('wuselo.suche', text)
    setE(null)
    if (!q) return
    let an = true
    const t = setTimeout(() => {
      Promise.all([sucheProfile(q), sucheVideos(q), store().searchHashtags(q)]).then(([leute, videos, tags]) => {
        if (!an) return
        setE({ leute, videos, tags })
        // Direkt dort landen, wo es Treffer gibt
        if (text.trim().startsWith('#')) setArt('tags')
        else setArt((a) => ({ leute, videos, tags })[a].length ? a : leute.length ? 'leute' : videos.length ? 'videos' : tags.length ? 'tags' : a)
      }, (x) => an && fehler(x))
    }, 250)
    return () => { an = false; clearTimeout(t) }
  }, [q, text, fehler])
  const tagZeile = (t: { tag: string; videos: number }) => (
    <Link key={t.tag} href={`/tag?t=${encodeURIComponent(t.tag)}`} className="flex min-h-14 items-center gap-3 px-4"><span className="grid h-11 w-11 shrink-0 -rotate-6 place-items-center rounded-2xl bg-flaeche2 font-titel text-xl font-bold text-link">#</span>
      <span className="flex-1 truncate font-bold">{t.tag}</span><span className="text-sm text-leise">{t.videos} {Number(t.videos) === 1 ? 'Video' : 'Videos'}</span></Link>
  )
  return (
    <>
      <header className="shrink-0 px-4 pt-[max(.75rem,env(safe-area-inset-top))] pb-2">
        <h1 className="sr-only">Suche</h1>
        <div className="relative"><Icon name="suche" className="absolute top-3 left-3.5 text-leise" />
          <input type="search" aria-label="Suche nach Personen, Videos und Hashtags" placeholder="Personen, Videos, Hashtags" enterKeyHint="search" className="feld pr-12 pl-12 [&::-webkit-search-cancel-button]:hidden" value={text} onChange={(x) => setText(x.target.value)} />
          {text && <button aria-label="Suche leeren" className="absolute inset-y-0 right-0 grid w-12 place-items-center" onClick={() => setText('')}><Icon name="zu" width={20} height={20} /></button>}</div>
      </header>
      {q && <Reiter wahl={art} setze={setArt} liste={[['leute', 'Personen'], ['videos', 'Videos'], ['tags', 'Hashtags']]} />}
      <main className="rollen flex-1 py-2">
        {!q ? <>
          {trend.length > 0 && <><h2 className="px-4 py-2 text-lg">Gerade beliebt</h2>{trend.slice(0, 8).map(tagZeile)}</>}
          {neue.length > 0 && <><h2 className="px-4 pt-4 pb-2 text-lg">Leute entdecken</h2>{neue.map((p) => <Person key={p.id} p={p} />)}</>}
          {!trend.length && !neue.length && <Leer titel="Noch ist es ruhig" text="Sobald andere etwas posten, findest du es hier." />}
        </> : !e ? <Laedt text="Wusel sucht" />
          : !e[art].length ? <Leer titel="Nichts gefunden" text={`Zu „${q}“ gibt es hier keine Treffer.`} />
            : art === 'leute' ? e.leute.map((p) => <Person key={p.id} p={p} />) : art === 'videos' ? <Raster rows={e.videos} von={`suche=${encodeURIComponent(q)}`} /> : e.tags.map(tagZeile)}
      </main>
    </>
  )
}
