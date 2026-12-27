import Link from 'next/link'
import { Leer } from '@/components/ui'
export default function Fehlt() { return <main className="grid flex-1 place-items-center"><Leer titel="Hier wuselt nichts" text="Diese Seite gibt es nicht."><Link href="/" className="knopf knopf-haupt">Zu den Videos</Link></Leer></main> }
