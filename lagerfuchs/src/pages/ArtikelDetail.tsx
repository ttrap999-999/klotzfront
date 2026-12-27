import { useLiveQuery } from 'dexie-react-hooks';
import { ArrowLeft, Pencil, QrCode, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { ArtikelTafel } from '../components/Buchen';
import { BuchungZeile } from '../components/Buchungen';
import { Knopf, Kopf, Leer, Nachfrage, Symbol, knopf, useAblauf } from '../components/ui';
import { loesche } from '../lib/aktionen';
import { db } from '../lib/db';
import { datum, zahl } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { holeAeltere, useSyncStatus } from '../lib/sync';

export function ArtikelDetail() {
  const { id = '' } = useParams();
  const { lager, artikelVon, kategorieVon, darf, admin } = useLager();
  const nav = useNavigate();
  const { verbunden } = useSyncStatus();
  const { los, laeuft } = useAblauf();
  const [weg, setWeg] = useState(false);
  const [alt, setAlt] = useState(true);
  const verlauf = useLiveQuery(() => db().buchungen.where('[artikel_id+zeitpunkt]').between([id, ''], [id, '\uffff']).reverse().toArray(), [id]);
  const a = artikelVon.get(id);
  if (!a || a.geloescht_am) return <Leer titel="Diesen Artikel gibt es nicht (mehr)"><Link to="/artikel" className={knopf()}>Alle Artikel</Link></Leer>;
  const zeilen = [['Kategorie', kategorieVon.get(a.kategorie_id ?? '')?.name], ['Barcode', a.barcode], ['Mindestbestand', a.mindestbestand ? `${zahl(a.mindestbestand)} ${a.einheit}` : null], ['Ablaufdatum', a.ablauf && datum(a.ablauf)], ['Notiz', a.notiz]].filter((z) => z[1]);
  return (
    <>
      <Kopf titel="Artikel" zurueck={<Symbol name="Zurück" onClick={() => (history.length > 1 ? nav(-1) : nav('/artikel'))}><ArrowLeft /></Symbol>}>
        <Link to={`/etiketten?artikel=${a.id}`} className={knopf('neben')}><QrCode size={20} /> <span className="max-sm:sr-only">Etikett</span></Link>
        {darf && <Link to={`/artikel/${a.id}/bearbeiten`} className={knopf('neben')}><Pencil size={20} /> Ändern</Link>}
      </Kopf>
      <div className="grid items-start gap-4 lg:grid-cols-2">
        <div className="space-y-4">
          <div className="karte"><ArtikelTafel a={a} /></div>
          {!!zeilen.length && <dl className="karte grid grid-cols-[auto_1fr] gap-x-6 gap-y-2">{zeilen.map(([k, v]) => <div key={k} className="contents"><dt className="font-semibold">{k}</dt><dd className="break-words whitespace-pre-wrap">{v}</dd></div>)}</dl>}
          {admin && <Knopf art="leise" className="text-rot" onClick={() => setWeg(true)}><Trash2 size={20} /> Artikel löschen</Knopf>}
        </div>
        <section>
          <h2 className="mb-2 text-2xl">Verlauf</h2>
          <ul className="space-y-2">{verlauf?.map((b) => <BuchungZeile key={b.id} b={b} ohneArtikel />)}</ul>
          {verlauf?.length === 0 && <p className="text-leise">Noch keine Buchungen.</p>}
          {verbunden && alt && <Knopf art="leise" className="mt-2 w-full" disabled={laeuft} onClick={() => void los(async () => { if (!(await holeAeltere(lager.id, a.id))) { setAlt(false); melde('Es gibt keine älteren Buchungen.'); } })}>Ältere Buchungen laden</Knopf>}
        </section>
      </div>
      {weg && (
        <Nachfrage titel={`„${a.name}“ löschen?`} knopf="Artikel löschen" zu={() => setWeg(false)} tun={async () => { await loesche(lager.id, 'artikel', a.id); melde(`${a.name} wurde gelöscht.`); nav('/artikel'); }}>
          <p>Der Artikel verschwindet aus allen Listen. {a.bestand > 0 && <strong>Es sind noch {zahl(a.bestand)} {a.einheit} auf Lager.</strong>}</p><p>Alte Buchungen bleiben im Verlauf sichtbar.</p>
        </Nachfrage>
      )}
    </>
  );
}
