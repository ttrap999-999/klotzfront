'use client'
import { useEffect, useState } from 'react'
import { store } from '@/lib/api'
import { Icon } from './icons'

export function HashtagFeld({ tags, setze }: { tags: string[]; setze: (t: string[]) => void }) {
  const [text, setText] = useState('')
  const [vorschlag, setVorschlag] = useState<string[]>([])
  const sauber = (t: string) => t.toLowerCase().replace(/[^\p{L}\p{N}_]/gu, '').slice(0, 40)
  const dazu = (roh: string) => {
    const neu = roh.split(/[\s,#]+/).map(sauber).filter(Boolean)
    if (neu.length) setze([...new Set([...tags, ...neu])].slice(0, 10))
    setText('')
  }
  useEffect(() => {
    const t = setTimeout(() => void store().searchHashtags(sauber(text)).then((h) => setVorschlag(h.map((x) => x.tag)), () => {}), 200)
    return () => clearTimeout(t)
  }, [text])
  return (
    <div>
      <label className="font-semibold">Hashtags
        <input className="feld mt-1 font-normal" value={text} placeholder="zum Beispiel: urlaub, hund" autoCapitalize="none" enterKeyHint="done"
          onChange={(e) => (/[\s,]$/.test(e.target.value) ? dazu(e.target.value) : setText(e.target.value))} onBlur={() => text && dazu(text)}
          onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); dazu(text) } }} />
      </label>
      <div className="mt-2 flex flex-wrap gap-2">
        {tags.map((t) => <button type="button" key={t} aria-label={`Hashtag ${t} entfernen`} onClick={() => setze(tags.filter((x) => x !== t))} className="anim-auf flex min-h-10 items-center gap-1 rounded-xl bg-akzent px-3 font-bold text-bg">#{t}<Icon name="zu" width={16} height={16} /></button>)}
        {tags.length < 10 && vorschlag.filter((t) => !tags.includes(t)).slice(0, 5).map((t) => <button type="button" key={t} onPointerDown={(e) => e.preventDefault()} onClick={() => dazu(t)} className="min-h-10 rounded-xl bg-flaeche2 px-3 font-semibold text-leise">#{t}</button>)}
      </div>
    </div>
  )
}
