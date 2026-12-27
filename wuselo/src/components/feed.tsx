'use client'
import Link from 'next/link'
import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { beziehung, ergaenze, folge, setzeMarke, zaehleWiedergabe } from '@/lib/api'
import { zahl } from '@/lib/format'
import type { Video, VideoRow } from '@/lib/types'
import { useApp } from './app'
import { Icon, type IconName } from './icons'
import { KommentarBlatt } from './kommentare'
import { MehrBlatt, TeilenBlatt } from './video-blaetter'
import { Abzeichen, Avatar, Laedt, profilLink } from './ui'

const PORTION = 8
const TON = 'wuselo.ton'

export function VideoFeed({ rows, start = 0, kommentarOffen }: { rows: VideoRow[]; start?: number; kommentarOffen?: boolean }) {
  const { me, fehler } = useApp()
  const [videos, setVideos] = useState<Video[]>([])
  const [bis, setBis] = useState(0) // so viele Zeilen sind schon ergänzt
  const [aktiv, setAktiv] = useState(start)
  const [pausiert, setPausiert] = useState(false)
  const [stumm, setStumm] = useState(() => localStorage.getItem(TON) === 'aus')
  const [folgen, setFolgen] = useState<Record<string, boolean>>({})
  const [blatt, setBlatt] = useState<{ art: 'kommentare' | 'teilen' | 'mehr'; id: string } | null>(null)
  const kasten = useRef<HTMLDivElement>(null)
  const filme = useRef<(HTMLVideoElement | null)[]>([null, null, null])
  const balken = useRef<HTMLDivElement>(null)
  const laedt = useRef(false)
  const geschaut = useRef({ id: '', sek: 0, letzte: 0 })

  // Nachladen in Portionen
  useEffect(() => {
    const ziel = Math.min(rows.length, Math.max(aktiv + PORTION, start + PORTION))
    if (laedt.current || bis >= ziel || (bis > 0 && aktiv < bis - 4)) return
    laedt.current = true
    ergaenze(rows.slice(bis, ziel), me.id).then((v) => { setVideos((a) => [...a, ...v]); setBis(ziel) }, fehler).finally(() => { laedt.current = false })
  }, [rows, bis, aktiv, start, me.id, fehler])

  const bereit = videos.length > 0
  useLayoutEffect(() => {
    if (bereit && start) kasten.current!.scrollTop = start * kasten.current!.clientHeight
  }, [bereit, start])
  useEffect(() => { if (bereit && kommentarOffen && videos[start]) setBlatt({ art: 'kommentare', id: videos[start].id }) }, [bereit]) // eslint-disable-line

  const video = videos[aktiv] as Video | undefined
  const verbuche = useCallback(() => {
    const g = geschaut.current
    if (g.id && g.sek >= 0.5) void zaehleWiedergabe(me.id, g.id, g.sek)
    geschaut.current = { id: '', sek: 0, letzte: 0 }
  }, [me.id])

  // Abspielen: drei feste Player wandern mit. Das iPhone erlaubt Ton nur Playern, die einmal angetippt wurden.
  const videoId = video?.id
  useEffect(() => {
    if (!videoId) return
    verbuche()
    geschaut.current.id = videoId
    setPausiert(false)
    filme.current.forEach((v, k) => {
      if (!v || k === aktiv % 3) return
      v.pause()
      if (v.currentTime) v.currentTime = 0
    })
    const v = filme.current[aktiv % 3]
    if (!v) return
    v.muted = localStorage.getItem(TON) === 'aus' || stumm
    v.play().catch((e: DOMException) => {
      if (e.name !== 'NotAllowedError') return
      v.muted = true
      setStumm(true)
      v.play().catch(() => setPausiert(true))
    })
  }, [videoId, aktiv]) // eslint-disable-line react-hooks/exhaustive-deps
  useEffect(() => {
    const sicht = () => {
      const v = filme.current[aktiv % 3]
      if (document.hidden) { v?.pause(); const id = geschaut.current.id; verbuche(); geschaut.current.id = id } else if (!pausiert) v?.play().catch(() => {})
    }
    document.addEventListener('visibilitychange', sicht)
    return () => document.removeEventListener('visibilitychange', sicht)
  }, [aktiv, pausiert, verbuche])
  useEffect(() => () => verbuche(), [verbuche])

  const umschalten = () => {
    const v = filme.current[aktiv % 3]
    if (!v) return
    if (v.paused) { void v.play().catch(() => {}); setPausiert(false) } else { v.pause(); setPausiert(true) }
  }
  const ton = () => {
    const neu = !stumm
    setStumm(neu)
    localStorage.setItem(TON, neu ? 'aus' : 'an')
    filme.current.forEach((v, k) => {
      if (!v) return
      v.muted = neu
      // Alle Player mit diesem Tipp freischalten
      if (!neu && k !== aktiv % 3 && v.src) v.play().then(() => { v.pause(); v.currentTime = 0 }, () => {})
    })
  }
  const aendere = useCallback((id: string, p: Partial<Video>) => setVideos((a) => a.map((v) => (v.id === id ? { ...v, ...p } : v))), [])
  const marke = async (v: Video, art: 'likes' | 'saves', an: boolean) => {
    const [feld, zaehler] = art === 'likes' ? (['liked', 'likes_count'] as const) : (['saved', 'saves_count'] as const)
    if (v[feld] === an) return
    aendere(v.id, { [feld]: an, [zaehler]: Math.max(0, v[zaehler] + (an ? 1 : -1)) })
    try { await setzeMarke(art, me.id, v.id, an) } catch (e) { aendere(v.id, { [feld]: !an, [zaehler]: v[zaehler] }); fehler(e) }
  }

  const autorId = video?.user_id
  useEffect(() => {
    if (autorId && autorId !== me.id) void beziehung(me.id, autorId).then((b) => setFolgen((f) => ({ ...f, [autorId]: !!b.folge })), () => {})
  }, [autorId, me.id])
  const folgeAutor = async (v: Video) => {
    setFolgen((f) => ({ ...f, [v.user_id]: true }))
    try { await folge(me.id, v.user_id) } catch (e) { setFolgen((f) => ({ ...f, [v.user_id]: false })); fehler(e) }
  }
  const entferne = (test: (v: Video) => boolean) => { setBlatt(null); setVideos((a) => a.filter((v) => !test(v))); setAktiv((i) => Math.max(0, Math.min(i, videos.filter((v) => !test(v)).length - 1))) }
  const geheZu = (i: number) => kasten.current?.scrollTo({ top: i * kasten.current.clientHeight, behavior: 'smooth' })

  if (!bereit) return bis >= rows.length ? <p className="m-auto p-8 text-center font-semibold text-white">Dieses Video gibt es nicht mehr.</p> : <div className="m-auto"><Laedt /></div>
  const offen = blatt && videos.find((v) => v.id === blatt.id)
  return (
    <>
      <div ref={kasten} tabIndex={0} aria-label="Videos, mit Pfeiltasten wechseln" className="feed rollen ohne-leiste relative isolate h-full w-full bg-black focus-visible:outline-none"
        onScroll={(e) => { const k = e.currentTarget; const i = Math.round(k.scrollTop / k.clientHeight); if (i !== aktiv && i < videos.length) setAktiv(i) }}
        onKeyDown={(e) => {
          if (e.target !== e.currentTarget) return
          if (e.key === 'ArrowDown') { e.preventDefault(); geheZu(Math.min(aktiv + 1, videos.length - 1)) }
          if (e.key === 'ArrowUp') { e.preventDefault(); geheZu(Math.max(aktiv - 1, 0)) }
          if (e.key === ' ') { e.preventDefault(); umschalten() }
        }}>
        {[0, 1, 2].map((k) => {
          const i = [aktiv - 1, aktiv, aktiv + 1].find((x) => x >= 0 && x % 3 === k)
          const v = i === undefined ? undefined : videos[i]
          return <video key={k} ref={(el) => { filme.current[k] = el }} src={v?.videoUrl || undefined} poster={v?.coverUrl} loop playsInline muted={stumm} preload="auto" tabIndex={-1}
            className="pointer-events-none absolute inset-x-0 z-10 h-full w-full bg-black object-cover" style={{ top: `${(i ?? 0) * 100}%`, visibility: v ? 'visible' : 'hidden' }}
            onTimeUpdate={(e) => {
              if (i !== aktiv) return
              const t = e.currentTarget.currentTime, g = geschaut.current, d = t - g.letzte
              if (d > 0 && d < 1.5) g.sek += d
              g.letzte = t
              if (balken.current) balken.current.style.transform = `scaleX(${t / (e.currentTarget.duration || v?.duration || 1)})`
            }}
            onError={() => { if (v?.videoUrl) aendere(v.id, { videoUrl: '' }) }} />
        })}
        {videos.map((v, i) => (
          <Ansicht key={v.id} v={v} nah={Math.abs(i - aktiv) < 2} aktiv={i === aktiv} pausiert={pausiert && i === aktiv} eigenes={v.user_id === me.id} folgtSchon={folgen[v.user_id] ?? true}
            tippen={umschalten} like={(an) => marke(v, 'likes', an)} merke={() => marke(v, 'saves', !v.saved)} folge={() => folgeAutor(v)} oeffne={(art) => setBlatt({ art, id: v.id })} />
        ))}
      </div>
      <button onClick={ton} aria-label={stumm ? 'Ton einschalten' : 'Ton ausschalten'} className={`absolute top-[max(.5rem,env(safe-area-inset-top))] right-2 z-30 flex h-12 min-w-12 items-center justify-center gap-2 rounded-2xl text-white ${stumm ? 'bg-black/55 px-3 font-bold' : ''}`}>
        <Icon name={stumm ? 'stumm' : 'ton'} className="drop-shadow" />{stumm && 'Ton an'}
      </button>
      <div className="absolute inset-x-0 bottom-0 z-30 h-1 bg-white/25"><div ref={balken} className="h-full origin-left bg-haupt" style={{ transform: 'scaleX(0)' }} /></div>
      {offen && blatt.art === 'kommentare' && <KommentarBlatt video={offen} zu={() => setBlatt(null)} anzahl={(n) => aendere(offen.id, { comments_count: n })} />}
      {offen && blatt.art === 'teilen' && <TeilenBlatt video={offen} zu={() => setBlatt(null)} />}
      {offen && blatt.art === 'mehr' && <MehrBlatt video={offen} zu={() => setBlatt(null)} geaendert={(p) => aendere(offen.id, p)}
        weg={() => entferne((v) => v.id === offen.id)} blockiert={() => entferne((v) => v.user_id === offen.user_id)} />}
    </>
  )
}

function Ansicht({ v, nah, aktiv, pausiert, eigenes, folgtSchon, tippen, like, merke, folge, oeffne }: {
  v: Video; nah: boolean; aktiv: boolean; pausiert: boolean; eigenes: boolean; folgtSchon: boolean
  tippen: () => void; like: (an: boolean) => void; merke: () => void; folge: () => void; oeffne: (art: 'kommentare' | 'teilen' | 'mehr') => void
}) {
  const [herzen, setHerzen] = useState<{ n: number; x: number; y: number }[]>([])
  const [mehrText, setMehrText] = useState(false)
  const klick = useRef<ReturnType<typeof setTimeout> | null>(null)
  useEffect(() => () => { if (klick.current) clearTimeout(klick.current) }, [])

  function tipp(e: React.MouseEvent) {
    if (klick.current) {
      clearTimeout(klick.current)
      klick.current = null
      like(true)
      const r = e.currentTarget.getBoundingClientRect()
      const n = Date.now()
      setHerzen((h) => [...h, { n, x: e.clientX - r.left, y: e.clientY - r.top }])
      setTimeout(() => setHerzen((h) => h.filter((x) => x.n !== n)), 900)
    } else klick.current = setTimeout(() => { klick.current = null; tippen() }, 260)
  }
  const knopf = (icon: IconName, name: string, wert: string, onClick: () => void, an?: boolean, farbe = 'text-haupt') => (
    <button onClick={onClick} aria-label={wert ? `${name}, ${wert}` : name} aria-pressed={an} className="flex min-h-14 w-14 flex-col items-center justify-center text-xs font-bold text-white">
      <span key={String(an)} className={an ? `anim-huepf ${farbe}` : ''}><Icon name={icon} voll={an} width={34} height={34} className="drop-shadow-[0_1px_2px_rgb(0_0_0/.6)]" /></span><span className="schatten-schrift">{wert || '\u00a0'}</span>
    </button>
  )
  return (
    <article aria-label={`Video von ${v.author.display_name}`} aria-hidden={!aktiv} inert={!aktiv} className="relative h-full w-full overflow-hidden">
      {nah && <img src={v.coverUrl} alt="" className="absolute inset-0 h-full w-full object-cover" />}
      <button aria-label={pausiert ? 'Abspielen' : 'Pausieren'} tabIndex={-1} onClick={tipp} className="absolute inset-0 z-20 focus-visible:outline-none">
        {pausiert && <span className="anim-ein absolute inset-0 grid place-items-center text-white/90"><Icon name="play" width={96} height={96} className="drop-shadow-lg" /></span>}
        {herzen.map((h) => <span key={h.n} className="anim-herz pointer-events-none absolute text-haupt" style={{ left: h.x - 48, top: h.y - 60, ['--dreh' as string]: `${(h.n % 40) - 20}deg` }}><Icon name="herz" voll width={96} height={96} /></span>)}
      </button>
      {!v.videoUrl && <p className="absolute inset-x-8 top-1/3 z-20 rounded-2xl bg-black/70 p-4 text-center font-semibold text-white">Dieses Video lässt sich hier nicht abspielen.</p>}
      <div className="pointer-events-none absolute inset-x-0 bottom-0 z-20 h-2/5 bg-gradient-to-t from-black/70 to-transparent" />
      <div className="absolute right-1 bottom-4 z-20 flex flex-col items-center gap-1.5">
        <div className="relative mb-2">
          <Link href={profilLink(v.author)} aria-label={`Profil von ${v.author.display_name}`} className="block"><Avatar p={v.author} px={52} className="ring-2 ring-white" /></Link>
          {!eigenes && !folgtSchon && <button onClick={folge} aria-label={`${v.author.display_name} folgen`} className="anim-ein absolute -bottom-3.5 left-1/2 grid h-8 w-8 -translate-x-1/2 place-items-center rounded-full bg-haupt text-auf-haupt"><Icon name="plus" width={18} height={18} strokeWidth={3.5} /></button>}
        </div>
        {knopf('herz', 'Gefällt mir', zahl(v.likes_count), () => like(!v.liked), v.liked)}
        {knopf('kommentar', 'Kommentare', zahl(v.comments_count), () => oeffne('kommentare'))}
        {knopf('merken', 'Speichern', zahl(v.saves_count), merke, v.saved, 'text-[#5fe0b0]')}
        {knopf('teilen', 'Teilen', '', () => oeffne('teilen'))}
        {knopf('mehr', 'Mehr', '', () => oeffne('mehr'))}
      </div>
      <div className="schatten-schrift absolute bottom-4 left-4 z-20 w-[calc(100%-6rem)] text-white">
        <div className="flex items-center gap-2"><Link href={profilLink(v.author)} className="truncate font-titel text-lg font-bold">{v.author.display_name}</Link><span className="text-text"><Abzeichen p={v.author} /></span>
          {v.visibility === 'private' && <span className="flex items-center gap-1 text-sm"><Icon name="schloss" width={15} height={15} />Nur du</span>}</div>
        <div className={mehrText ? 'max-h-60 overflow-y-auto' : 'line-clamp-2'}><Beschreibung v={v} /></div>
        {v.description.length + v.hashtags.join('').length > 90 && <button className="min-h-8 font-bold" onClick={() => setMehrText(!mehrText)}>{mehrText ? 'weniger' : 'mehr'}</button>}
        {v.music_title && <p className="mt-1 flex items-center gap-1.5 text-sm font-semibold"><Icon name="note" width={16} height={16} /><span className="truncate">{v.music_title}</span></p>}
      </div>
    </article>
  )
}

function Beschreibung({ v }: { v: Video }) {
  const link = (tag: string, text: string, key: string | number) => <Link key={key} href={`/tag?t=${encodeURIComponent(tag)}`} className="font-bold">{text}</Link>
  const teile = v.description.split(/(#[\p{L}\p{N}_]+)/gu)
  const imText = new Set(teile.filter((t) => t.startsWith('#')).map((t) => t.slice(1).toLowerCase()))
  return <p className="break-words whitespace-pre-line">{teile.map((t, i) => (t.startsWith('#') ? link(t.slice(1).toLowerCase(), t, i) : t))}{' '}
    {v.hashtags.filter((t) => !imText.has(t)).map((t) => <span key={t}>{link(t, `#${t}`, t)} </span>)}</p>
}
