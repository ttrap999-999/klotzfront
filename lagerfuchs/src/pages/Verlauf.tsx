import { useLiveQuery } from 'dexie-react-hooks';
import { Download } from 'lucide-react';
import { useState } from 'react';
import { BuchungZeile } from '../components/Buchungen';
import { Knopf, Kopf, Leer, useAblauf } from '../components/ui';
import { verlaufCsv } from '../lib/csv';
import { gibAus } from '../lib/dateien';
import { type Buchung, db } from '../lib/db';
import { ART, heute, tagName } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { holeAeltere, useSyncStatus } from '../lib/sync';

export function Verlauf() {
  const { lager, artikelVon, ortVon } = useLager();
  const { verbunden } = useSyncStatus();
  const alle = useLiveQuery(() => db().buchungen.where('[lager_id+zeitpunkt]').between([lager.id, ''], [lager.id, '\uffff']).reverse().toArray(), [lager.id]);
  const [f, setF] = useState({ q: '', art: '', wer: '', von: '', bis: '' });
  const [max, setMax] = useState(100);
  const [aeltere, setAeltere] = useState(true);
  const { los, laeuft } = useAblauf();
  if (!alle) return null;
  const s = (k: keyof typeof f) => (e: { target: { value: string } }) => { setF({ ...f, [k]: e.target.value }); setMax(100); };
  const tag = (b: Buchung) => new Date(b.zeitpunkt).toLocaleDateString('sv-SE');
  const q = f.q.trim().toLowerCase();
  const liste = alle.filter((b) => (!f.art || b.art === f.art) && (!f.wer || b.user_name === f.wer) && (!f.von || tag(b) >= f.von) && (!f.bis || tag(b) <= f.bis) && (!q || `${artikelVon.get(b.artikel_id)?.name} ${b.notiz}`.toLowerCase().includes(q)));
  const tage: [string, Buchung[]][] = [];
  for (const b of liste.slice(0, max)) { const t = tagName(b.zeitpunkt); if (tage[tage.length - 1]?.[0] === t) tage[tage.length - 1][1].push(b); else tage.push([t, [b]]); }
  return (
    <div className="mx-auto max-w-4xl">
      <Kopf titel="Verlauf"><Knopf art="neben" disabled={!liste.length} onClick={() => void los(() => gibAus(`verlauf-${heute()}.csv`, verlaufCsv(liste, artikelVon, ortVon)))}><Download size={20} /> CSV</Knopf></Kopf>
      <div className="mb-4 grid grid-cols-2 gap-2 lg:grid-cols-[2fr_1fr_1fr_1fr_1fr]">
        <input type="search" aria-label="Artikel oder Notiz suchen" placeholder="Artikel oder Notiz" className="feld col-span-2 lg:col-span-1" value={f.q} onChange={s('q')} />
        <select aria-label="Art" className="feld" value={f.art} onChange={s('art')}><option value="">Alle Arten</option>{Object.entries(ART).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select>
        <select aria-label="Person" className="feld" value={f.wer} onChange={s('wer')}><option value="">Alle Personen</option>{[...new Set(alle.map((b) => b.user_name))].filter(Boolean).sort().map((n) => <option key={n}>{n}</option>)}</select>
        <input type="date" aria-label="Von" title="Von" className="feld" value={f.von} onChange={s('von')} />
        <input type="date" aria-label="Bis" title="Bis" className="feld" value={f.bis} onChange={s('bis')} />
      </div>
      {!liste.length && <Leer titel="Keine Buchungen gefunden" />}
      {tage.map(([t, b]) => <section key={t} className="mb-5"><h2 className="mb-2 text-xl">{t}</h2><ul className="space-y-2">{b.map((x) => <BuchungZeile key={x.id} b={x} />)}</ul></section>)}
      {liste.length > max ? <Knopf art="neben" className="w-full" onClick={() => setMax(max + 200)}>Mehr anzeigen</Knopf>
        : verbunden && aeltere && <Knopf art="leise" className="w-full" disabled={laeuft} onClick={() => void los(async () => { if (!(await holeAeltere(lager.id))) { setAeltere(false); melde('Es gibt keine älteren Buchungen.'); } else setMax(max + 500); })}>Ältere Buchungen laden</Knopf>}
    </div>
  );
}
