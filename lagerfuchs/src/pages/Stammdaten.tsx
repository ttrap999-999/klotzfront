import { ArrowRight, ChevronRight, Pencil, Plus, QrCode, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { MENUE } from '../components/Layout';
import { Dialog, Feld, Knopf, Kopf, Leer, Nachfrage, Symbol, knopf, useAblauf } from '../components/ui';
import { loesche, speichere } from '../lib/aktionen';
import type { Kategorie, Ort } from '../lib/db';
import { ortName, zahl } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';

export function Mehr() {
  return (
    <>
      <Kopf titel="Mehr" />
      <ul className="grid gap-2 sm:grid-cols-2">{[...MENUE, { zu: '/abgleich', name: 'Abgleich', icon: ArrowRight }].map((m) => (
        <li key={m.zu}><Link to={m.zu} className="karte flex min-h-16 items-center gap-4 text-lg font-semibold !py-2"><m.icon aria-hidden /> <span className="mr-auto">{m.name}</span><ChevronRight aria-hidden /></Link></li>
      ))}</ul>
    </>
  );
}

const TEILE = ['raum', 'regal', 'fach'] as const;
const TITEL = { raum: 'Raum', regal: 'Regal', fach: 'Fach' };
export function Orte() {
  const { lager, orte, artikel, darf, admin } = useLager();
  const [bearbeite, setBearbeite] = useState<Partial<Ort> | null>(null);
  const [viele, setViele] = useState(false);
  const [weg, setWeg] = useState<Ort | null>(null);
  const anzahl = (o: Ort) => artikel.filter((a) => a.ort_id === o.id).length;
  return (
    <>
      <Kopf titel="Lagerplätze">{darf && <><Knopf art="neben" onClick={() => setViele(true)}>Mehrere anlegen</Knopf><Knopf onClick={() => setBearbeite({})}><Plus size={20} /> Neu</Knopf></>}</Kopf>
      {!orte.length && <Leer titel="Noch keine Lagerplätze"><p className="max-w-md">Ein Lagerplatz besteht aus Raum, Regal und Fach. Regal und Fach kannst du weglassen, z. B. nur „Keller“.</p></Leer>}
      <div className="space-y-6">{[...new Set(orte.map((o) => o.raum))].map((raum) => (
        <section key={raum}>
          <div className="mb-2 flex items-center gap-2"><h2 className="mr-auto text-2xl">{raum}</h2><Link className={knopf('leise')} to={`/etiketten?raum=${encodeURIComponent(raum)}`}><QrCode size={20} /> Etiketten</Link></div>
          <ul className="grid gap-2 sm:grid-cols-2 xl:grid-cols-3">{orte.filter((o) => o.raum === raum).map((o) => (
            <li key={o.id} className="flex items-center rounded-xl bg-flaeche pl-4">
              <Link to={`/artikel?ort=${o.id}`} className="flex min-h-14 min-w-0 flex-1 flex-wrap items-center gap-x-3 py-2"><span className="schild">{[o.regal, o.fach].filter(Boolean).join(' › ') || o.raum}</span><span className="text-sm">{zahl(anzahl(o))} Artikel</span></Link>
              {darf && <Symbol name={`${ortName(o)} ändern`} onClick={() => setBearbeite(o)}><Pencil size={20} /></Symbol>}
              {admin && <Symbol name={`${ortName(o)} löschen`} onClick={() => setWeg(o)}><Trash2 size={20} /></Symbol>}
            </li>
          ))}</ul>
        </section>
      ))}</div>
      {bearbeite && <OrtDialog o={bearbeite} zu={() => setBearbeite(null)} />}
      {viele && <VieleOrte zu={() => setViele(false)} />}
      {weg && <Nachfrage titel={`„${ortName(weg)}“ löschen?`} knopf="Lagerplatz löschen" zu={() => setWeg(null)} tun={() => loesche(lager.id, 'orte', weg.id)}><p>{anzahl(weg) ? `${anzahl(weg)} Artikel haben danach keinen Lagerplatz mehr. Ihr Bestand bleibt erhalten.` : 'Hier liegen keine Artikel.'}</p></Nachfrage>}
    </>
  );
}
function OrtDialog({ o, zu }: { o: Partial<Ort>; zu: () => void }) {
  const { lager, orte } = useLager();
  const [w, setW] = useState({ raum: o.raum ?? '', regal: o.regal ?? '', fach: o.fach ?? '' });
  const { form, laeuft } = useAblauf();
  return (
    <Dialog titel={o.id ? 'Lagerplatz ändern' : 'Neuer Lagerplatz'} zu={zu}>
      <form className="space-y-4" onSubmit={form(async () => {
        const n = { raum: w.raum.trim(), regal: w.regal.trim(), fach: w.fach.trim() };
        if (!n.raum) throw new Error('Bitte einen Raum eingeben.');
        if (orte.some((x) => x.id !== o.id && ortName(x).toLowerCase() === ortName(n).toLowerCase())) throw new Error('Diesen Lagerplatz gibt es schon.');
        await speichere(lager.id, 'orte', n, o.id);
        zu();
      })}>
        {TEILE.map((k) => <Feld key={k} titel={TITEL[k]}>{(i) => <input id={i} autoFocus={k === 'raum'} maxLength={60} placeholder={{ raum: 'z. B. Keller', regal: 'z. B. A', fach: 'z. B. 3' }[k]} className="feld" value={w[k]} onChange={(e) => setW({ ...w, [k]: e.target.value })} />}</Feld>)}
        <Knopf type="submit" disabled={laeuft} className="w-full">Speichern</Knopf>
      </form>
    </Dialog>
  );
}
/** Bereiche wie „1-5“ oder „A-D“ auffächern. */
export function bereich(s: string): string[] {
  return s.split(',').flatMap((t) => {
    const x = t.trim();
    const n = /^(\d+)\s*-\s*(\d+)$/.exec(x);
    const b = /^([A-Za-z])\s*-\s*([A-Za-z])$/.exec(x);
    const [von, bis] = n ? [Number(n[1]), Number(n[2])] : b ? [b[1].charCodeAt(0), b[2].charCodeAt(0)] : [1, 0];
    if (von > bis || bis - von > 200) return x ? [x] : [];
    return Array.from({ length: bis - von + 1 }, (_, i) => (n ? String(von + i).padStart(n[1].length, '0') : String.fromCharCode(von + i)));
  });
}
function VieleOrte({ zu }: { zu: () => void }) {
  const { lager, orte } = useLager();
  const [w, setW] = useState({ raum: '', regal: 'A-C', fach: '1-4' });
  const { form, laeuft } = useAblauf();
  const da = new Set(orte.map((o) => ortName(o).toLowerCase()));
  const neu = (bereich(w.regal).length ? bereich(w.regal) : ['']).flatMap((regal) => (bereich(w.fach).length ? bereich(w.fach) : ['']).map((fach) => ({ raum: w.raum.trim(), regal, fach }))).filter((o) => !da.has(ortName(o).toLowerCase()));
  return (
    <Dialog titel="Mehrere Lagerplätze anlegen" zu={zu}>
      <form className="space-y-4" onSubmit={form(async () => {
        if (!w.raum.trim()) throw new Error('Bitte einen Raum eingeben.');
        if (neu.length > 500) throw new Error('Höchstens 500 Lagerplätze auf einmal.');
        for (const o of neu) await speichere(lager.id, 'orte', o);
        melde(`${neu.length} Lagerplätze angelegt.`);
        zu();
      })}>
        <Feld titel="Raum">{(i) => <input id={i} autoFocus maxLength={60} className="feld" value={w.raum} onChange={(e) => setW({ ...w, raum: e.target.value })} />}</Feld>
        <Feld titel="Regale" hinweis="Bereich wie A-C oder Liste wie Nord, Süd">{(i) => <input id={i} className="feld" value={w.regal} onChange={(e) => setW({ ...w, regal: e.target.value })} />}</Feld>
        <Feld titel="Fächer je Regal" hinweis="Bereich wie 1-4">{(i) => <input id={i} className="feld" value={w.fach} onChange={(e) => setW({ ...w, fach: e.target.value })} />}</Feld>
        <Knopf type="submit" disabled={laeuft || !neu.length} className="w-full">{neu.length} Lagerplätze anlegen</Knopf>
      </form>
    </Dialog>
  );
}

export function Kategorien() {
  const { lager, kategorien, artikel, darf, admin } = useLager();
  const [name, setName] = useState('');
  const [aendern, setAendern] = useState<Kategorie | null>(null);
  const [weg, setWeg] = useState<Kategorie | null>(null);
  const { form, laeuft } = useAblauf();
  const pruefe = (n: string, id?: string) => {
    if (!n.trim()) throw new Error('Bitte einen Namen eingeben.');
    if (kategorien.some((k) => k.id !== id && k.name.toLowerCase() === n.trim().toLowerCase())) throw new Error('Diese Kategorie gibt es schon.');
    return { name: n.trim() };
  };
  return (
    <div className="mx-auto max-w-2xl">
      <Kopf titel="Kategorien" />
      {darf && <form className="mb-4 flex gap-2" onSubmit={form(async () => { await speichere(lager.id, 'kategorien', pruefe(name)); setName(''); })}><input aria-label="Neue Kategorie" placeholder="Neue Kategorie" maxLength={60} className="feld" value={name} onChange={(e) => setName(e.target.value)} /><Knopf type="submit" disabled={laeuft}><Plus size={20} /> Anlegen</Knopf></form>}
      {!kategorien.length && <Leer titel="Noch keine Kategorien"><p>Zum Beispiel Werkzeug, Verbrauchsmaterial oder Lebensmittel.</p></Leer>}
      <ul className="space-y-2">{kategorien.map((k) => (
        <li key={k.id} className="flex items-center rounded-xl bg-flaeche pl-4">
          <Link to={`/artikel?kategorie=${k.id}`} className="flex min-h-14 min-w-0 flex-1 items-center gap-3"><strong className="truncate">{k.name}</strong><span className="shrink-0 text-sm">{zahl(artikel.filter((a) => a.kategorie_id === k.id).length)} Artikel</span></Link>
          {darf && <Symbol name={`${k.name} umbenennen`} onClick={() => setAendern(k)}><Pencil size={20} /></Symbol>}
          {admin && <Symbol name={`${k.name} löschen`} onClick={() => setWeg(k)}><Trash2 size={20} /></Symbol>}
        </li>
      ))}</ul>
      {aendern && <KategorieDialog k={aendern} zu={() => setAendern(null)} sichern={(n) => speichere(lager.id, 'kategorien', pruefe(n, aendern.id), aendern.id)} />}
      {weg && <Nachfrage titel={`Kategorie „${weg.name}“ löschen?`} knopf="Kategorie löschen" zu={() => setWeg(null)} tun={() => loesche(lager.id, 'kategorien', weg.id)}><p>Die Artikel bleiben erhalten und haben danach keine Kategorie mehr.</p></Nachfrage>}
    </div>
  );
}
function KategorieDialog({ k, zu, sichern }: { k: Kategorie; zu: () => void; sichern: (n: string) => Promise<unknown> }) {
  const [n, setN] = useState(k.name);
  const { form, laeuft } = useAblauf();
  return (
    <Dialog titel="Kategorie umbenennen" zu={zu}>
      <form className="space-y-4" onSubmit={form(async () => { await sichern(n); zu(); })}>
        <Feld titel="Name">{(i) => <input id={i} autoFocus maxLength={60} className="feld" value={n} onChange={(e) => setN(e.target.value)} />}</Feld>
        <Knopf type="submit" disabled={laeuft} className="w-full">Speichern</Knopf>
      </form>
    </Dialog>
  );
}
