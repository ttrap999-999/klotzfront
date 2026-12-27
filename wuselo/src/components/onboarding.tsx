'use client'
import { useState } from 'react'
import { fehlertext, localStore, store } from '@/lib/api'
import { Icon, Wusel } from './icons'
import { RechtText, TITEL, type Recht } from './recht'
import { Blatt, Person } from './ui'

const A = ['flinker', 'wilder', 'leiser', 'bunter', 'kecker', 'munterer', 'schlauer', 'runder']
const B = ['dachs', 'igel', 'otter', 'spatz', 'luchs', 'frosch', 'hamster', 'fink']
const wuerfle = () => { const r = (n: number) => Math.floor(Math.random() * n); return `${A[r(8)]}_${B[r(8)]}_${10 + r(990)}` }
const alter = (iso: string) => {
  const g = new Date(iso), h = new Date()
  return h.getFullYear() - g.getFullYear() - (h < new Date(h.getFullYear(), g.getMonth(), g.getDate()) ? 1 : 0)
}

export function Onboarding({ fertig }: { fertig: (id: string) => Promise<void> }) {
  const lokal = localStore()
  const [vorhanden] = useState(() => lokal?.localProfiles().filter((p) => !p.demo) ?? [])
  const [neu, setNeu] = useState(vorhanden.length === 0)
  const [username, setUsername] = useState(wuerfle)
  const [tag, setTag] = useState('')
  const [monat, setMonat] = useState('')
  const [jahr, setJahr] = useState('')
  const [eltern, setEltern] = useState(false)
  const [regeln, setRegeln] = useState(false)
  const [fehler, setFehler] = useState('')
  const [laeuft, setLaeuft] = useState(false)
  const [recht, setRecht] = useState<Recht | null>(null)
  // Wer zu jung ist, soll nicht einfach ein anderes Datum probieren.
  const [zuJung, setZuJung] = useState(() => sessionStorage.getItem('wuselo.jung') === '1')

  const iso = `${jahr}-${monat.padStart(2, '0')}-${tag.padStart(2, '0')}`
  const d = new Date(iso + 'T12:00:00')
  const gueltig = /^\d{4}-\d\d-\d\d$/.test(iso) && d.getDate() === Number(tag) && Number(jahr) >= 1900 && d < new Date()
  const jahre = gueltig ? alter(iso) : null

  async function los(e: React.FormEvent) {
    e.preventDefault()
    setFehler('')
    if (!gueltig) return setFehler('Gib dein Geburtsdatum vollständig ein, zum Beispiel 14, 5, 2005.')
    if (jahre! < 13) { sessionStorage.setItem('wuselo.jung', '1'); return setZuJung(true) }
    const name = username.trim().toLowerCase()
    if (!/^[a-z0-9._]{3,24}$/.test(name)) return setFehler('Der Name braucht 3 bis 24 Zeichen: Buchstaben ohne Umlaute, Zahlen, Punkt oder Unterstrich.')
    if (jahre! < 16 && !eltern) return setFehler('Unter 16 brauchst du die Erlaubnis deiner Eltern.')
    if (!regeln) return setFehler('Bestätige bitte die Regeln und den Datenschutz.')
    setLaeuft(true)
    try {
      await fertig(await store().createProfile({ username: name, display_name: name, birthdate: iso, parental_consent: eltern }))
    } catch (e) { setFehler(fehlertext(e)) }
    setLaeuft(false)
  }

  if (zuJung) return (
    <div className="grid flex-1 place-content-center justify-items-center gap-4 p-8 text-center">
      <Wusel width={110} height={110} /><h1 className="text-3xl">Schön, dass du da bist</h1>
      <p className="text-leise">Wuselo ist ab 13 Jahren. Komm gern wieder, wenn du so weit bist. Wir haben nichts von dir gespeichert.</p>
    </div>
  )
  if (!neu) return (
    <div className="rollen flex-1 p-4 pt-[max(2rem,env(safe-area-inset-top))]">
      <div className="mb-6 grid justify-items-center gap-2 text-center"><Wusel width={100} height={100} /><h1 className="text-3xl">Wer schaut?</h1></div>
      {vorhanden.map((p) => <Person key={p.id} p={p} onClick={() => { lokal!.switchTo(p.id); void fertig(p.id) }} />)}
      <button className="knopf knopf-haupt mt-4 w-full" onClick={() => setNeu(true)}><Icon name="plus" />Neues Profil</button>
    </div>
  )
  const zahlFeld = (name: string, wert: string, setze: (s: string) => void, max: number, bsp: string) => (
    <label className="block text-sm font-semibold text-leise">{name}
      <input className="feld mt-1 text-center font-bold" inputMode="numeric" value={wert} placeholder={bsp} maxLength={max} onChange={(e) => setze(e.target.value.replace(/\D/g, ''))} />
    </label>
  )
  return (
    <form onSubmit={los} noValidate className="rollen flex flex-1 flex-col gap-5 p-6 pt-[max(1.5rem,env(safe-area-inset-top))] pb-[max(1.5rem,env(safe-area-inset-bottom))]">
      <div className="mt-auto grid justify-items-center gap-1 text-center">
        <Wusel rennt width={116} height={116} />
        <h1 className="text-5xl tracking-tight">Wuselo</h1>
        <p className="text-leise">Kurze Videos, kein Stillstand. Ohne E-Mail und ohne Passwort.</p>
      </div>
      <fieldset>
        <legend className="mb-1 font-bold">Wann bist du geboren?</legend>
        <div className="grid grid-cols-[1fr_1fr_1.5fr] gap-2">{zahlFeld('Tag', tag, setTag, 2, '14')}{zahlFeld('Monat', monat, setMonat, 2, '5')}{zahlFeld('Jahr', jahr, setJahr, 4, '2005')}</div>
        <p className="mt-1.5 text-sm text-leise">Das sieht niemand außer dir.</p>
      </fieldset>
      <label className="font-bold">Dein Name bei Wuselo
        <span className="mt-1 flex gap-2">
          <input className="feld font-semibold" value={username} autoCapitalize="none" autoCorrect="off" spellCheck={false} maxLength={24} onChange={(e) => setUsername(e.target.value)} />
          <button type="button" aria-label="Anderen Namen vorschlagen" className="knopf knopf-neben px-3" onClick={() => setUsername(wuerfle())}><Icon name="drehen" /></button>
        </span>
      </label>
      {jahre !== null && jahre >= 13 && jahre < 16 && <Haken an={eltern} setze={setEltern}>Meine Eltern erlauben mir, Wuselo zu benutzen.</Haken>}
      {jahre !== null && jahre >= 13 && jahre < 18 && <p className="anim-auf rounded-2xl bg-flaeche2 p-3 text-sm">Weil du unter 18 bist, startet dein Konto privat: Nur Leute, die du annimmst, sehen deine Videos.</p>}
      <Haken an={regeln} setze={setRegeln}>Ich halte mich an die <button type="button" className="font-semibold text-link underline" onClick={() => setRecht('regeln')}>Regeln</button> und habe den <button type="button" className="font-semibold text-link underline" onClick={() => setRecht('datenschutz')}>Datenschutz</button> gelesen.</Haken>
      {fehler && <p role="alert" className="font-semibold text-gefahr">{fehler}</p>}
      <button className="knopf knopf-haupt text-lg" disabled={laeuft}>{laeuft ? 'Einen Moment' : 'Loswuseln'}</button>
      <p className="mb-auto text-center text-sm"><button type="button" className="text-leise underline" onClick={() => setRecht('impressum')}>Impressum</button></p>
      {recht && <Blatt titel={TITEL[recht]} zu={() => setRecht(null)}><RechtText art={recht} /></Blatt>}
    </form>
  )
}

export function Haken({ an, setze, children }: { an: boolean; setze: (b: boolean) => void; children: React.ReactNode }) {
  return (
    <label className="flex min-h-12 items-center gap-3">
      <input type="checkbox" className="peer sr-only" checked={an} onChange={(e) => setze(e.target.checked)} />
      <span className={`grid h-8 w-8 shrink-0 place-items-center rounded-xl border-2 peer-focus-visible:outline-3 peer-focus-visible:outline-akzent ${an ? 'border-akzent bg-akzent text-bg' : 'border-leise'}`}>{an && <Icon name="haken" width={20} height={20} strokeWidth={3} />}</span>
      <span>{children}</span>
    </label>
  )
}
