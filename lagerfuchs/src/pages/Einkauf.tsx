import { Download, PackagePlus, Plus, Share2, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Bestand } from '../components/Buchen';
import { Dialog, Feld, Knopf, Kopf, Symbol, useAblauf } from '../components/ui';
import { bucheMitMeldung, loesche, speichere } from '../lib/aktionen';
import { einkaufCsv } from '../lib/csv';
import { gibAus, teileText } from '../lib/dateien';
import { type Artikel, runde } from '../lib/db';
import { EINHEITEN, heute, leseZahl, zahl, zustand } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';

export function EinkaufSeite() {
  const { lager, artikel, einkauf, darf } = useLager();
  const { los, laeuft, form } = useAblauf();
  const [name, setName] = useState('');
  const [menge, setMenge] = useState('1');
  const [einheit, setEinheit] = useState('Stück');
  const [rein, setRein] = useState<Artikel | null>(null);
  const fehlt = (a: Artikel) => runde(a.mindestbestand - a.bestand);
  const knapp = artikel.filter((a) => zustand(a) !== 'ok');
  const hand = [...einkauf].sort((a, b) => Number(a.erledigt) - Number(b.erledigt) || a.name.localeCompare(b.name, 'de'));
  const offen = hand.filter((e) => !e.erledigt);
  const liste = [...knapp.map((a) => ({ name: a.name, menge: fehlt(a), einheit: a.einheit, bestand: String(a.bestand).replace('.', ',') })), ...offen.map((e) => ({ ...e, bestand: '' }))];
  return (
    <>
      <Kopf titel="Einkaufsliste">
        {!!liste.length && <>
          <Knopf art="neben" onClick={() => void los(async () => { if ((await teileText('Einkaufsliste', liste.map((x) => `☐ ${zahl(x.menge)} ${x.einheit} ${x.name}`).join('\n'))) === 'kopiert') melde('Liste kopiert – jetzt z. B. in WhatsApp einfügen.'); })}><Share2 size={20} /> Teilen</Knopf>
          <Knopf art="neben" onClick={() => void los(() => gibAus(`einkaufsliste-${heute()}.csv`, einkaufCsv(liste)))}><Download size={20} /> CSV</Knopf>
        </>}
      </Kopf>
      <div className="grid items-start gap-6 lg:grid-cols-2">
        <section>
          <h2 className="mb-2 text-2xl">Unter Mindestbestand</h2>
          {!knapp.length && <p className="karte">Alles ausreichend da. Artikel erscheinen hier von selbst, sobald ihr Mindestbestand unterschritten ist.</p>}
          <ul className="space-y-2">{knapp.map((a) => (
            <li key={a.id} className="karte flex items-center gap-3 !py-2">
              <span className="min-w-0 flex-1"><Link to={`/artikel/${a.id}`} className="font-semibold hover:underline">{a.name}</Link><span className="block text-sm">Fehlt: <strong>{zahl(fehlt(a))} {a.einheit}</strong></span></span>
              <Bestand a={a} />
              {darf && <Symbol name={`${a.name} einlagern`} onClick={() => setRein(a)}><PackagePlus /></Symbol>}
            </li>
          ))}</ul>
        </section>
        <section>
          <h2 className="mb-2 text-2xl">Selbst eingetragen</h2>
          {darf && (
            <form className="karte mb-2 grid grid-cols-[5rem_1fr_auto] gap-2" onSubmit={form(async () => {
              const m = leseZahl(menge);
              if (!name.trim()) throw new Error('Bitte einen Namen eingeben.');
              if (!(m > 0)) throw new Error('Bitte eine gültige Menge eingeben.');
              await speichere(lager.id, 'einkauf', { name: name.trim(), menge: m, einheit: einheit.trim() || 'Stück' });
              setName(''); setMenge('1');
            })}>
              <input aria-label="Was wird gebraucht?" placeholder="Was wird gebraucht?" maxLength={200} className="feld col-span-3" value={name} onChange={(e) => setName(e.target.value)} />
              <input aria-label="Menge" inputMode="decimal" className="feld" value={menge} onChange={(e) => setMenge(e.target.value)} />
              <input aria-label="Einheit" list="einheiten-ek" maxLength={30} className="feld" value={einheit} onChange={(e) => setEinheit(e.target.value)} /><datalist id="einheiten-ek">{EINHEITEN.map((e) => <option key={e} value={e} />)}</datalist>
              <Knopf type="submit" disabled={laeuft}><Plus size={20} /> Dazu</Knopf>
            </form>
          )}
          <ul className="space-y-2">{hand.map((e) => (
            <li key={e.id} className="flex items-center rounded-xl bg-flaeche pl-4">
              <label className="flex min-h-14 flex-1 items-center gap-3">
                <input type="checkbox" className="size-6 accent-fuchs" disabled={!darf} checked={e.erledigt} onChange={(x) => void los(() => speichere(lager.id, 'einkauf', { erledigt: x.target.checked }, e.id))} />
                <span className={e.erledigt ? 'text-leise line-through' : 'font-semibold'}>{zahl(e.menge)} {e.einheit} {e.name}</span>
              </label>
              {darf && <Symbol name={`${e.name} von der Liste nehmen`} onClick={() => void los(() => loesche(lager.id, 'einkauf', e.id))}><Trash2 size={20} /></Symbol>}
            </li>
          ))}</ul>
          {!hand.length && !darf && <p className="karte">Nichts eingetragen.</p>}
        </section>
      </div>
      {rein && <Einlagern a={rein} start={fehlt(rein)} zu={() => setRein(null)} />}
    </>
  );
}
function Einlagern({ a, start, zu }: { a: Artikel; start: number; zu: () => void }) {
  const [m, setM] = useState(String(start).replace('.', ','));
  const { form, laeuft } = useAblauf();
  return (
    <Dialog titel={`${a.name} einlagern`} zu={zu}>
      <form className="space-y-4" onSubmit={form(async () => { const n = leseZahl(m); if (!(n > 0)) throw new Error('Bitte eine gültige Menge eingeben.'); if (await bucheMitMeldung(a, n, { notiz: 'Einkauf' })) zu(); })}>
        <Feld titel={`Gekaufte Menge (${a.einheit})`}>{(i) => <input id={i} autoFocus inputMode="decimal" className="feld" value={m} onChange={(e) => setM(e.target.value)} onFocus={(e) => e.target.select()} />}</Feld>
        <Knopf type="submit" disabled={laeuft} className="w-full">Einlagern</Knopf>
      </form>
    </Dialog>
  );
}
