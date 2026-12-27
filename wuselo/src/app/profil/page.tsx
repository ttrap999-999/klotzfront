'use client'
import Link from 'next/link'
import { useRouter, useSearchParams } from 'next/navigation'
import { Suspense, useCallback, useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { MeldenBlatt } from '@/components/melden'
import { Raster } from '@/components/raster'
import { Abzeichen, Avatar, Blatt, Frage, Kopf, Laedt, Leer, Person, Reiter } from '@/components/ui'
import { Zeile } from '@/components/video-blaetter'
import { beziehung, blockiere, entblocke, entfolge, folge, folgeListe, markierte, profilVon, store, videosVon } from '@/lib/api'
import { zahl } from '@/lib/format'
import type { FollowRow, Profile, VideoRow } from '@/lib/types'

function Inhalt() {
  const { me, fehler, melden } = useApp()
  const router = useRouter()
  const name = useSearchParams().get('u')
  const eigen = !name || name === me.username
  const [p, setP] = useState<Profile | null | undefined>(undefined)
  const [bez, setBez] = useState<{ folge: FollowRow['status'] | null; blockiert: boolean }>({ folge: null, blockiert: false })
  const [darfSchreiben, setDarf] = useState(false)
  const [tab, setTab] = useState<'videos' | 'likes' | 'saves'>('videos')
  const [rows, setRows] = useState<VideoRow[] | null>(null)
  const [blatt, setBlatt] = useState<'' | 'mehr' | 'melden' | 'blockieren' | 'follower' | 'folge'>('')

  const lade = useCallback(async () => {
    try {
      const x = await profilVon(eigen ? { id: me.id } : { username: name! })
      setP(x ?? null)
      if (x && !eigen) { const [b, d] = await Promise.all([beziehung(me.id, x.id), store().canMessage(x.id)]); setBez(b); setDarf(d) }
    } catch (e) { fehler(e); setP((v) => v ?? null) }
  }, [eigen, name, me.id, fehler])
  useEffect(() => { setP(undefined); void lade() }, [lade])
  const pid = p?.id
  useEffect(() => {
    if (!pid) return
    let an = true
    setRows(null)
    ;(tab === 'videos' || !eigen ? videosVon(pid) : markierte(tab, me.id)).then((r) => an && setRows(r), (e) => { if (an) { fehler(e); setRows([]) } })
    return () => { an = false }
  }, [pid, tab, eigen, me.id, bez.folge, bez.blockiert, fehler])

  if (p === undefined) return <Laedt />
  if (!p) return <><Kopf zurueck titel="Profil" /><Leer titel="Profil nicht gefunden" text="Es gibt dieses Profil nicht oder du kannst es nicht sehen." /></>
  const tu = async (f: () => Promise<unknown>) => { try { await f(); await lade() } catch (e) { fehler(e) } }
  const zu = () => setBlatt('')
  const versteckt = !eigen && p.is_private && bez.folge !== 'accepted' && !me.is_admin
  const zahlen = <>
    <span className="font-titel text-xl font-bold">{zahl(p.followers_count)}</span><span className="text-sm text-leise">Follower</span></>
  const zahlen2 = <><span className="font-titel text-xl font-bold">{zahl(p.following_count)}</span><span className="text-sm text-leise">Folgt</span></>
  const kl = 'grid min-h-12 min-w-20 justify-items-center content-center leading-tight'
  return (
    <>
      <Kopf titel={`@${p.username}`} zurueck={!eigen}>
        {eigen && me.is_admin && <Link aria-label="Adminbereich" href="/admin" className="grid h-14 w-12 place-items-center"><Icon name="schild" /></Link>}
        {eigen ? <Link aria-label="Einstellungen" href="/einstellungen" className="grid h-14 w-12 place-items-center"><Icon name="zahnrad" /></Link>
          : <button aria-label="Mehr" className="grid h-14 w-12 place-items-center" onClick={() => setBlatt('mehr')}><Icon name="mehr" /></button>}
      </Kopf>
      <main className="rollen flex-1">
        <div className="grid gap-4 p-4">
          <div className="flex items-center gap-4"><Avatar p={p} px={92} />
            <div className="min-w-0 flex-1"><p className="flex items-center gap-2"><span className="truncate font-titel text-2xl font-bold">{p.display_name}</span><Abzeichen p={p} /></p>
              <div className="flex gap-2">{eigen ? <><button className={kl} onClick={() => setBlatt('follower')}>{zahlen}</button><button className={kl} onClick={() => setBlatt('folge')}>{zahlen2}</button></> : <><div className={kl}>{zahlen}</div><div className={kl}>{zahlen2}</div></>}</div></div></div>
          {p.bio && <p className="break-words whitespace-pre-line">{p.bio}</p>}
          {p.banned_at && <p className="rounded-2xl bg-flaeche2 p-3 font-semibold text-gefahr">Dieses Profil ist gesperrt.</p>}
          <div className="flex gap-2">
            {eigen ? <Link href="/bearbeiten" className="knopf knopf-neben flex-1"><Icon name="stift" />Profil bearbeiten</Link>
              : bez.blockiert ? <button className="knopf knopf-neben flex-1" onClick={() => tu(() => entblocke(me.id, p.id))}>Blockierung aufheben</button> : <>
                <button className={`knopf flex-1 ${bez.folge ? 'knopf-neben' : 'knopf-haupt'}`} onClick={() => tu(() => (bez.folge ? entfolge(me.id, p.id) : folge(me.id, p.id)))}>{bez.folge === 'accepted' ? 'Du folgst' : bez.folge === 'pending' ? 'Angefragt' : 'Folgen'}</button>
                {darfSchreiben && <button className="knopf knopf-neben flex-1" onClick={() => router.push(`/chat?u=${encodeURIComponent(p.username)}`)}><Icon name="post" />Schreiben</button>}</>}
          </div>
        </div>
        {eigen && <Reiter wahl={tab} setze={setTab} liste={[['videos', 'Videos'], ['likes', 'Geliked'], ['saves', 'Gemerkt']]} />}
        {bez.blockiert ? <Leer titel="Blockiert" text="Du siehst keine Inhalte dieser Person." />
          : !rows ? <Laedt /> : rows.length ? <Raster rows={rows} von={tab === 'videos' || !eigen ? `von=${p.id}` : `marke=${tab}`} />
            : versteckt ? <Leer titel="Privates Konto" text={bez.folge === 'pending' ? 'Deine Anfrage ist unterwegs.' : 'Folge dieser Person, um ihre Videos zu sehen.'} />
              : eigen ? tab === 'videos' ? <Leer titel="Zeig, was du kannst" text="Hier erscheinen deine Videos."><Link href="/neu" className="knopf knopf-haupt">Video machen</Link></Leer> : <Leer titel="Noch leer" text={tab === 'likes' ? 'Tippe ein Video doppelt an, dann landet es hier.' : 'Gemerkte Videos findest du hier wieder.'} />
                : <Leer titel="Noch keine Videos" />}
      </main>
      {blatt === 'mehr' && <Blatt titel={p.display_name} zu={zu}>
        <Zeile icon="flagge" text="Person melden" onClick={() => setBlatt('melden')} />
        {!bez.blockiert && <Zeile icon="sperren" rot text="Blockieren" onClick={() => setBlatt('blockieren')} />}
        {me.is_admin && <Zeile icon="schild" text="Im Adminbereich öffnen" onClick={() => router.push(`/admin?u=${encodeURIComponent(p.username)}`)} />}</Blatt>}
      {blatt === 'melden' && <MeldenBlatt art="profile" id={p.id} zu={zu} />}
      {blatt === 'blockieren' && <Frage titel={`${p.display_name} blockieren?`} text="Ihr seht einander nicht mehr und könnt euch nicht schreiben. Das kannst du jederzeit rückgängig machen." ja="Blockieren" zu={zu}
        onJa={async () => { await tu(() => blockiere(me.id, p.id)); melden(`${p.display_name} ist blockiert`); zu() }} />}
      {(blatt === 'follower' || blatt === 'folge') && <FolgeBlatt art={blatt} zu={() => { zu(); void lade() }} />}
    </>
  )
}

function FolgeBlatt({ art, zu }: { art: 'follower' | 'folge'; zu: () => void }) {
  const { me, fehler } = useApp()
  const [liste, setListe] = useState<Profile[] | null>(null)
  useEffect(() => { folgeListe(me.id, art).then(setListe, fehler) }, [me.id, art, fehler])
  const raus = async (p: Profile) => {
    try { await (art === 'follower' ? entfolge(p.id, me.id) : entfolge(me.id, p.id)); setListe((l) => l!.filter((x) => x.id !== p.id)) } catch (e) { fehler(e) }
  }
  return <Blatt titel={art === 'follower' ? 'Deine Follower' : 'Du folgst'} zu={zu}>
    {!liste ? <Laedt /> : !liste.length ? <p className="py-8 text-center text-leise">{art === 'follower' ? 'Noch folgt dir niemand.' : 'Du folgst noch niemandem.'}</p>
      : <div className="-mx-4">{liste.map((p) => <Person key={p.id} p={p}><button className="min-h-11 rounded-xl bg-flaeche2 px-3 text-sm font-bold" onClick={() => raus(p)}>{art === 'follower' ? 'Entfernen' : 'Entfolgen'}</button></Person>)}</div>}
  </Blatt>
}
export default function Seite() { return <Suspense><Inhalt /></Suspense> }
