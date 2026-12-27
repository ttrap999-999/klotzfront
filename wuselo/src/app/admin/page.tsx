'use client'
import Link from 'next/link'
import { useSearchParams } from 'next/navigation'
import { Suspense, useCallback, useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { Blatt, Frage, Kopf, Laedt, Leer, Person, Reiter, Wahl, profilLink } from '@/components/ui'
import { faelle, loescheVideo, schliesse, store, sucheProfile, type Fall } from '@/lib/api'
import { vorWann } from '@/lib/format'
import type { Profile } from '@/lib/types'

const ART = { video: 'Video', comment: 'Kommentar', profile: 'Profil' }
function Inhalt() {
  const { me, fehler, melden } = useApp()
  const vorgabe = useSearchParams().get('u')
  const [tab, setTab] = useState<'open' | 'closed' | 'leute'>(vorgabe ? 'leute' : 'open')
  const [liste, setListe] = useState<Fall[] | null>(null)
  const [suche, setSuche] = useState(vorgabe ?? '')
  const [nur, setNur] = useState<'alle' | 'gesperrt'>('alle')
  const [leute, setLeute] = useState<Profile[] | null>(null)
  const [sperre, setSperre] = useState<{ p: Profile; fall?: Fall } | null>(null)
  const [loesche, setLoesche] = useState<Fall | null>(null)

  const lade = useCallback(async () => {
    if (!me.is_admin) return
    try {
      if (tab !== 'leute') return setListe(await faelle(me.id, tab))
      const l = suche.trim() ? await sucheProfile(suche) : await store().select('profiles', { order: 'created_at', limit: 200 })
      setLeute(nur === 'gesperrt' ? l.filter((p) => p.banned_at) : l)
    } catch (e) { fehler(e) }
  }, [tab, suche, nur, me.id, me.is_admin, fehler])
  useEffect(() => { setListe(null); const t = setTimeout(lade, tab === 'leute' ? 200 : 0); return () => clearTimeout(t) }, [lade, tab])
  if (!me.is_admin) return <><Kopf titel="Adminbereich" zurueck /><Leer titel="Nur für Admins" text="Dein Profil hat hier keinen Zutritt." /></>
  const tu = async (f: () => Promise<unknown>, text: string) => { try { await f(); melden(text); await lade() } catch (e) { fehler(e) } }
  const knopf = 'knopf min-h-11 px-3 text-sm'
  return (
    <>
      <Kopf titel="Adminbereich" zurueck />
      <Reiter wahl={tab} setze={setTab} liste={[['open', 'Offen'], ['closed', 'Erledigt'], ['leute', 'Personen']]} />
      <main className="rollen flex-1 p-3">
        {tab === 'leute' ? <>
          <input type="search" aria-label="Person suchen" className="feld mb-2" placeholder="Name suchen" value={suche} onChange={(e) => setSuche(e.target.value)} />
          <Wahl name="Filter" wahl={nur} setze={setNur} liste={[['alle', 'Alle'], ['gesperrt', 'Gesperrte']]} />
          <div className="-mx-3 mt-2">{!leute ? <Laedt /> : leute.map((p) => <Person key={p.id} p={p} unter={p.banned_at ? <span className="text-gefahr">Gesperrt: {p.ban_reason}</span> : undefined}>
            {p.id !== me.id && (p.banned_at ? <button className={`${knopf} knopf-neben`} onClick={() => tu(() => store().setBan(p.id, false, ''), 'Entsperrt')}>Entsperren</button> : <button className={`${knopf} knopf-gefahr`} onClick={() => setSperre({ p })}>Sperren</button>)}</Person>)}
            {leute && !leute.length && <Leer titel="Niemand gefunden" />}</div>
        </> : !liste ? <Laedt /> : !liste.length ? <Leer titel={tab === 'open' ? 'Alles geprüft' : 'Noch nichts erledigt'} text={tab === 'open' ? 'Es gibt keine offenen Meldungen.' : undefined} />
          : <ul className="grid gap-3">{liste.map((f) => {
            const weg = !f.video && !f.comment && !(f.type === 'profile' && f.person)
            return (
              <li key={f.key} className="grid gap-3 rounded-3xl bg-flaeche p-4">
                <div className="flex gap-3">
                  {f.video && <Link href={`/video?id=${f.video.id}`} aria-label="Gemeldetes Video ansehen" className="relative shrink-0"><img src={f.video.coverUrl} alt="" className="h-32 w-20 rounded-xl object-cover" /><Icon name="play" className="absolute inset-0 m-auto text-white drop-shadow" /></Link>}
                  <div className="min-w-0 flex-1"><p className="font-titel text-lg font-bold">{ART[f.type]}{f.meldungen.length > 1 && `, ${f.meldungen.length} Meldungen`}</p>
                    {f.person && <Link href={profilLink(f.person)} className="font-semibold text-link underline">@{f.person.username}</Link>}
                    {f.video && <p className="line-clamp-3 break-words">{f.video.description}</p>}
                    {f.comment && <p className="break-words">„{f.comment.body}“</p>}
                    {weg && <p className="text-leise">Schon gelöscht</p>}</div></div>
                <ul className="grid gap-1 text-sm">{f.meldungen.map((m) => <li key={m.id}><b>{m.reason}</b> <span className="text-leise">{vorWann(m.created_at)}</span>{m.details && <span className="block break-words">{m.details}</span>}</li>)}</ul>
                <div className="flex flex-wrap gap-2">
                  {tab === 'open' && <button className={`${knopf} knopf-neben`} onClick={() => tu(() => schliesse(f), 'Meldung erledigt')}><Icon name="haken" width={18} height={18} />{weg ? 'Erledigt' : 'In Ordnung'}</button>}
                  {!weg && f.type !== 'profile' && <button className={`${knopf} knopf-gefahr`} onClick={() => setLoesche(f)}>{ART[f.type]} löschen</button>}
                  {f.person && f.person.id !== me.id && !f.person.banned_at && <button className={`${knopf} knopf-gefahr`} onClick={() => setSperre({ p: f.person!, fall: f })}>Person sperren</button>}
                </div>
              </li>
            )
          })}</ul>}
      </main>
      {loesche && <Frage titel={`${ART[loesche.type]} löschen?`} text="Die Person bekommt eine Mitteilung. Das lässt sich nicht rückgängig machen." ja="Löschen" zu={() => setLoesche(null)}
        onJa={async () => { const f = loesche; await tu(async () => { if (f.video) await loescheVideo(f.video); else await store().remove('comments', { id: f.targetId }); await schliesse(f) }, 'Gelöscht'); setLoesche(null) }} />}
      {sperre && <SperrBlatt p={sperre.p} zu={() => setSperre(null)} onJa={async (grund) => { const s = sperre; await tu(async () => { await store().setBan(s.p.id, true, grund); if (s.fall) await schliesse(s.fall) }, 'Gesperrt'); setSperre(null) }} />}
    </>
  )
}
function SperrBlatt({ p, zu, onJa }: { p: Profile; zu: () => void; onJa: (grund: string) => Promise<void> }) {
  const [grund, setGrund] = useState('')
  const [laeuft, setLaeuft] = useState(false)
  return <Blatt titel={`@${p.username} sperren`} zu={zu} fuss={<button className="knopf knopf-gefahr w-full" disabled={!grund.trim() || laeuft} onClick={async () => { setLaeuft(true); await onJa(grund.trim()); setLaeuft(false) }}>Sperren</button>}>
    <p className="mb-3 text-leise">Profil und Videos sind dann für alle unsichtbar. Du kannst die Sperre wieder aufheben.</p>
    <label className="font-semibold">Grund, den die Person sieht<input className="feld mt-1 font-normal" maxLength={200} value={grund} onChange={(e) => setGrund(e.target.value)} /></label></Blatt>
}
export default function Seite() { return <Suspense><Inhalt /></Suspense> }
