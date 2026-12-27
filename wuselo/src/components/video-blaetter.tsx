'use client'
import { Meldung } from '@/lib/meldung'
import { useEffect, useState } from 'react'
import { aendereVideo, blockiere, findeHashtags, folgeListe, loescheVideo, sende, store, unterhaltungen } from '@/lib/api'
import type { Profile, Video, Visibility } from '@/lib/types'
import { useApp } from './app'
import { HashtagFeld } from './hashtags'
import { Icon, type IconName } from './icons'
import { MeldenBlatt } from './melden'
import { Avatar, Blatt, Frage, Wahl } from './ui'

export function Zeile({ icon, text, onClick, rot }: { icon: IconName; text: string; onClick: () => void; rot?: boolean }) {
  return <button onClick={onClick} className={`flex min-h-14 w-full items-center gap-4 text-left font-semibold ${rot ? 'text-gefahr' : ''}`}><Icon name={icon} />{text}</button>
}

async function alsDatei(v: Video) {
  const blob = await (await fetch(v.videoUrl)).blob()
  const typ = blob.type.split(';')[0] || 'video/mp4'
  return new File([blob], `wuselo-${v.author.username}.${typ.includes('mp4') ? 'mp4' : 'webm'}`, { type: typ })
}

export function TeilenBlatt({ video, zu }: { video: Video; zu: () => void }) {
  const { me, melden, fehler } = useApp()
  const [leute, setLeute] = useState<Profile[] | null>(null)
  const [gesendet, setGesendet] = useState<string[]>([])
  const online = store().mode === 'online'
  const oeffentlich = video.visibility === 'public'
  const link = `${location.origin}/video?id=${video.id}`
  useEffect(() => {
    Promise.all([unterhaltungen(me.id), folgeListe(me.id, 'folge')])
      .then(([u, f]) => setLeute([...new Map([...u.map((x) => x.person), ...f].map((p) => [p.id, p])).values()].slice(0, 30)), fehler)
  }, [me.id, fehler])

  const an = async (p: Profile) => {
    setGesendet((g) => [...g, p.id])
    try { await sende(me.id, p.id, '', video.id); melden(`An ${p.display_name} gesendet`) } catch (e) { setGesendet((g) => g.filter((x) => x !== p.id)); fehler(e) }
  }
  const system = async () => {
    try {
      if (online) await navigator.share({ title: `Video von ${video.author.display_name}`, url: link })
      else {
        const files = [await alsDatei(video)]
        if (!navigator.canShare?.({ files })) return speichern()
        await navigator.share({ files })
      }
    } catch (e) { if ((e as Error).name !== 'AbortError') fehler(new Meldung('Teilen hat nicht geklappt.')) }
  }
  const speichern = async () => {
    try {
      const f = await alsDatei(video)
      const a = Object.assign(document.createElement('a'), { href: URL.createObjectURL(f), download: f.name })
      a.click()
      setTimeout(() => URL.revokeObjectURL(a.href), 60000)
      melden('Video gespeichert')
    } catch (e) { fehler(e) }
  }
  return (
    <Blatt titel="Teilen" zu={zu}>
      {oeffentlich && <>
        <h3 className="mb-2 font-sans text-sm text-leise">Als Nachricht senden</h3>
        {leute && !leute.length && <p className="mb-3 text-sm">Folge jemandem, dann kannst du das Video hier direkt schicken.</p>}
        <div className="ohne-leiste -mx-5 mb-3 flex gap-3 overflow-x-auto px-5">
          {leute?.map((p) => <button key={p.id} disabled={gesendet.includes(p.id)} onClick={() => an(p)} aria-label={`An ${p.display_name} senden`} className="grid w-20 shrink-0 justify-items-center gap-1 text-center text-sm font-semibold">
            <span className="relative"><Avatar p={p} px={60} />{gesendet.includes(p.id) && <span className="anim-huepf absolute -right-1 -bottom-1 grid h-7 w-7 place-items-center rounded-full bg-akzent text-bg"><Icon name="haken" width={18} height={18} strokeWidth={3} /></span>}</span>
            <span className="w-full truncate">{p.display_name}</span></button>)}
        </div>
        {online && <Zeile icon="link" text="Link kopieren" onClick={() => navigator.clipboard.writeText(link).then(() => { melden('Link kopiert'); zu() }, () => fehler(new Meldung('Kopieren hat nicht geklappt.')))} />}
        {'share' in navigator && <Zeile icon="teilen" text={online ? 'Über eine andere App teilen' : 'Videodatei über eine andere App teilen'} onClick={system} />}
      </>}
      {!oeffentlich && <p className="mb-2 text-leise">Dieses Video siehst nur du. Stell es auf öffentlich, um es zu verschicken.</p>}
      {(video.user_id === me.id || !online) && <Zeile icon="laden" text="Video auf dem Gerät speichern" onClick={speichern} />}
    </Blatt>
  )
}

export function MehrBlatt({ video, zu, geaendert, weg, blockiert }: { video: Video; zu: () => void; geaendert: (p: Partial<Video>) => void; weg: () => void; blockiert: () => void }) {
  const { me, melden, fehler } = useApp()
  const [seite, setSeite] = useState<'' | 'melden' | 'bearbeiten' | 'loeschen' | 'blockieren'>('')
  const eigen = video.user_id === me.id
  const name = video.author.display_name
  if (seite === 'melden') return <MeldenBlatt art="video" id={video.id} zu={zu} />
  if (seite === 'bearbeiten') return <BearbeitenBlatt video={video} zu={zu} geaendert={geaendert} />
  if (seite === 'loeschen') return <Frage titel="Video löschen?" text="Das Video, alle Likes und alle Kommentare verschwinden für immer." ja="Endgültig löschen" zu={zu}
    onJa={async () => { try { await loescheVideo(video); melden('Video gelöscht'); weg() } catch (e) { fehler(e) } }} />
  if (seite === 'blockieren') return <Frage titel={`${name} blockieren?`} text="Ihr seht einander nicht mehr und könnt euch nicht schreiben. In den Einstellungen kannst du das rückgängig machen." ja="Blockieren" zu={zu}
    onJa={async () => { try { await blockiere(me.id, video.user_id); melden(`${name} ist blockiert`); blockiert() } catch (e) { fehler(e) } }} />
  return (
    <Blatt titel="Mehr" zu={zu}>
      {eigen && <Zeile icon="stift" text="Beschreibung und Sichtbarkeit ändern" onClick={() => setSeite('bearbeiten')} />}
      {!eigen && <Zeile icon="flagge" text="Video melden" onClick={() => setSeite('melden')} />}
      {!eigen && <Zeile icon="sperren" text={`${name} blockieren`} onClick={() => setSeite('blockieren')} />}
      {(eigen || me.is_admin) && <Zeile rot icon="muell" text={eigen ? 'Video löschen' : 'Als Admin löschen'} onClick={() => setSeite('loeschen')} />}
    </Blatt>
  )
}

function BearbeitenBlatt({ video, zu, geaendert }: { video: Video; zu: () => void; geaendert: (p: Partial<Video>) => void }) {
  const { melden, fehler } = useApp()
  const [text, setText] = useState(video.description)
  const [tags, setTags] = useState(video.hashtags)
  const [sicht, setSicht] = useState<Visibility>(video.visibility)
  const [laeuft, setLaeuft] = useState(false)
  return (
    <Blatt titel="Video ändern" zu={zu} fuss={<button disabled={laeuft} className="knopf knopf-haupt w-full" onClick={async () => {
      setLaeuft(true)
      const p = { description: text.trim(), hashtags: [...new Set([...findeHashtags(text), ...tags])].slice(0, 10), visibility: sicht }
      try { await aendereVideo(video.id, p); geaendert(p); melden('Gespeichert'); zu() } catch (e) { fehler(e); setLaeuft(false) }
    }}>Speichern</button>}>
      <div className="grid gap-4"><label className="font-semibold">Beschreibung<textarea className="feld mt-1 font-normal" rows={3} maxLength={300} value={text} onChange={(e) => setText(e.target.value)} /></label>
        <HashtagFeld tags={tags} setze={setTags} />
        <Wahl name="Wer darf das sehen?" wahl={sicht} setze={setSicht} liste={[['public', 'Öffentlich'], ['private', 'Nur ich']]} /></div>
    </Blatt>
  )
}
