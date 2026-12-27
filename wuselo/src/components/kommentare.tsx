'use client'
import Link from 'next/link'
import { useCallback, useEffect, useRef, useState } from 'react'
import { kommentare, kommentiere, store } from '@/lib/api'
import { vorWann } from '@/lib/format'
import type { Comment, Video } from '@/lib/types'
import { useApp } from './app'
import { Icon } from './icons'
import { MeldenBlatt } from './melden'
import { Avatar, Blatt, Laedt, profilLink } from './ui'

export function KommentarBlatt({ video, zu, anzahl }: { video: Video; zu: () => void; anzahl: (n: number) => void }) {
  const { me, fehler, melden } = useApp()
  const [liste, setListe] = useState<Comment[] | null>(null)
  const [text, setText] = useState('')
  const [antwort, setAntwort] = useState<Comment | null>(null)
  const [meldung, setMeldung] = useState<Comment | null>(null)
  const [laeuft, setLaeuft] = useState(false)
  const feld = useRef<HTMLTextAreaElement>(null)
  const zaehl = useRef(anzahl)
  zaehl.current = anzahl

  const lade = useCallback(() => kommentare(video.id).then((k) => { setListe(k); zaehl.current(k.length) }, fehler), [video.id, fehler])
  useEffect(() => { void lade(); return store().subscribe('comments', lade) }, [lade])

  async function sende(e?: React.FormEvent) {
    e?.preventDefault()
    if (!text.trim() || laeuft) return
    setLaeuft(true)
    try {
      await kommentiere(me.id, video.id, text, antwort?.id ?? null)
      setText('')
      setAntwort(null)
      await lade()
    } catch (x) { fehler(x) }
    setLaeuft(false)
  }
  const loesche = async (k: Comment) => { try { await store().remove('comments', { id: k.id }); melden('Kommentar gelöscht'); await lade() } catch (x) { fehler(x) } }

  const von = new Map(liste?.map((k) => [k.id, k]))
  const wurzel = (k: Comment): Comment => { let x = k; while (x.parent_id && von.has(x.parent_id)) x = von.get(x.parent_id)!; return x }
  const oben = liste?.filter((k) => wurzel(k) === k) ?? []
  const zeile = (k: Comment, tief: boolean) => {
    const an = tief && k.parent_id && von.get(k.parent_id) !== wurzel(k) ? von.get(k.parent_id) : null
    return (
      <li key={k.id} className={`anim-auf flex gap-3 py-2 ${tief ? 'ml-12' : ''}`}>
        <Link href={profilLink(k.author)}><Avatar p={k.author} px={tief ? 32 : 40} /></Link>
        <div className="min-w-0 flex-1">
          <p className="text-sm text-leise"><span className="font-bold text-text">{k.author.display_name}</span>{k.user_id === video.user_id && <span className="font-bold text-akzent"> Urheber</span>} · {vorWann(k.created_at)}</p>
          <p className="break-words whitespace-pre-line">{an && <span className="font-semibold text-akzent">@{an.author.username} </span>}{k.body}</p>
          <div className="-ml-2 flex text-sm font-bold text-leise">
            <button className="min-h-11 px-2" onClick={() => { setAntwort(k); feld.current?.focus() }}>Antworten</button>
            {(k.user_id === me.id || video.user_id === me.id || me.is_admin) && <button className="min-h-11 px-2" onClick={() => loesche(k)}>Löschen</button>}
            {k.user_id !== me.id && <button className="min-h-11 px-2" onClick={() => setMeldung(k)}>Melden</button>}
          </div>
        </div>
      </li>
    )
  }
  return (
    <Blatt titel={liste?.length ? `${liste.length} ${liste.length === 1 ? 'Kommentar' : 'Kommentare'}` : 'Kommentare'} zu={zu} fuss={
      <form onSubmit={sende}>
        {antwort && <p className="mb-2 flex items-center gap-2 text-sm text-leise"><span className="flex-1 truncate">Antwort an <b>{antwort.author.display_name}</b></span><button type="button" aria-label="Antwort abbrechen" className="grid h-9 w-9 place-items-center" onClick={() => setAntwort(null)}><Icon name="zu" width={18} height={18} /></button></p>}
        <div className="flex items-end gap-2">
          <textarea ref={feld} aria-label="Kommentar schreiben" rows={1} maxLength={500} className="feld max-h-32 resize-none [field-sizing:content]" placeholder="Schreib etwas Nettes" value={text} onChange={(e) => setText(e.target.value)}
            onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey && matchMedia('(hover: hover)').matches) { e.preventDefault(); void sende() } }} />
          <button aria-label="Kommentar senden" disabled={!text.trim() || laeuft} className="knopf knopf-haupt px-3.5"><Icon name="senden" /></button>
        </div>
      </form>}>
      {!liste ? <Laedt /> : !liste.length ? <p className="py-10 text-center text-leise">Noch nichts hier. Schreib den ersten Kommentar.</p>
        : <ul>{oben.map((k) => [zeile(k, false), ...liste.filter((x) => x !== k && wurzel(x) === k).map((x) => zeile(x, true))])}</ul>}
      {meldung && <MeldenBlatt art="comment" id={meldung.id} zu={() => setMeldung(null)} />}
    </Blatt>
  )
}
