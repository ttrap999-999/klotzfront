'use client'
import { usePathname, useRouter } from 'next/navigation'
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from 'react'
import { fehlertext, localStore, store, ungelesen } from '@/lib/api'
import type { Profile, ProfileDetails } from '@/lib/types'
import { Icon, Wusel, type IconName } from './icons'
import { Onboarding } from './onboarding'
import { PausenErinnerung } from './pause'
import { Laedt } from './ui'

type App = {
  me: Profile; details: ProfileDetails | null; ungelesen: { nachrichten: number; mitteilungen: number }
  neuLaden: () => Promise<void>; abmelden: () => void
  melden: (text: string) => void; fehler: (e: unknown) => void
}
const Ctx = createContext<App | null>(null)
export const useApp = () => useContext(Ctx)!

const OHNE_PROFIL = ['/impressum', '/datenschutz', '/regeln']

export function AppRahmen({ children }: { children: ReactNode }) {
  const pfad = usePathname().replace(/(.)\/$/, '$1')
  const [zustand, setZustand] = useState<'laedt' | 'neu' | 'da' | 'fehler'>('laedt')
  const [grund, setGrund] = useState('')
  const [me, setMe] = useState<Profile | null>(null)
  const [details, setDetails] = useState<ProfileDetails | null>(null)
  const [neu, setNeu] = useState({ nachrichten: 0, mitteilungen: 0 })
  const [toast, setToast] = useState<{ text: string; n: number } | null>(null)
  const uhr = useRef<ReturnType<typeof setTimeout>>(undefined)

  const melden = useCallback((text: string) => {
    clearTimeout(uhr.current)
    setToast({ text, n: Date.now() })
    uhr.current = setTimeout(() => setToast(null), 3200)
  }, [])
  const fehler = useCallback((e: unknown) => melden(fehlertext(e)), [melden])

  const lade = useCallback(async (id: string) => {
    const [p, d] = await Promise.all([store().select('profiles', { eq: { id } }), store().select('profile_details', { eq: { user_id: id } })])
    if (!p[0]) return setZustand('neu')
    setMe(p[0])
    setDetails(d[0] ?? null)
    setZustand('da')
  }, [])
  const start = useCallback(async () => {
    setZustand('laedt')
    try {
      const id = await store().init()
      if (id) await lade(id)
      else setZustand('neu')
    } catch (e) {
      setGrund(fehlertext(e))
      setZustand('fehler')
    }
  }, [lade])
  useEffect(() => void start(), [start])

  const meId = me?.id
  useEffect(() => {
    if (!meId) return
    const zaehle = () => void ungelesen(meId).then(setNeu, () => {})
    zaehle()
    const ab = [store().subscribe('messages', zaehle), store().subscribe('notifications', zaehle)]
    // Auch nach dem Aufwecken des Handys aktuell sein.
    const wach = () => { if (document.visibilityState === 'visible') zaehle() }
    document.addEventListener('visibilitychange', wach)
    return () => { ab.forEach((f) => f()); document.removeEventListener('visibilitychange', wach) }
  }, [meId])

  const app = useMemo<App | null>(() => me && {
    me, details, ungelesen: neu, melden, fehler,
    neuLaden: () => lade(me.id),
    abmelden: () => { setMe(null); setZustand('neu') },
  }, [me, details, neu, melden, fehler, lade])

  const frei = OHNE_PROFIL.includes(pfad)
  const mitLeiste = !['/neu', '/chat', ...OHNE_PROFIL].includes(pfad)
  let inhalt: ReactNode
  if (frei) inhalt = children
  else if (zustand === 'laedt') inhalt = <div className="grid flex-1 place-items-center"><Laedt text="Wuselo startet" /></div>
  else if (zustand === 'fehler') inhalt = (
    <div className="grid flex-1 place-content-center justify-items-center gap-4 p-8 text-center">
      <Wusel width={96} height={96} /><h1 className="text-2xl">Wuselo kommt nicht durch</h1><p className="text-leise">{grund}</p>
      <button className="knopf knopf-haupt" onClick={start}>Noch einmal versuchen</button>
    </div>
  )
  else if (zustand === 'neu' || !app) inhalt = <Onboarding fertig={lade} />
  else if (app.me.banned_at) inhalt = <Gesperrt />
  else inhalt = <>{children}{mitLeiste && <Leiste pfad={pfad} />}<PausenErinnerung /></>

  return (
    <Ctx.Provider value={app}>
      <div className="rahmen" key={meId ?? 'x'}>{inhalt}</div>
      <div role="status" className="pointer-events-none fixed inset-x-0 top-0 z-50 flex justify-center p-4 pt-[max(1rem,env(safe-area-inset-top))]">
        {toast && <div key={toast.n} className="anim-auf max-w-sm rounded-2xl bg-text px-5 py-3 text-center font-semibold text-bg shadow-lg" ref={(el) => {
          // Über offenen Dialogen anzeigen (oberste Ebene).
          if (el && 'showPopover' in el && !el.matches(':popover-open')) try { el.showPopover() } catch { /* ohne Popover bleibt die normale Ebene */ }
        }} popover="manual" style={{ inset: 'max(1rem, env(safe-area-inset-top)) 0 auto', margin: '0 auto', border: 0 }}>{toast.text}</div>}
      </div>
    </Ctx.Provider>
  )
}

function Leiste({ pfad }: { pfad: string }) {
  const { ungelesen: n } = useApp()
  const post = n.nachrichten + n.mitteilungen
  const punkte: [string, IconName, string][] = [['/', 'feed', 'Videos'], ['/suche', 'suche', 'Suche'], ['/neu', 'plus', 'Neues Video'], ['/postfach', 'post', 'Postfach'], ['/profil', 'person', 'Profil']]
  const router = useRouter()
  return (
    <nav aria-label="Hauptmenü" className="grid shrink-0 grid-cols-5 border-t border-linie bg-flaeche pb-[env(safe-area-inset-bottom)]">
      {punkte.map(([ziel, icon, name]) => {
        const an = pfad === ziel
        return (
          <button key={ziel} onClick={() => router.push(ziel)} aria-current={an ? 'page' : undefined} aria-label={name + (ziel === '/postfach' && post ? `, ${post} neu` : '')}
            className={`relative flex h-16 flex-col items-center justify-center gap-0.5 text-xs font-semibold transition-colors ${an ? 'text-text' : 'text-leise'}`}>
            {ziel === '/neu'
              ? <span className="grid h-11 w-14 -rotate-6 place-items-center rounded-2xl bg-haupt text-auf-haupt transition-transform active:scale-90"><Icon name="plus" strokeWidth={3} /></span>
              : <><Icon name={icon} voll={false} strokeWidth={an ? 2.6 : 2} /><span>{name}</span></>}
            {ziel === '/postfach' && post > 0 && <span className="anim-huepf absolute top-1.5 left-1/2 ml-2 min-w-5 rounded-full bg-haupt px-1 text-center text-xs leading-5 font-bold text-auf-haupt">{post > 99 ? '99+' : post}</span>}
          </button>
        )
      })}
    </nav>
  )
}

function Gesperrt() {
  const { me, abmelden, fehler } = useApp()
  const lokal = localStore()
  const [sicher, setSicher] = useState(false)
  return (
    <div className="grid flex-1 place-content-center justify-items-center gap-4 p-8 text-center">
      <Icon name="sperren" width={64} height={64} className="text-gefahr" />
      <h1 className="text-2xl">Dein Profil ist gesperrt</h1>
      <p className="text-leise">{me.ban_reason ? `Grund: ${me.ban_reason}` : 'Du hast gegen die Regeln verstoßen.'}</p>
      <a href="/regeln" className="font-semibold text-link underline">Regeln lesen</a>
      <a href="/impressum" className="font-semibold text-link underline">Einspruch: Kontakt im Impressum</a>
      {lokal && <button className="knopf knopf-neben" onClick={() => { lokal.switchTo(null); abmelden() }}>Anderes Profil wählen</button>}
      <button className="knopf knopf-gefahr" onClick={async () => {
        if (!sicher) return setSicher(true)
        try { await store().deleteAccount(); abmelden() } catch (e) { fehler(e) }
      }}>{sicher ? 'Wirklich alles löschen' : 'Profil und Daten löschen'}</button>
    </div>
  )
}
