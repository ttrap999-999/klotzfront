import type { ReactNode } from 'react'

export const BETREIBER = {
  name: process.env.NEXT_PUBLIC_BETREIBER_NAME ?? '', strasse: process.env.NEXT_PUBLIC_BETREIBER_STRASSE ?? '', ort: process.env.NEXT_PUBLIC_BETREIBER_ORT ?? '',
  email: process.env.NEXT_PUBLIC_BETREIBER_EMAIL ?? '', telefon: process.env.NEXT_PUBLIC_BETREIBER_TELEFON ?? '',
}
const online = !!process.env.NEXT_PUBLIC_SUPABASE_URL
export type Recht = 'impressum' | 'datenschutz' | 'regeln'
export const TITEL: Record<Recht, string> = { impressum: 'Impressum', datenschutz: 'Datenschutz', regeln: 'Unsere Regeln' }

const Anschrift = () => {
  const b = BETREIBER
  if (!b.name || !b.strasse || !b.ort || !b.email) return <p className="rounded-2xl bg-flaeche2 p-4 font-semibold">Die Angaben des Betreibers fehlen noch. Sie müssen vor der Veröffentlichung in den Einstellungen des Hosters eingetragen werden (siehe README).</p>
  return <address className="not-italic">{b.name}<br />{b.strasse}<br />{b.ort}<br />E-Mail: <a className="text-link underline" href={`mailto:${b.email}`}>{b.email}</a>{b.telefon && <><br />Telefon: {b.telefon}</>}</address>
}
const Teil = ({ titel, children }: { titel: string; children: ReactNode }) => <section className="grid gap-2"><h2 className="text-xl">{titel}</h2>{children}</section>

export function RechtText({ art }: { art: Recht }) {
  if (art === 'impressum') return <div className="grid gap-6">
    <Teil titel="Anbieter nach § 5 DDG"><Anschrift /></Teil>
    <Teil titel="Verantwortlich für eigene Inhalte"><p>Verantwortlich nach § 18 Abs. 2 MStV ist die oben genannte Person.</p></Teil>
    <Teil titel="Inhalte melden"><p>Rechtswidrige Inhalte kannst du direkt in der App melden: am Video unter „Mehr“, am Kommentar oder im Profil. Du erreichst uns dafür auch per E-Mail. Das ist zugleich die Kontaktstelle nach Art. 11 und 12 des Digital Services Act. Sprachen: Deutsch.</p></Teil>
    <Teil titel="Streitbeilegung"><p>Wir nehmen nicht an Streitbeilegungsverfahren vor einer Verbraucherschlichtungsstelle teil.</p></Teil></div>
  if (art === 'regeln') return <div className="grid gap-6">
    <p>Wuselo soll Spaß machen, und zwar allen. Darum gilt:</p>
    <Teil titel="Sei freundlich"><p>Kein Mobbing, keine Beleidigungen, keine Drohungen, kein Hass gegen Menschen oder Gruppen.</p></Teil>
    <Teil titel="Schütze dich und andere"><p>Zeig keine Adressen, Telefonnummern oder Schulen. Filme niemanden, der das nicht möchte. Inhalte, die Kinder oder Jugendliche gefährden, löschen wir sofort und melden sie den Behörden.</p></Teil>
    <Teil titel="Das ist verboten"><ul className="list-disc pl-5"><li>Nacktheit und sexuelle Inhalte</li><li>Gewalt, gefährliche Mutproben und Selbstverletzung</li><li>Drogen, Waffen und verbotene Symbole</li><li>Betrug, Spam und Kettenbriefe</li><li>Falsche Identitäten</li></ul></Teil>
    <Teil titel="Nur eigene oder lizenzfreie Musik"><p>Lade nur Videos und Musik hoch, die du selbst gemacht hast oder die lizenzfrei sind. Die Musik in Wuselo ist für die App komponiert und frei nutzbar.</p></Teil>
    <Teil titel="Alter"><p>Wuselo ist ab 13. Unter 16 brauchst du die Erlaubnis deiner Eltern. Unter 18 startet dein Konto privat.</p></Teil>
    <Teil titel="Was bei Verstößen passiert"><p>Wir prüfen jede Meldung. Wir können Inhalte löschen und Profile sperren und nennen dir den Grund. Bist du nicht einverstanden, schreib an die Adresse im Impressum. Dann schauen wir noch einmal hin.</p></Teil></div>
  return <div className="grid gap-6">
    <Teil titel="Wer ist verantwortlich?"><Anschrift /></Teil>
    {!online && <Teil titel="Gerätemodus"><p>Diese Version speichert alles nur in deinem Browser. Profile, Videos und Nachrichten verlassen dein Gerät nicht. Beim Aufruf der Seite verarbeitet der Hoster technisch nötige Daten wie deine IP-Adresse.</p></Teil>}
    {online && <>
      <Teil titel="Welche Daten wir verarbeiten"><ul className="list-disc pl-5"><li>Profil: Nutzername, Anzeigename, Bild, Bio, Geburtsdatum und gegebenenfalls die Bestätigung deiner Eltern. Das Geburtsdatum sieht niemand außer dir.</li><li>Inhalte: Videos, Titelbilder, Kommentare und Nachrichten. Nachrichten sind nicht Ende-zu-Ende-verschlüsselt.</li><li>Nutzung: Likes, gemerkte Videos, wem du folgst, und wie lange du Videos ansiehst</li><li>Sicherheit: Meldungen, Blockierungen und Sperren</li><li>Technik: IP-Adresse und Zugriffszeit beim Hoster</li></ul></Teil>
      <Teil titel="Wofür und auf welcher Grundlage"><p>Wir brauchen die Daten, um Wuselo bereitzustellen (Art. 6 Abs. 1 lit. b DSGVO), um Missbrauch zu verhindern und Jugendliche zu schützen (Art. 6 Abs. 1 lit. f und c DSGVO). Bei Jugendlichen unter 16 holen wir die Zustimmung der Eltern ein (Art. 8 DSGVO).</p></Teil>
      <Teil titel="So entstehen Empfehlungen"><p>„Für dich“ sortiert nach deinen Likes, deiner Wiedergabezeit, passenden Hashtags, Personen, denen du folgst, allgemeiner Beliebtheit und Aktualität. Die Berechnung läuft auf deinem Gerät. „Folge ich“ zeigt Videos ohne Empfehlung, die neuesten zuerst.</p></Teil>
      <Teil titel="Wer uns hilft"><p>Datenbank, Speicher und Echtzeit laufen bei Supabase, die Auslieferung der App bei unserem Webhoster. Mit beiden bestehen Verträge zur Auftragsverarbeitung. Werbung und Tracking gibt es nicht.</p></Teil></>}
    <Teil titel="Speicher in deinem Browser"><p>Wir speichern nur, was die App braucht: dein Profil, Farbschema, Ton, Bildschirmpause und die App-Dateien für den Offline-Start. Dafür ist keine Einwilligung nötig (§ 25 Abs. 2 TDDDG).</p></Teil>
    <Teil titel="Kamera und Mikrofon"><p>Wuselo benutzt beides nur, während du aufnimmst. Bearbeitet wird dein Video auf deinem Gerät.</p></Teil>
    <Teil titel="Wie lange wir speichern"><p>Bis du etwas löschst. Unter Einstellungen kannst du dein Profil mit allen Daten sofort selbst löschen.</p></Teil>
    <Teil titel="Deine Rechte"><p>Du hast das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung, Datenübertragung und Widerspruch. Schreib dafür an die Adresse oben. Du kannst dich auch bei einer Datenschutzbehörde beschweren.</p></Teil></div>
}
export function RechtSeite({ art }: { art: Recht }) {
  return <main className="rollen flex-1 p-5 pt-2 pb-10 leading-relaxed"><RechtText art={art} /></main>
}
