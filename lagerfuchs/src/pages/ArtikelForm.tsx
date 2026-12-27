import { ArrowLeft, ScanLine } from 'lucide-react';
import { useEffect, useState } from 'react';
import { useNavigate, useParams, useSearchParams } from 'react-router-dom';
import { FotoWahl } from '../components/Foto';
import { EinzelScan } from '../components/Kamera';
import { Dialog, Feld, Knopf, Kopf, Leer, Symbol, useAblauf } from '../components/ui';
import { artikelMitCode, buche, setzeFoto, speichere } from '../lib/aktionen';
import { EINHEITEN, leseZahl, ortName } from '../lib/format';
import { type LagerDaten, useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { empfange, leseCode } from '../lib/scan';
import { suche } from './ArtikelListe';

const gleich = (a: string, b: string) => a.trim().toLowerCase() === b.trim().toLowerCase();
export async function findeOderErstelleKategorie(l: LagerDaten, name: string): Promise<string | null> {
  if (!name.trim()) return null;
  return l.kategorien.find((k) => gleich(k.name, name))?.id ?? speichere(l.lager.id, 'kategorien', { name: name.trim() });
}
export async function findeOderErstelleOrt(l: LagerDaten, o: { raum: string; regal: string; fach: string }): Promise<string | null> {
  if (!o.raum.trim()) { if (o.regal.trim() || o.fach.trim()) throw new Error('Bitte beim Lagerplatz auch den Raum angeben.'); return null; }
  return l.orte.find((x) => gleich(x.raum, o.raum) && gleich(x.regal, o.regal) && gleich(x.fach, o.fach))?.id
    ?? speichere(l.lager.id, 'orte', { raum: o.raum.trim(), regal: o.regal.trim(), fach: o.fach.trim() });
}

export function ArtikelForm() {
  const { id } = useParams();
  const l = useLager();
  const a = id ? l.artikelVon.get(id) : undefined;
  if (!l.darf) return <Leer titel="Du darfst dieses Lager nur ansehen" />;
  if (id && (!a || a.geloescht_am)) return <Leer titel="Diesen Artikel gibt es nicht (mehr)" />;
  return <Formular key={id ?? 'neu'} />;
}

function Formular() {
  const { id } = useParams();
  const l = useLager();
  const nav = useNavigate();
  const [p] = useSearchParams();
  // Startwerte einmal übernehmen, damit Änderungen anderer Geräte nicht die Eingaben überschreiben
  const [a] = useState(() => (id ? l.artikelVon.get(id) : undefined));
  const start = leseCode(p.get('code') ?? '');
  const [w, setW] = useState({
    name: a?.name ?? '', barcode: a?.barcode ?? (start?.art === 'barcode' ? start.code : ''), menge: '1', einheit: a?.einheit ?? 'Stück', ort: a?.ort_id ?? '',
    raum: '', regal: '', fach: '', kategorie: l.kategorieVon.get(a?.kategorie_id ?? '')?.name ?? '', min: a?.mindestbestand ? String(a.mindestbestand).replace('.', ',') : '', ablauf: a?.ablauf ?? '', notiz: a?.notiz ?? '',
  });
  const [foto, setFoto] = useState<Blob | null>(null);
  const [scan, setScan] = useState(false);
  const [zuordnen, setZuordnen] = useState(false);
  const { laeuft, form } = useAblauf();
  const s = (k: keyof typeof w) => (e: { target: { value: string } }) => setW((x) => ({ ...x, [k]: e.target.value }));
  const nimmCode = (roh: string) => { const c = leseCode(roh); if (c?.art === 'barcode') setW((x) => ({ ...x, barcode: c.code })); else melde('Das ist ein Lagerfuchs-Etikett, kein Produkt-Barcode.', 'fehler'); };
  useEffect(() => empfange(nimmCode), []);
  const zurueck = () => (p.get('zurueck') === 'scan' ? nav('/scan', { replace: true }) : nav(-1));

  const sichern = form(async () => {
    const menge = w.menge.trim() ? leseZahl(w.menge) : 0;
    const min = w.min.trim() ? leseZahl(w.min) : 0;
    if (!w.name.trim()) throw new Error('Bitte einen Namen eingeben.');
    if (!(min >= 0)) throw new Error('Der Mindestbestand ist keine gültige Zahl.');
    if (!a && !(menge >= 0)) throw new Error('Die Menge ist keine gültige Zahl.');
    const code = leseCode(w.barcode);
    const barcode = code?.art === 'barcode' ? code.code : null;
    const doppelt = barcode && (await artikelMitCode(l.lager.id, barcode));
    if (doppelt && doppelt.id !== id) throw new Error(`Diesen Barcode hat schon „${doppelt.name}“.`);
    const ort_id = w.ort === '+' ? await findeOderErstelleOrt(l, w) : w.ort || null;
    const neu: Record<string, unknown> = {
      name: w.name.trim(), barcode, einheit: w.einheit.trim() || 'Stück', ort_id, kategorie_id: await findeOderErstelleKategorie(l, w.kategorie), mindestbestand: min, ablauf: w.ablauf || null, notiz: w.notiz.trim(),
    };
    // Nur Geändertes senden: zwei Leute können gleichzeitig verschiedene Felder ändern
    if (a) for (const k of Object.keys(neu)) if (neu[k] === a[k as keyof typeof a]) delete neu[k];
    const aid = a && !Object.keys(neu).length ? a.id : await speichere(l.lager.id, 'artikel', neu, a?.id);
    if (!a && menge > 0) await buche(aid, menge, { art: 'anfang' });
    if (foto) await setzeFoto({ id: aid, lager_id: l.lager.id, foto: a?.foto ?? null }, foto);
    melde(a ? 'Gespeichert.' : `${w.name.trim()} wurde angelegt.`);
    if (a || p.get('zurueck') === 'scan') zurueck(); else nav(`/artikel/${aid}`, { replace: true });
  });

  return (
    <form onSubmit={sichern} className="mx-auto max-w-2xl">
      <Kopf titel={a ? 'Artikel ändern' : 'Neuer Artikel'} zurueck={<Symbol name="Zurück" onClick={zurueck}><ArrowLeft /></Symbol>} />
      <div className="space-y-4">
        <div className="karte space-y-4">
          <Feld titel="Name">{(i) => <input id={i} required autoFocus={!a} maxLength={200} className="feld" value={w.name} onChange={s('name')} />}</Feld>
          <FotoWahl datei={foto} pfad={a?.foto ?? null} setze={setFoto} />
          <div className="grid grid-cols-2 gap-3">
            {!a && <Feld titel="Menge jetzt">{(i) => <input id={i} inputMode="decimal" className="feld" value={w.menge} onChange={s('menge')} onFocus={(e) => e.target.select()} />}</Feld>}
            <Feld titel="Einheit">{(i) => <><input id={i} list="einheiten" maxLength={30} className="feld" value={w.einheit} onChange={s('einheit')} /><datalist id="einheiten">{EINHEITEN.map((e) => <option key={e} value={e} />)}</datalist></>}</Feld>
          </div>
          <Feld titel="Lagerplatz">{(i) => (
            <select id={i} className="feld" value={w.ort} onChange={s('ort')}><option value="">Kein Lagerplatz</option><option value="+">+ Neuer Lagerplatz …</option>{l.orte.map((o) => <option key={o.id} value={o.id}>{ortName(o)}</option>)}</select>
          )}</Feld>
          {w.ort === '+' && (
            <div className="grid grid-cols-3 gap-2">
              {(['raum', 'regal', 'fach'] as const).map((k) => <Feld key={k} titel={k[0].toUpperCase() + k.slice(1)}>{(i) => <input id={i} maxLength={60} list={k === 'raum' ? 'raeume' : undefined} className="feld" value={w[k]} onChange={s(k)} />}</Feld>)}
              <datalist id="raeume">{[...new Set(l.orte.map((o) => o.raum))].map((r) => <option key={r} value={r} />)}</datalist>
            </div>
          )}
        </div>
        <div className="karte space-y-4">
          <Feld titel="Barcode" hinweis={!a && w.barcode && l.artikel.some((x) => !x.barcode) && <button type="button" className="min-h-11 text-base font-semibold text-tinte underline underline-offset-4" onClick={() => setZuordnen(true)}>Code gehört zu einem vorhandenen Artikel</button>}>
            {(i) => <span className="flex gap-2"><input id={i} maxLength={200} autoCapitalize="off" autoComplete="off" className="feld" value={w.barcode} onChange={s('barcode')} onKeyDown={(e) => { if (e.key === 'Enter') e.preventDefault(); }} /><Knopf art="neben" aria-label="Barcode mit Kamera scannen" onClick={() => setScan(true)}><ScanLine /></Knopf></span>}
          </Feld>
          <Feld titel="Kategorie" hinweis="Auswählen oder einfach eine neue eintippen.">{(i) => <><input id={i} list="kategorien" maxLength={60} className="feld" value={w.kategorie} onChange={s('kategorie')} /><datalist id="kategorien">{l.kategorien.map((k) => <option key={k.id} value={k.name} />)}</datalist></>}</Feld>
          <div className="grid gap-4 sm:grid-cols-2">
            <Feld titel="Mindestbestand" hinweis="Darunter kommt der Artikel auf die Einkaufsliste.">{(i) => <input id={i} inputMode="decimal" className="feld" value={w.min} onChange={s('min')} />}</Feld>
            <Feld titel="Ablaufdatum">{(i) => <input id={i} type="date" className="feld" value={w.ablauf} onChange={s('ablauf')} />}</Feld>
          </div>
          <Feld titel="Notiz">{(i) => <textarea id={i} rows={3} maxLength={2000} className="feld py-2" value={w.notiz} onChange={s('notiz')} />}</Feld>
        </div>
        <Knopf type="submit" disabled={laeuft} className="min-h-14 w-full text-lg">{a ? 'Speichern' : 'Artikel anlegen'}</Knopf>
      </div>
      {scan && <EinzelScan titel="Barcode scannen" zu={() => setScan(false)} onCode={nimmCode} />}
      {zuordnen && <Zuordnen code={w.barcode} zu={() => setZuordnen(false)} fertig={(aid) => nav(`/artikel/${aid}`, { replace: true })} />}
    </form>
  );
}

function Zuordnen({ code, zu, fertig }: { code: string; zu: () => void; fertig: (id: string) => void }) {
  const l = useLager();
  const [q, setQ] = useState('');
  const { los } = useAblauf();
  const liste = l.artikel.filter((a) => !a.barcode && (!q.trim() || suche(l, a, q.trim()))).slice(0, 30);
  return (
    <Dialog titel="Zu welchem Artikel gehört der Code?" zu={zu}>
      <input type="search" aria-label="Artikel suchen" placeholder="Suchen" className="feld mb-2" value={q} onChange={(e) => setQ(e.target.value)} />
      <ul className="divide-y divide-linie">{liste.map((a) => <li key={a.id}><button type="button" className="min-h-12 w-full py-2 text-left font-semibold hover:bg-tief" onClick={() => void los(async () => { const c = leseCode(code); await speichere(l.lager.id, 'artikel', { barcode: c?.art === 'barcode' ? c.code : code }, a.id); melde(`Barcode bei „${a.name}“ hinterlegt.`); fertig(a.id); })}>{a.name}</button></li>)}</ul>
    </Dialog>
  );
}
