import { RechtSeite, TITEL } from '@/components/recht'
import { Kopf } from '@/components/ui'

export const metadata = { title: `${TITEL['regeln']} · Wuselo` }
export default function Seite() { return <><Kopf titel={TITEL['regeln']} zurueck /><RechtSeite art="regeln" /></> }
