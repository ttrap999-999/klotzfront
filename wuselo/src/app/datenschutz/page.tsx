import { RechtSeite, TITEL } from '@/components/recht'
import { Kopf } from '@/components/ui'

export const metadata = { title: `${TITEL['datenschutz']} · Wuselo` }
export default function Seite() { return <><Kopf titel={TITEL['datenschutz']} zurueck /><RechtSeite art="datenschutz" /></> }
