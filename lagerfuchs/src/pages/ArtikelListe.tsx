import { ArrowDown, ArrowUp, Minus, Plus, Search } from 'lucide-react';
import { type ReactNode, useDeferredValue, useMemo, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { Bestand, Schild, Warnung } from '../components/Buchen';
import { Foto } from '../components/Foto';
import { Knopf, Kopf, Leer, Symbol, knopf, useBreit } from '../components/ui';
import { bucheMitMeldung } from '../lib/aktionen';
import type { Artikel } from '../lib/db';
import { useEinstellungen } from '../lib/einstellungen';
import { datum, ortName, tageBis, vergleiche, zahl, zustand } from '../lib/format';
import { type LagerDaten, useLager } from '../lib/kontext';
import { useSyncStatus } from '../lib/sync';

export const suche = (l: Pick<LagerDaten, 'ortVon' | 'kategorieVon'>, a: Artikel, q: string) => {
  const heu = [a.name, a.barcode, a.notiz, ortName(l.ortVon.get(a.ort_id ?? '')), l.kategorieVon.get(a.kategorie_id ?? '')?.name].join(' ').toLowerCase();
  return q.toLowerCase().split(/\s+/).every((w) => heu.includes(w));
};
type Spalte = 'name' | 'ort' | 'kategorie' | 'bestand' | 'ablauf';

export function ArtikelBrowser() {
  const l = useLager();
  const { bereit, verbunden } = useSyncStatus();
  const pc = useBreit();
  const { ablaufTage } = useEinstellungen();
  const [p, setP] = useSearchParams();
  const [q, setQ] = useState(p.get('q') ?? '');
  const spaet = useDeferredValue(q);
  const [sort, setSort] = useState<{ s: Spalte; auf: boolean }>({ s: 'name', auf: true });
  const [max, setMax] = useState(100);
  const setze = (k: string, w: string) => setP((alt) => { if (w) alt.set(k, w); else alt.delete(k); return alt; }, { replace: true });
  const kat = p.get('kategorie') ?? '';
  const ort = p.get('ort') ?? '';
  const nur = p.get('nur') ?? '';
  const raeume = [...new Set(l.orte.map((o) => o.raum))];

  const treffer = useMemo(() => {
    const e = l.artikel.filter((a) => {
      const o = l.ortVon.get(a.ort_id ?? '');
      if (kat && (kat === '-' ? a.kategorie_id : a.kategorie_id !== kat)) return false;
      if (ort && (ort === '-' ? a.ort_id : ort.startsWith('raum:') ? o?.raum !== ort.slice(5) : a.ort_id !== ort)) return false;
      if (nur === 'knapp' && zustand(a) === 'ok') return false;
      if (nur === 'leer' && a.bestand > 0) return false;
      if ((nur === 'ablauf' || nur === 'abgelaufen') && (!a.ablauf || a.bestand <= 0 || tageBis(a.ablauf) > (nur === 'ablauf' ? ablaufTage : -1))) return false;
      return !spaet.trim() || suche(l, a, spaet.trim());
    });
    const vz = sort.auf ? 1 : -1;
    const wert = (a: Artikel) => (sort.s === 'ort' ? ortName(l.ortVon.get(a.ort_id ?? '')) : sort.s === 'kategorie' ? (l.kategorieVon.get(a.kategorie_id ?? '')?.name ?? '') : sort.s === 'ablauf' ? (a.ablauf ?? '') : a.name);
    return e.sort((a, b) => {
      if (sort.s === 'bestand') return vz * (a.bestand - b.bestand);
      const [x, y] = [wert(a), wert(b)];
      return !x || !y ? (x ? -1 : y ? 1 : 0) : vz * vergleiche(x, y); // Leere immer ans Ende
    });
  }, [l, kat, ort, nur, spaet, sort, ablaufTage]);

  const kopf = (s: Spalte, t: string, rechts = false): ReactNode => (
    <th scope="col" aria-sort={sort.s === s ? (sort.auf ? 'ascending' : 'descending') : undefined} className={rechts ? 'text-right' : ''}>
      <button type="button" className="inline-flex min-h-11 items-center gap-1 px-3 font-semibold" onClick={() => setSort({ s, auf: sort.s === s ? !sort.auf : true })}>{t}{sort.s === s && (sort.auf ? <ArrowUp size={16} /> : <ArrowDown size={16} />)}</button>
    </th>
  );
  const gefiltert = !!(q || kat || ort || nur);

  if (!l.artikel.length && !bereit && verbunden) return <p role="status" className="py-12 text-center text-lg text-leise">Artikel werden geladen …</p>;
  if (!l.artikel.length)
    return (
      <Leer titel="Noch keine Artikel im Lager">
        <p className="max-w-md">{l.darf ? 'Scanne den ersten Barcode, lege einen Artikel von Hand an oder übernimm eine vorhandene Liste.' : 'Sobald jemand Artikel anlegt, siehst du sie hier.'}</p>
        {l.darf && <div className="flex flex-wrap justify-center gap-2"><Link to="/scan" className={knopf()}>Ersten Artikel scannen</Link><Link to="/artikel/neu" className={knopf('neben')}>Von Hand anlegen</Link><Link to="/daten" className={knopf('neben')}>CSV importieren</Link></div>}
      </Leer>
    );
  return (
    <section aria-label="Artikel">
      <div className="mb-3 grid grid-cols-2 gap-2 lg:grid-cols-[2fr_1fr_1fr_1fr]">
        <div className="relative col-span-2 lg:col-span-1">
          <Search className="absolute top-3.5 left-3 text-leise" size={20} aria-hidden />
          <input type="search" aria-label="Artikel suchen" placeholder="Name, Barcode, Platz, Notiz …" className="feld pl-10" value={q} onChange={(e) => { setQ(e.target.value); setMax(100); }} />
        </div>
        <select aria-label="Kategorie filtern" className="feld" value={kat} onChange={(e) => setze('kategorie', e.target.value)}>
          <option value="">Alle Kategorien</option>{l.kategorien.map((k) => <option key={k.id} value={k.id}>{k.name}</option>)}<option value="-">Ohne Kategorie</option>
        </select>
        <select aria-label="Lagerplatz filtern" className="feld" value={ort} onChange={(e) => setze('ort', e.target.value)}>
          <option value="">Alle Lagerplätze</option>
          {raeume.map((r) => <optgroup key={r} label={r}><option value={`raum:${r}`}>{r} (alles)</option>{l.orte.filter((o) => o.raum === r && (o.regal || o.fach)).map((o) => <option key={o.id} value={o.id}>{ortName(o)}</option>)}</optgroup>)}
          <option value="-">Ohne Lagerplatz</option>
        </select>
        <select aria-label="Zustand filtern" className="feld col-span-2 lg:col-span-1" value={nur} onChange={(e) => setze('nur', e.target.value)}>
          <option value="">Alle Bestände</option><option value="knapp">Unter Mindestbestand</option><option value="leer">Bestand 0</option><option value="ablauf">Läuft bald ab</option><option value="abgelaufen">Abgelaufen</option>
        </select>
      </div>
      <div className="mb-2 flex min-h-11 items-center gap-3">
        <p role="status" className="font-medium">{zahl(treffer.length)} {treffer.length === 1 ? 'Artikel' : 'Artikel'}</p>
        {gefiltert && <button type="button" className="min-h-11 font-semibold underline underline-offset-4" onClick={() => { setQ(''); setP({}, { replace: true }); }}>Filter zurücksetzen</button>}
      </div>

      {!treffer.length && <Leer titel="Nichts gefunden"><p>Ändere die Suche oder setze die Filter zurück.</p></Leer>}
      {!!treffer.length && (
        <>
          {!pc && <ul className="space-y-2">
            {treffer.slice(0, max).map((a) => (
              <li key={a.id}>
                <Link to={`/artikel/${a.id}`} className="karte flex items-center gap-3 !p-3">
                  <Foto pfad={a.foto} />
                  <span className="min-w-0 flex-1"><strong className="line-clamp-2 leading-snug">{a.name}</strong>{a.ort_id && <span className="mt-1 block"><Schild ort={l.ortVon.get(a.ort_id)} /></span>}<span className="flex flex-col"><Warnung a={a} /></span></span>
                  <span className="shrink-0 text-right"><Bestand a={a} /></span>
                </Link>
              </li>
            ))}
          </ul>}
          {pc && <div className="overflow-x-auto rounded-xl bg-flaeche">
            <table className="w-full text-left">
              <thead className="border-b-2 border-tinte"><tr><th className="w-16"><span className="sr-only">Foto</span></th>{kopf('name', 'Artikel')}{kopf('ort', 'Lagerplatz')}{kopf('kategorie', 'Kategorie')}{kopf('ablauf', 'Ablauf')}{kopf('bestand', 'Bestand', true)}{l.darf && <th className="w-28"><span className="sr-only">Buchen</span></th>}</tr></thead>
              <tbody className="divide-y divide-linie/50">
                {treffer.slice(0, max).map((a) => (
                  <tr key={a.id} className="hover:bg-tief/50">
                    <td className="p-2 pl-3"><Foto pfad={a.foto} className="size-11" /></td>
                    <td className="px-3 py-2"><Link to={`/artikel/${a.id}`} className="font-semibold underline-offset-4 hover:underline">{a.name}</Link><span className="flex flex-wrap gap-x-3"><Warnung a={a} /></span></td>
                    <td className="px-3">{a.ort_id && <Schild ort={l.ortVon.get(a.ort_id)} />}</td>
                    <td className="px-3">{l.kategorieVon.get(a.kategorie_id ?? '')?.name}</td>
                    <td className="px-3 tabular-nums">{a.ablauf && datum(a.ablauf)}</td>
                    <td className="px-3 text-right whitespace-nowrap"><Bestand a={a} /></td>
                    {l.darf && <td className="pr-2 whitespace-nowrap"><span className="flex"><Symbol name={`${a.name}: 1 entnehmen`} disabled={a.bestand < 1} onClick={() => void bucheMitMeldung(a, -1)}><Minus /></Symbol><Symbol name={`${a.name}: 1 einlagern`} onClick={() => void bucheMitMeldung(a, 1)}><Plus /></Symbol></span></td>}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>}
          {treffer.length > max && <Knopf art="neben" className="mt-3 w-full" onClick={() => setMax(max + 200)}>Mehr anzeigen ({zahl(treffer.length - max)} weitere)</Knopf>}
        </>
      )}
    </section>
  );
}

export function ArtikelSeite() {
  const { darf } = useLager();
  return <><Kopf titel="Artikel">{darf && <Link to="/artikel/neu" className={knopf()}><Plus size={20} /> Neu</Link>}</Kopf><ArtikelBrowser /></>;
}
