import { RechtSeite, TITEL } from '@/components/recht'
import { Kopf } from '@/components/ui'

export const metadata = { title: `${TITEL['impressum']} · Wuselo` }
export default function Seite() { return <><Kopf titel={TITEL['impressum']} zurueck /><RechtSeite art="impressum" /></> }
