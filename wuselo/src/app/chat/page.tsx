'use client'
import Link from 'next/link'
import { useSearchParams } from 'next/navigation'
import { Suspense, useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { Avatar, Kopf, Laedt, Leer, profilLink } from '@/components/ui'
import { alsGelesen, nachrichten, profilVon, sende, store } from '@/lib/api'
import type { MessageRow, Profile } from '@/lib/types'

function Inhalt() {
  const { me, fehler } = useApp()
  const name = useSearchParams().get('u') ?? ''
  const [p, setP] = useState<Profile | null | undefined>(undefined)
  const [liste, setListe] = useState<MessageRow[] | null>(null)
  const [covers, setCovers] = useState<Record<string, string>>({})
  const [darf, setDarf] = useState(true)
  const [text, setText] = useState('')
  const [laeuft, setLaeuft] = useState(false)
  const unten = useRef<HTMLDivElement>(null)

  useEffect(() => { profilVon({ username: name }).then((x) => setP(x && x.id !== me.id ? x : null), (e) => { fehler(e); setP(null) }) }, [name, me.id, fehler])
  const id = p?.id
  const lade = useCallback(async () => {
    if (!id) return
    try {
      const [l, d] = await Promise.all([nachrichten(id), store().canMessage(id)])
      setListe(l)
      setDarf(d)
      if (document.visibilityState === 'visible' && l.some((m) => m.recipient_id === me.id && !m.read_at)) await alsGelesen(me.id, id)
      const ids = [...new Set(l.flatMap((m) => m.video_id ?? []))]
      const v = await store().select('videos', { in: { id: ids } })
      const u = await store().urls('videos', v.map((x) => x.cover_path))
      setCovers(Object.fromEntries(v.map((x) => [x.id, u[x.cover_path]])))
    } catch (e) { fehler(e) }
  }, [id, me.id, fehler])
  useEffect(() => { void lade(); return store().subscribe('messages', lade) }, [lade])
  useLayoutEffect(() => { unten.current?.scrollIntoView() }, [liste?.length, covers])

  async function ab(e?: React.FormEvent) {
    e?.preventDefault()
    if (!text.trim() || !id || laeuft) return
    setLaeuft(true)
    try { await sende(me.id, id, text); setText(''); await lade() } catch (x) { fehler(x) }
    setLaeuft(false)
  }
  if (p === undefined) return <Laedt />
  if (!p) return <><Kopf zurueck="/postfach" titel="Nachricht" /><Leer titel="Person nicht gefunden" /></>
  const letzteEigene = liste?.findLast((m) => m.sender_id === me.id)
  return (
    <>
      <Kopf zurueck titel={<Link href={profilLink(p)} className="flex items-center gap-2"><Avatar p={p} px={36} /><span className="truncate text-xl">{p.display_name}</span></Link>} />
      <main className="rollen flex flex-1 flex-col gap-1 px-4 py-2" aria-live="polite">
        {!liste ? <Laedt /> : !liste.length && <Leer titel={`Sag ${p.display_name} Hallo`} />}
        <div className="mt-auto" />
        {liste?.map((m, i) => {
          const ich = m.sender_id === me.id
          const tag = new Date(m.created_at).toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long' })
          const neuerTag = !i || new Date(liste[i - 1].created_at).toDateString() !== new Date(m.created_at).toDateString()
          return <div key={m.id} className="grid">
            {neuerTag && <p className="py-3 text-center text-sm text-leise">{tag}</p>}
            <div className={`anim-auf max-w-[80%] rounded-3xl ${ich ? 'justify-self-end rounded-br-lg bg-haupt text-auf-haupt' : 'justify-self-start rounded-bl-lg bg-flaeche2'} ${m.body ? 'px-4 py-2' : 'p-1.5'}`}>
              {m.video_id && covers[m.video_id] ? <Link href={`/video?id=${m.video_id}`} aria-label="Geteiltes Video ansehen" className="relative block"><img src={covers[m.video_id]} alt="" className="h-52 w-32 rounded-2xl object-cover" /><Icon name="play" width={40} height={40} className="absolute inset-0 m-auto text-white drop-shadow" /></Link>
                : !m.body && <p className="px-3 py-1 italic">Dieses Video ist nicht mehr da.</p>}
              {m.body && <p className="break-words whitespace-pre-line">{m.body}</p>}
              <p className={`text-right text-xs ${ich ? '' : 'text-leise'}`}>{new Date(m.created_at).toLocaleTimeString('de-DE', { hour: '2-digit', minute: '2-digit' })}</p>
            </div>
            {m === letzteEigene && m.read_at && <p className="justify-self-end text-xs text-leise">Gelesen</p>}
          </div>
        })}
        <div ref={unten} />
      </main>
      {darf ? <form onSubmit={ab} className="flex shrink-0 items-end gap-2 border-t border-linie p-3 pb-[max(.75rem,env(safe-area-inset-bottom))]">
        <textarea aria-label="Nachricht" rows={1} maxLength={1000} placeholder="Nachricht" className="feld max-h-32 resize-none [field-sizing:content]" value={text} onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey && matchMedia('(hover: hover)').matches) { e.preventDefault(); void ab() } }} />
        <button aria-label="Senden" disabled={!text.trim() || laeuft} className="knopf knopf-haupt px-3.5"><Icon name="senden" /></button>
      </form> : <p className="shrink-0 border-t border-linie p-4 pb-[max(1rem,env(safe-area-inset-bottom))] text-center text-leise">Du kannst {p.display_name} erst schreiben, wenn {p.display_name} dir folgt.</p>}
    </>
  )
}
export default function Seite() { return <Suspense><Inhalt /></Suspense> }
