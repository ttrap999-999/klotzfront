'use client'
import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { useCallback, useEffect, useRef, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { Avatar, Blatt, Kopf, Laedt, Leer, Person, Reiter, profilLink } from '@/components/ui'
import { entfolge, folgeListe, mitteilungen, mitteilungenGelesen, nimmAn, store, sucheProfile, unterhaltungen, type Mitteilung, type Unterhaltung } from '@/lib/api'
import { vorWann } from '@/lib/format'
import type { Profile } from '@/lib/types'

export default function Postfach() {
  const { me, ungelesen, fehler } = useApp()
  const [tab, setTab] = useState<'chats' | 'mitteilungen'>(ungelesen.mitteilungen && !ungelesen.nachrichten ? 'mitteilungen' : 'chats')
  const [neu, setNeu] = useState(false)
  const mit = (n: number) => (n ? ` (${n})` : '')
  return (
    <>
      <Kopf titel="Postfach">{tab === 'chats' && <button aria-label="Neue Nachricht" className="grid h-14 w-14 place-items-center" onClick={() => setNeu(true)}><Icon name="stift" /></button>}</Kopf>
      <Reiter wahl={tab} setze={setTab} liste={[['chats', 'Nachrichten' + mit(ungelesen.nachrichten)], ['mitteilungen', 'Mitteilungen' + mit(tab === 'mitteilungen' ? 0 : ungelesen.mitteilungen)]]} />
      <main className="rollen flex-1 py-2">{tab === 'chats' ? <Chats neu={() => setNeu(true)} /> : <Mitteilungen />}</main>
      {neu && <NeueNachricht me={me} fehler={fehler} zu={() => setNeu(false)} />}
    </>
  )
}

function Chats({ neu }: { neu: () => void }) {
  const { me, fehler } = useApp()
  const router = useRouter()
  const [liste, setListe] = useState<Unterhaltung[] | null>(null)
  useEffect(() => { const l = () => void unterhaltungen(me.id).then(setListe, fehler); l(); return store().subscribe('messages', l) }, [me.id, fehler])
  if (!liste) return <Laedt />
  if (!liste.length) return <Leer titel="Noch keine Nachrichten" text="Schreib jemandem oder teile ein Video."><button className="knopf knopf-haupt" onClick={neu}>Nachricht schreiben</button></Leer>
  return liste.map((u) => (
    <Person key={u.person.id} p={u.person} onClick={() => router.push(`/chat?u=${encodeURIComponent(u.person.username)}`)}
      unter={<span className={u.ungelesen ? 'font-bold text-text' : ''}>{u.letzte.sender_id === me.id && 'Du: '}{u.letzte.body || 'Hat ein Video geteilt'} · {vorWann(u.letzte.created_at)}</span>}>
      {u.ungelesen > 0 && <span className="min-w-6 rounded-full bg-haupt px-1.5 text-center text-sm font-bold text-auf-haupt">{u.ungelesen}</span>}
    </Person>
  ))
}

function NeueNachricht({ me, fehler, zu }: { me: Profile; fehler: (e: unknown) => void; zu: () => void }) {
  const router = useRouter()
  const [text, setText] = useState('')
  const [leute, setLeute] = useState<Profile[]>([])
  useEffect(() => {
    let an = true
    const t = setTimeout(() => (text.trim() ? sucheProfile(text) : folgeListe(me.id, 'folge')).then((l) => an && setLeute(l.filter((p) => p.id !== me.id)), fehler), 200)
    return () => { an = false; clearTimeout(t) }
  }, [text, me.id, fehler])
  return <Blatt titel="An wen?" zu={zu}><input type="search" aria-label="Person suchen" placeholder="Name suchen" className="feld" value={text} onChange={(e) => setText(e.target.value)} />
    <div className="-mx-4 mt-2 min-h-60">{leute.map((p) => <Person key={p.id} p={p} onClick={() => router.push(`/chat?u=${encodeURIComponent(p.username)}`)} />)}
      {!leute.length && <p className="p-6 text-center text-leise">{text.trim() ? 'Niemand gefunden.' : 'Such nach einem Namen.'}</p>}</div></Blatt>
}

const SATZ: Record<string, string> = {
  like: 'gefällt dein Video', comment: 'hat kommentiert', reply: 'hat dir geantwortet', follow: 'folgt dir jetzt', follow_request: 'möchte dir folgen', follow_accepted: 'hat deine Anfrage angenommen',
}
function Mitteilungen() {
  const { me, fehler } = useApp()
  const [liste, setListe] = useState<Mitteilung[] | null>(null)
  // Was beim Öffnen neu war, bleibt hervorgehoben, auch wenn es schon als gelesen gilt.
  const neu = useRef(new Set<string>())
  const lade = useCallback(async () => {
    try {
      const l = await mitteilungen(me.id)
      const frisch = l.filter((m) => !m.read_at)
      frisch.forEach((m) => neu.current.add(m.id))
      setListe(l)
      if (frisch.length) await mitteilungenGelesen(me.id)
    } catch (e) { fehler(e) }
  }, [me.id, fehler])
  useEffect(() => { void lade(); return store().subscribe('notifications', lade) }, [lade])
  const tu = async (f: () => Promise<unknown>) => { try { await f(); await lade() } catch (e) { fehler(e) } }
  if (!liste) return <Laedt />
  if (!liste.length) return <Leer titel="Alles ruhig" text="Likes, Kommentare und neue Follower siehst du hier." />
  return <ul>{liste.map((m) => {
    const a = m.actor
    const admin = m.type === 'video_removed' || m.type === 'comment_removed'
    return (
      <li key={m.id} className={`flex items-center gap-3 px-4 py-2 ${neu.current.has(m.id) ? 'bg-flaeche2' : ''}`}>
        {a ? <Link href={profilLink(a)} aria-label={a.display_name}><Avatar p={a} /></Link> : <span className="grid h-11 w-11 shrink-0 place-items-center text-gefahr"><Icon name="schild" /></span>}
        <Link href={m.video_id ? `/video?id=${m.video_id}${m.comment_id ? '&kommentare' : ''}` : a ? profilLink(a) : '/regeln'} className="min-w-0 flex-1 py-1">
          <span className="font-bold">{a?.display_name}</span> {admin ? `Wir haben ${m.type === 'video_removed' ? 'dein Video' : 'deinen Kommentar'} entfernt, weil es gegen die Regeln verstößt.` : SATZ[m.type]}
          {m.text && <span className="block truncate text-leise">„{m.text}“</span>}<span className="block text-sm text-leise">{vorWann(m.created_at)}</span></Link>
        {m.type === 'follow_request' && a ? <span className="flex gap-1">
          <button aria-label={`${a.display_name} annehmen`} className="grid h-11 w-11 place-items-center rounded-xl bg-haupt text-auf-haupt" onClick={() => tu(() => nimmAn(me.id, a.id))}><Icon name="haken" strokeWidth={3} /></button>
          <button aria-label={`${a.display_name} ablehnen`} className="grid h-11 w-11 place-items-center rounded-xl bg-bg" onClick={() => tu(() => entfolge(a.id, me.id))}><Icon name="zu" /></button></span>
          : m.coverUrl && <img src={m.coverUrl} alt="" className="h-14 w-10 shrink-0 rounded-lg object-cover" />}
      </li>
    )
  })}</ul>
}
