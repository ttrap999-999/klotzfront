'use client'
import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { useEffect, useRef, useState, type ReactNode } from 'react'
import { store } from '@/lib/api'
import type { Profile } from '@/lib/types'
import { Icon, Wusel } from './icons'

export function Laedt({ text = 'Wird geladen' }: { text?: string }) {
  return <div role="status" className="grid justify-items-center gap-2 p-10 text-leise"><Wusel rennt width={64} height={64} /><span className="font-semibold">{text}</span></div>
}
export function Leer({ titel, text, children }: { titel: string; text?: string; children?: ReactNode }) {
  return (
    <div className="anim-ein grid justify-items-center gap-3 p-10 text-center">
      <Wusel width={80} height={80} /><h2 className="text-xl">{titel}</h2>{text && <p className="max-w-xs text-leise">{text}</p>}{children}
    </div>
  )
}

export function Kopf({ titel, zurueck, children }: { titel: ReactNode; zurueck?: boolean | string; children?: ReactNode }) {
  const router = useRouter()
  return (
    <header className="flex shrink-0 items-center gap-1 px-2 pt-[env(safe-area-inset-top)]">
      {zurueck
        ? <button aria-label="Zurück" className="grid h-14 w-12 place-items-center" onClick={() => (typeof zurueck === 'string' ? router.push(zurueck) : history.length > 1 ? router.back() : router.push('/'))}><Icon name="zurueck" /></button>
        : <span className="w-2" />}
      <h1 className="min-w-0 flex-1 truncate py-3 text-2xl">{titel}</h1>
      {children}
    </header>
  )
}

const bilder = new Map<string, string>()
const FARBEN = ['#ff6b2c', '#0b7355', '#2f6fb5', '#b8860b', '#a63d6b', '#4d7a1f']
export function Avatar({ p, px = 44, className = '' }: { p: Profile; px?: number; className?: string }) {
  const [url, setUrl] = useState(p.avatar_path ? bilder.get(p.avatar_path) : undefined)
  useEffect(() => {
    let an = true
    if (!p.avatar_path) return setUrl(undefined)
    void store().urls('avatars', [p.avatar_path]).then((u) => {
      bilder.set(p.avatar_path!, u[p.avatar_path!])
      if (an) setUrl(u[p.avatar_path!])
    })
    return () => { an = false }
  }, [p.avatar_path])
  const stil = { width: px, height: px, borderRadius: '38% 42% 40% 44%' }
  if (p.username === 'wusel' && p.demo) return <span className={`grid shrink-0 place-items-center bg-[#5fe0b0] ${className}`} style={stil}><Wusel width={px * 0.8} height={px * 0.8} /></span>
  if (url) return <img src={url} alt="" className={`shrink-0 bg-flaeche2 object-cover ${className}`} style={stil} />
  const farbe = FARBEN[[...p.id].reduce((n, c) => n + c.charCodeAt(0), 0) % FARBEN.length]
  return <span aria-hidden="true" className={`grid shrink-0 place-items-center font-titel font-bold ${className}`} style={{ ...stil, background: farbe, color: farbe === '#ff6b2c' || farbe === '#b8860b' ? '#1f0c00' : '#fff', fontSize: px * 0.45 }}>{[...p.display_name][0]?.toUpperCase()}</span>
}

export const profilLink = (p: Profile) => `/profil?u=${encodeURIComponent(p.username)}`
export function Abzeichen({ p }: { p: Profile }) {
  return <>
    {p.demo && <span className="rounded-md bg-flaeche2 px-1.5 py-0.5 text-xs font-bold text-leise [text-shadow:none]">Demo</span>}
    {p.is_admin && <span className="rounded-md bg-akzent px-1.5 py-0.5 text-xs font-bold text-bg [text-shadow:none]">Admin</span>}
    {p.is_private && <Icon name="schloss" width={15} height={15} role="img" aria-label="Privates Konto" aria-hidden={false} className="shrink-0 text-leise" />}
  </>
}
export function Person({ p, unter, children, onClick }: { p: Profile; unter?: ReactNode; children?: ReactNode; onClick?: () => void }) {
  const innen = <><Avatar p={p} /><span className="min-w-0 flex-1 text-left"><span className="flex items-center gap-1.5"><span className="truncate font-bold">{p.display_name}</span><Abzeichen p={p} /></span><span className="block truncate text-sm text-leise">{unter ?? `@${p.username}`}</span></span></>
  return (
    <div className="flex items-center gap-3 px-4 py-2">
      {onClick ? <button className="flex min-h-12 min-w-0 flex-1 items-center gap-3" onClick={onClick}>{innen}</button> : <Link className="flex min-h-12 min-w-0 flex-1 items-center gap-3" href={profilLink(p)}>{innen}</Link>}
      {children}
    </div>
  )
}

/** Blatt von unten. Nutzt <dialog>: Fokus, Esc und die Zurück-Geste funktionieren von selbst. */
export function Blatt({ titel, zu, children, fuss }: { titel: string; zu: () => void; children: ReactNode; fuss?: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null)
  useEffect(() => { const d = ref.current!; if (!d.open) d.showModal(); return () => d.close() }, [])
  return (
    <dialog ref={ref} className="blatt" aria-label={titel} onCancel={(e) => { if (e.target === e.currentTarget) { e.preventDefault(); zu() } }}
      onClick={(e) => { e.stopPropagation(); if (e.target === e.currentTarget) zu() }} onPointerDown={(e) => e.stopPropagation()}>
      <div className="flex shrink-0 items-center pr-2 pl-5"><h2 className="flex-1 py-4 text-xl">{titel}</h2>
        <button aria-label="Schließen" className="grid h-12 w-12 place-items-center" onClick={zu}><Icon name="zu" /></button></div>
      <div className="rollen min-h-0 flex-1 px-5 pb-5">{children}</div>
      {fuss && <div className="shrink-0 border-t border-linie p-3 pb-[max(.75rem,env(safe-area-inset-bottom))]">{fuss}</div>}
    </dialog>
  )
}
/** Bestätigung für alles, was sich nicht zurücknehmen lässt. */
export function Frage({ titel, text, ja, onJa, zu }: { titel: string; text: string; ja: string; onJa: () => void | Promise<void>; zu: () => void }) {
  const [laeuft, setLaeuft] = useState(false)
  return <Blatt titel={titel} zu={zu}><p className="mb-5 text-leise">{text}</p><div className="grid gap-2">
    <button className="knopf knopf-gefahr" disabled={laeuft} onClick={async () => { setLaeuft(true); try { await onJa() } finally { setLaeuft(false) } }}>{ja}</button>
    <button className="knopf knopf-neben" onClick={zu}>Abbrechen</button></div></Blatt>
}

export function Schalter({ an, setze, name, text, disabled }: { an: boolean; setze: (b: boolean) => void; name: string; text?: string; disabled?: boolean }) {
  return (
    <button role="switch" aria-checked={an} disabled={disabled} onClick={() => setze(!an)} className="flex min-h-14 w-full items-center gap-4 text-left">
      <span className="flex-1"><span className="block font-semibold">{name}</span>{text && <span className="block text-sm text-leise">{text}</span>}</span>
      <span className={`h-8 w-14 shrink-0 rounded-full p-1 transition-colors ${an ? 'bg-akzent' : 'bg-linie'}`}><span className={`block h-6 w-6 rounded-full bg-flaeche transition-transform ${an ? 'translate-x-6' : ''}`} /></span>
    </button>
  )
}
export function Reiter<T extends string>({ wahl, setze, liste }: { wahl: T; setze: (t: T) => void; liste: [T, string][] }) {
  return <div role="tablist" className="flex shrink-0 border-b border-linie px-2">{liste.map(([id, name]) => (
    <button key={id} role="tab" aria-selected={wahl === id} onClick={() => setze(id)} className={`min-h-12 flex-1 border-b-3 font-bold transition-colors ${wahl === id ? 'border-haupt text-text' : 'border-transparent text-leise'}`}>{name}</button>
  ))}</div>
}
/** Auswahl aus wenigen Möglichkeiten */
export function Wahl<T extends string | number>({ wahl, setze, liste, name }: { wahl: T; setze: (t: T) => void; liste: [T, string][]; name: string }) {
  return <div role="radiogroup" aria-label={name} className="flex gap-1 rounded-2xl bg-flaeche2 p-1">{liste.map(([id, n]) => (
    <button key={id} role="radio" aria-checked={wahl === id} onClick={() => setze(id)} className={`min-h-11 flex-1 rounded-xl px-1 text-sm font-bold transition-colors ${wahl === id ? 'bg-flaeche text-text shadow-sm' : 'text-leise'}`}>{n}</button>
  ))}</div>
}
