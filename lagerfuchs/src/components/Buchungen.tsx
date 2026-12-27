import { useLiveQuery } from 'dexie-react-hooks';
import { Undo2 } from 'lucide-react';
import { Link } from 'react-router-dom';
import { storniere } from '../lib/aktionen';
import { type Buchung, db } from '../lib/db';
import { ART, mitVorzeichen, zahl, zeit } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { Symbol, useAblauf } from './ui';

export function BuchungZeile({ b, ohneArtikel }: { b: Buchung; ohneArtikel?: boolean }) {
  const { artikelVon, darf } = useLager();
  const { los, laeuft } = useAblauf();
  const storniert = useLiveQuery(() => db().buchungen.where('storno_von').equals(b.id).count(), [b.id]);
  const a = artikelVon.get(b.artikel_id);
  const fehlte = b.menge !== b.angefragt;
  return (
    <li className="flex items-center gap-3 rounded-xl bg-flaeche py-2 pr-1 pl-4">
      <span className={`zahl w-20 shrink-0 text-2xl ${storniert ? 'line-through' : ''}`}>{mitVorzeichen(b.menge)}</span>
      <span className="min-w-0 flex-1">
        {!ohneArtikel && (a && !a.geloescht_am ? <Link to={`/artikel/${a.id}`} className="block truncate font-semibold hover:underline">{a.name}</Link> : <strong className="block truncate">{a ? `${a.name} (gelöscht)` : 'Unbekannter Artikel'}</strong>)}
        <span className="block text-sm">{ART[b.art]} · danach {zahl(b.bestand_danach)} {a?.einheit}{b.notiz && ` · ${b.notiz}`}</span>
        <span className="block text-sm text-leise">{zeit(b.zeitpunkt)} · {b.user_name || 'Unbekannt'}{!b.rev && ' · wartet auf Übertragung'}{storniert ? ' · rückgängig gemacht' : ''}</span>
        {fehlte && <span className="block text-sm font-bold text-rot">Gewünscht waren {mitVorzeichen(b.angefragt)}, es war aber nicht genug da.</span>}
      </span>
      {darf && b.art !== 'storno' && !storniert && b.menge !== 0 && a && (
        <Symbol name="Rückgängig machen" disabled={laeuft} onClick={() => void los(async () => { await storniere(b); melde('Buchung rückgängig gemacht.'); })}><Undo2 /></Symbol>
      )}
    </li>
  );
}
