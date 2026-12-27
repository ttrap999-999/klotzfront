'use client'
import { Meldung } from '@/lib/meldung'
import { useRouter } from 'next/navigation'
import { useEffect, useRef, useState } from 'react'
import { useApp } from '@/components/app'
import { Icon } from '@/components/icons'
import { Avatar, Kopf } from '@/components/ui'
import { speichereProfil } from '@/lib/api'
import { quadrat } from '@/lib/media'

export default function Bearbeiten() {
  const { me, neuLaden, melden, fehler } = useApp()
  const router = useRouter()
  const [name, setName] = useState(me.display_name)
  const [user, setUser] = useState(me.username)
  const [bio, setBio] = useState(me.bio)
  const [bild, setBild] = useState<Blob | null | undefined>(undefined)
  const [vorschau, setVorschau] = useState('')
  const [laeuft, setLaeuft] = useState(false)
  const datei = useRef<HTMLInputElement>(null)
  useEffect(() => { if (!bild) return setVorschau(''); const u = URL.createObjectURL(bild); setVorschau(u); return () => URL.revokeObjectURL(u) }, [bild])
  async function speichern(e: React.FormEvent) {
    e.preventDefault()
    if (!name.trim()) return fehler(new Meldung('Der Anzeigename darf nicht leer sein.'))
    setLaeuft(true)
    try {
      const patch = { display_name: name.trim(), bio: bio.trim(), ...(user !== me.username && { username: user.trim().toLowerCase() }) }
      await speichereProfil(me, patch, bild)
      await neuLaden()
      melden('Profil gespeichert')
      router.push('/profil')
    } catch (x) { fehler(x); setLaeuft(false) }
  }
  return (
    <>
      <Kopf titel="Profil bearbeiten" zurueck />
      <form onSubmit={speichern} className="rollen flex flex-1 flex-col gap-5 p-4">
        <div className="flex items-center gap-4">
          {vorschau ? <img src={vorschau} alt="Neues Profilbild" className="h-24 w-24 object-cover" style={{ borderRadius: '38% 42% 40% 44%' }} /> : <Avatar p={bild === null ? { ...me, avatar_path: null } : me} px={96} />}
          <div className="grid gap-2"><button type="button" className="knopf knopf-neben" onClick={() => datei.current!.click()}><Icon name="bild" />Bild wählen</button>
            {(vorschau || (me.avatar_path && bild !== null)) && <button type="button" className="min-h-11 font-semibold text-gefahr" onClick={() => setBild(me.avatar_path ? null : undefined)}>Bild entfernen</button>}</div>
          <input ref={datei} type="file" accept="image/*" className="hidden" aria-label="Profilbild" onChange={async (e) => { const f = e.target.files?.[0]; e.target.value = ''; if (f) try { setBild(await quadrat(f)) } catch (x) { fehler(x) } }} />
        </div>
        <label className="font-semibold">Anzeigename<input className="feld mt-1 font-normal" maxLength={40} value={name} onChange={(e) => setName(e.target.value)} /></label>
        <label className="font-semibold">Nutzername<input className="feld mt-1 font-normal" maxLength={24} autoCapitalize="none" autoCorrect="off" spellCheck={false} value={user} onChange={(e) => setUser(e.target.value)} /></label>
        <label className="font-semibold">Über dich<textarea className="feld mt-1 font-normal" rows={4} maxLength={200} value={bio} onChange={(e) => setBio(e.target.value)} /><span className="block text-right text-sm font-normal text-leise">{bio.length} von 200</span></label>
        <button disabled={laeuft} className="knopf knopf-haupt">Speichern</button>
      </form>
    </>
  )
}
