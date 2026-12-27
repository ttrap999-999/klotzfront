'use client'
import Link from 'next/link'
import { useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon, Wusel, type IconName } from '@/components/icons'
import { pausenMinuten, setzePause } from '@/components/pause'
import { installiere, useInstall } from '@/components/pwa'
import { Blatt, Frage, Kopf, Person, Schalter, Wahl } from '@/components/ui'
import { blockierte, entblocke, localStore, store } from '@/lib/api'
import type { Profile } from '@/lib/types'

type Schema = 'auto' | 'hell' | 'dunkel'
export default function Einstellungen() {
  const { me, details, neuLaden, abmelden, melden, fehler } = useApp()
  const lokal = localStore()
  const angebot = useInstall()
  const [schema, setSchema] = useState<Schema>(() => (localStorage.getItem('wuselo.schema') as Schema) ?? 'auto')
  const [pause, setPause] = useState(pausenMinuten)
  const [blatt, setBlatt] = useState<'' | 'profile' | 'blockiert' | 'loeschen' | 'oeffentlich'>('')
  const [sperrliste, setSperrliste] = useState<Profile[]>([])
  const zu = () => setBlatt('')
  const installiert = matchMedia('(display-mode: standalone)').matches || (navigator as { standalone?: boolean }).standalone
  const iphone = /iPhone|iPad/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1)
  const jung = details ? new Date(details.birthdate) > new Date(new Date().setFullYear(new Date().getFullYear() - 18)) : false
  useEffect(() => { blockierte(me.id).then(setSperrliste, fehler) }, [me.id, fehler])
  const privat = async (an: boolean) => { try { await store().update('profiles', { id: me.id }, { is_private: an }); await neuLaden(); melden(an ? 'Dein Konto ist privat' : 'Dein Konto ist öffentlich') } catch (e) { fehler(e) } }
  const abschnitt = (titel: string, inhalt: React.ReactNode) => <section className="rounded-3xl bg-flaeche p-4"><h2 className="mb-1 text-lg">{titel}</h2>{inhalt}</section>
  const zeile = (icon: IconName, text: string, onClick: () => void, extra?: string, rot?: boolean) => <button onClick={onClick} className={`flex min-h-14 w-full items-center gap-3 text-left font-semibold ${rot ? 'text-gefahr' : ''}`}><Icon name={icon} /><span className="flex-1">{text}</span>{extra && <span className="text-leise">{extra}</span>}<Icon name="weiter" width={18} height={18} className="text-leise" /></button>
  const link = (href: string, icon: IconName, text: string) => <Link href={href} className="flex min-h-14 items-center gap-3 font-semibold"><Icon name={icon} /><span className="flex-1">{text}</span><Icon name="weiter" width={18} height={18} className="text-leise" /></Link>
  return (
    <>
      <Kopf titel="Einstellungen" zurueck="/profil" />
      <main className="rollen grid flex-1 content-start gap-3 p-3">
        {!installiert && (angebot || iphone) && abschnitt('Als App installieren', angebot
          ? <button className="knopf knopf-haupt mt-2 w-full" onClick={installiere}><Icon name="handy" />Wuselo installieren</button>
          : <p className="text-leise">Tippe in Safari unten auf Teilen und dann auf „Zum Home-Bildschirm“.</p>)}
        {abschnitt('Aussehen', <div className="mt-2"><Wahl name="Farbschema" wahl={schema} setze={(s) => { setSchema(s); localStorage.setItem('wuselo.schema', s); dispatchEvent(new Event('wuselo.schema')) }} liste={[['auto', 'Automatisch'], ['hell', 'Hell'], ['dunkel', 'Dunkel']]} /></div>)}
        {abschnitt('Bildschirmpause', <><p className="mb-2 text-sm text-leise">Wuselo erinnert dich, wenn du so lange am Stück geschaut hast.</p>
          <Wahl name="Bildschirmpause" wahl={pause} setze={(m) => { setPause(m); setzePause(m) }} liste={[[0, 'Aus'], [15, '15 Min.'], [30, '30 Min.'], [60, '60 Min.']]} /></>)}
        {abschnitt('Privatsphäre', <>
          <Schalter an={me.is_private} setze={(an) => (an || !jung ? privat(an) : setBlatt('oeffentlich'))} name="Privates Konto" text="Nur Leute, die du annimmst, sehen deine Videos." />
          {zeile('sperren', 'Blockierte Personen', () => setBlatt('blockiert'), String(sperrliste.length))}</>)}
        {lokal && abschnitt('Auf diesem Gerät', <><p className="mb-1 text-sm text-leise">Wuselo läuft gerade im Gerätemodus: Videos, Nachrichten und Profile bleiben auf diesem Gerät. Wechsle das Profil, um beide Seiten eines Gesprächs auszuprobieren.</p>{zeile('person', 'Profil wechseln', () => setBlatt('profile'), `@${me.username}`)}</>)}
        {!lokal && abschnitt('Dein Zugang', <p className="text-sm text-leise">Dein Profil hängt an diesem Browser, denn es gibt keine Anmeldung. Löschst du die Browserdaten, kommst du nicht mehr hinein.</p>)}
        {abschnitt('Rechtliches', <>{link('/regeln', 'schild', 'Regeln')}{link('/datenschutz', 'schloss', 'Datenschutz')}{link('/impressum', 'text', 'Impressum')}{me.is_admin && link('/admin', 'flagge', 'Adminbereich')}</>)}
        {abschnitt('Profil löschen', zeile('muell', 'Profil und alle Daten löschen', () => setBlatt('loeschen'), undefined, true))}
        <p className="flex items-center justify-center gap-2 p-4 text-sm text-leise"><Wusel width={28} height={28} />Wuselo 1.0</p>
      </main>
      {blatt === 'oeffentlich' && <Frage titel="Konto öffentlich machen?" text="Dann sehen alle bei Wuselo deine Videos, auch Fremde. Wir empfehlen dir, bis 18 privat zu bleiben. Offene Anfragen werden angenommen." ja="Trotzdem öffentlich" zu={zu} onJa={async () => { await privat(false); zu() }} />}
      {blatt === 'loeschen' && <Frage titel="Wirklich alles löschen?" text="Dein Profil, deine Videos, Kommentare, Likes und Nachrichten werden sofort und für immer gelöscht." ja="Alles endgültig löschen" zu={zu} onJa={async () => { try { await store().deleteAccount(); melden('Alles gelöscht'); abmelden() } catch (e) { fehler(e) } }} />}
      {blatt === 'blockiert' && <Blatt titel="Blockierte Personen" zu={zu}><div className="-mx-4">{sperrliste.map((p) => <Person key={p.id} p={p}><button className="min-h-11 rounded-xl bg-flaeche2 px-3 text-sm font-bold" onClick={async () => { try { await entblocke(me.id, p.id); setSperrliste(sperrliste.filter((x) => x.id !== p.id)) } catch (e) { fehler(e) } }}>Aufheben</button></Person>)}</div>{!sperrliste.length && <p className="py-6 text-center text-leise">Du hast niemanden blockiert.</p>}</Blatt>}
      {blatt === 'profile' && lokal && <Blatt titel="Profil wechseln" zu={zu}><div className="-mx-4">{lokal.localProfiles().map((p) => <Person key={p.id} p={p} onClick={() => { lokal.switchTo(p.id); location.assign('/profil') }}>{p.id === me.id && <Icon name="haken" className="text-akzent" />}</Person>)}</div>
        <button className="knopf knopf-haupt mt-3 w-full" onClick={() => { lokal.switchTo(null); abmelden() }}><Icon name="plus" />Neues Profil</button></Blatt>}
    </>
  )
}
