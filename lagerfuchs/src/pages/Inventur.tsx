import { useLiveQuery } from 'dexie-react-hooks';
import { ArrowLeft, Download, Plus, ScanLine, Trash2 } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { Schild } from '../components/Buchen';
import { ScanFenster } from '../components/Kamera';
import { Dialog, Feld, Knopf, Kopf, Leer, Nachfrage, Symbol, knopf, useAblauf } from '../components/ui';
import { artikelMitCode, loesche, speichere, zaehle } from '../lib/aktionen';
import { inventurCsv } from '../lib/csv';
import { gibAus } from '../lib/dateien';
import { type Artikel, db, runde } from '../lib/db';
import { heute, leseZahl, mitVorzeichen, ortName, vergleiche, zahl, zeit } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { empfange, leseCode, signal } from '../lib/scan';
import { abgleichen, useSyncStatus } from '../lib/sync';
import { rpc } from '../lib/supabase';
import { suche } from './ArtikelListe';

export function InventurListe() {
  const { inventuren, darf, admin, lager, orte } = useLager();
  const nav = useNavigate();
  const [neu, setNeu] = useState(false);
  const [name, setName] = useState(`Inventur ${new Date().toLocaleDateString('de-DE')}`);
  const [raum, setRaum] = useState('');
  const [weg, setWeg] = useState<string | null>(null);
  const { form, laeuft } = useAblauf();
  return (
    <div className="mx-auto max-w-3xl">
      <Kopf titel="Inventur">{darf && <Knopf onClick={() => setNeu(true)}><Plus size={20} /> Starten</Knopf>}</Kopf>
      {!inventuren.length && <Leer titel="Noch keine Inventur"><p className="max-w-md">Bei einer Inventur zählst du nach, was wirklich da ist. Lagerfuchs vergleicht Soll und Ist und korrigiert am Ende die Bestände. Mehrere Leute können gleichzeitig zählen.</p></Leer>}
      <ul className="space-y-2">{inventuren.map((i) => (
        <li key={i.id} className="flex items-center rounded-xl bg-flaeche pl-4">
          <Link to={`/inventur/${i.id}`} className="min-h-16 flex-1 py-2"><strong className="block text-lg">{i.name}</strong><span className="text-sm">{i.raum || 'Ganzes Lager'} · {i.status === 'offen' ? <strong className="text-fuchs">läuft seit {zeit(i.gestartet_am)}</strong> : `abgeschlossen am ${zeit(i.abgeschlossen_am!)}`}</span></Link>
          {admin && <Symbol name={`${i.name} löschen`} onClick={() => setWeg(i.id)}><Trash2 size={20} /></Symbol>}
        </li>
      ))}</ul>
      {neu && (
        <Dialog titel="Inventur starten" zu={() => setNeu(false)}>
          <form className="space-y-4" onSubmit={form(async () => { if (!name.trim()) throw new Error('Bitte einen Namen eingeben.'); nav(`/inventur/${await speichere(lager.id, 'inventuren', { name: name.trim(), raum, gestartet_am: new Date().toISOString() })}`); })}>
            <Feld titel="Name">{(i) => <input id={i} maxLength={100} className="feld" value={name} onChange={(e) => setName(e.target.value)} />}</Feld>
            <Feld titel="Was wird gezählt?">{(i) => <select id={i} className="feld" value={raum} onChange={(e) => setRaum(e.target.value)}><option value="">Ganzes Lager</option>{[...new Set(orte.map((o) => o.raum))].map((r) => <option key={r} value={r}>Nur {r}</option>)}</select>}</Feld>
            <Knopf type="submit" disabled={laeuft} className="w-full">Zählen beginnen</Knopf>
          </form>
        </Dialog>
      )}
      {weg && <Nachfrage titel="Inventur löschen?" knopf="Inventur löschen" zu={() => setWeg(null)} tun={() => loesche(lager.id, 'inventuren', weg)}><p>Die Zählliste wird entfernt. Schon übernommene Korrekturen bleiben im Bestand und im Verlauf.</p></Nachfrage>}
    </div>
  );
}

export function InventurDetail() {
  const { id = '' } = useParams();
  const l = useLager();
  const { verbunden } = useSyncStatus();
  const inv = l.inventuren.find((i) => i.id === id);
  const offen = inv?.status === 'offen';
  // Ohne eigene Wahl: beim Zählen das Fehlende, danach die Abweichungen (die Inventur kann beim ersten Anzeigen noch laden)
  const [wahl, setZeige] = useState<'fehlt' | 'gezaehlt' | 'abweichung' | null>(null);
  const zeige = wahl ?? (offen ? 'fehlt' : 'abweichung');
  const [q, setQ] = useState('');
  const [aktiv, setAktiv] = useState<string | null>(null);
  const [scan, setScan] = useState(false);
  const [schluss, setSchluss] = useState(false);
  const [max, setMax] = useState(100);
  const { los, laeuft } = useAblauf();
  const zliste = useLiveQuery(() => db().zaehlungen.where('inventur_id').equals(id).toArray(), [id]);
  const entwurf = useRef('');
  const gezaehlt = new Map((zliste ?? []).map((z) => [z.artikel_id, z]));

  const sichere = async (a: Artikel, wert: string) => {
    const n = leseZahl(wert);
    if (!(n >= 0)) throw new Error('Bitte eine gültige Menge eingeben.');
    await zaehle(l.lager.id, id, a.id, a.bestand, n);
    entwurf.current = '';
  };
  const code = async (roh: string) => {
    if (!offen || !l.darf) return;
    const c = leseCode(roh);
    if (!c || c.art === 'ort') { signal('fehler'); melde('Bitte einen Artikel scannen.', 'fehler'); return; }
    const a = c.art === 'artikel' ? l.artikelVon.get(c.id) : await artikelMitCode(l.lager.id, c.code);
    if (!a || a.geloescht_am) { signal('fehler'); melde('Dieser Artikel ist nicht im Lager angelegt.', 'fehler'); return; }
    if (a.id === aktiv) return;
    // Schon eingetippte Menge des vorigen Artikels nicht verlieren
    const vorher = l.artikelVon.get(aktiv ?? '');
    if (vorher && entwurf.current.trim()) await sichere(vorher, entwurf.current);
    signal('ok');
    setAktiv(a.id);
  };
  const ziel = useRef(code);
  ziel.current = code;
  useEffect(() => empfange((c) => void los(() => ziel.current(c))), []);

  if (!inv) return <Leer titel="Diese Inventur gibt es nicht (mehr)"><Link to="/inventur" className={knopf()}>Alle Inventuren</Link></Leer>;
  const umfang = l.artikel.filter((a) => gezaehlt.has(a.id) || !inv.raum || l.ortVon.get(a.ort_id ?? '')?.raum === inv.raum);
  const diff = (a: Artikel) => { const z = gezaehlt.get(a.id); return z ? runde(z.ist - z.soll) : 0; };
  const listen = { fehlt: umfang.filter((a) => !gezaehlt.has(a.id)), gezaehlt: umfang.filter((a) => gezaehlt.has(a.id)), abweichung: umfang.filter((a) => diff(a)) };
  const liste = listen[zeige].filter((a) => !q.trim() || suche(l, a, q.trim())).sort((a, b) => vergleiche(ortName(l.ortVon.get(a.ort_id ?? '')), ortName(l.ortVon.get(b.ort_id ?? ''))));
  const a = l.artikelVon.get(aktiv ?? '');
  const wartet = l.ausgang.some((w) => w.lager_id === l.lager.id);
  const formular = a && <ZaehlForm key={a.id} a={a} vorher={gezaehlt.get(a.id)?.ist} entwurf={entwurf} fertig={(w) => los(async () => { await sichere(a, w); setAktiv(null); melde(`${a.name}: ${w.trim()} ${a.einheit} gezählt.`); })} />;
  const tab = 'min-h-12 flex-1 rounded-md px-2 font-semibold aria-pressed:bg-tinte aria-pressed:text-grund';
  return (
    <>
      <Kopf titel={inv.name} zurueck={<Link to="/inventur" aria-label="Zurück" className="grid size-12 place-items-center rounded-lg hover:bg-tief"><ArrowLeft /></Link>}>
        <Knopf art="neben" onClick={() => void los(() => gibAus(`inventur-${heute()}.csv`, inventurCsv(umfang.map((x) => { const z = gezaehlt.get(x.id); return { name: x.name, ort: ortName(l.ortVon.get(x.ort_id ?? '')), soll: z?.soll ?? x.bestand, ist: z?.ist ?? null, einheit: x.einheit }; }))))}><Download size={20} /> CSV</Knopf>
        {offen && l.admin && <Knopf art="neben" onClick={() => setSchluss(true)}>Abschließen</Knopf>}
      </Kopf>
      <p className="mb-2 font-medium">{zahl(listen.gezaehlt.length)} von {zahl(umfang.length)} gezählt · {zahl(listen.abweichung.length)} Abweichungen{inv.raum && ` · nur ${inv.raum}`}</p>
      <progress className="mb-4 h-3 w-full accent-fuchs" aria-label="Fortschritt" value={listen.gezaehlt.length} max={umfang.length || 1} />
      {offen && l.darf && <Knopf className="mb-4 min-h-16 w-full text-xl lg:hidden" onClick={() => { setAktiv(null); setScan(true); }}><ScanLine /> Scannen und zählen</Knopf>}
      {offen && l.darf && <p className="mb-4 hidden text-leise lg:block">Scanne mit dem Handscanner oder klicke auf einen Artikel, um die gezählte Menge einzugeben. <button type="button" className="font-semibold text-tinte underline underline-offset-4" onClick={() => { setAktiv(null); setScan(true); }}>Webcam benutzen</button></p>}
      <div role="group" aria-label="Anzeigen" className="mb-2 flex rounded-lg bg-tief p-1">
        <button type="button" className={tab} aria-pressed={zeige === 'fehlt'} onClick={() => setZeige('fehlt')}>Offen {listen.fehlt.length}</button>
        <button type="button" className={tab} aria-pressed={zeige === 'gezaehlt'} onClick={() => setZeige('gezaehlt')}>Gezählt {listen.gezaehlt.length}</button>
        <button type="button" className={tab} aria-pressed={zeige === 'abweichung'} onClick={() => setZeige('abweichung')}>Differenz {listen.abweichung.length}</button>
      </div>
      <input type="search" aria-label="Artikel suchen" placeholder="Artikel oder Platz suchen" className="feld mb-2" value={q} onChange={(e) => setQ(e.target.value)} />
      <ul className="space-y-2">{liste.slice(0, max).map((x) => {
        const z = gezaehlt.get(x.id);
        const inhalt = (
          <>
            <span className="min-w-0 flex-1"><strong className="block">{x.name}</strong><Schild ort={l.ortVon.get(x.ort_id ?? '')} /></span>
            <span className="text-right text-sm">Soll<span className="zahl block text-xl">{zahl(z?.soll ?? x.bestand)}</span></span>
            <span className="text-right text-sm">Ist<span className="zahl block text-xl">{z ? zahl(z.ist) : '–'}</span></span>
            <span className={`zahl w-16 text-right text-2xl ${diff(x) < 0 ? 'text-rot' : diff(x) > 0 ? 'text-gelb' : ''}`}>{z ? (diff(x) ? mitVorzeichen(diff(x)) : '✓') : ''}</span>
          </>
        );
        const k = 'karte flex w-full items-center gap-3 !py-2 text-left';
        return <li key={x.id}>{offen && l.darf ? <button type="button" className={`${k} hover:bg-tief`} onClick={() => setAktiv(x.id)}>{inhalt}</button> : <div className={k}>{inhalt}</div>}</li>;
      })}</ul>
      {liste.length > max && <Knopf art="neben" className="mt-2 w-full" onClick={() => setMax(max + 200)}>Mehr anzeigen</Knopf>}
      {!liste.length && <p className="karte">{zeige === 'fehlt' ? 'Alles gezählt.' : zeige === 'abweichung' ? 'Keine Abweichungen.' : 'Noch nichts gezählt.'}</p>}
      {scan && <ScanFenster titel={inv.name} zu={() => { setScan(false); setAktiv(null); }} onCode={(c) => void los(() => code(c))}><div className="p-4">{formular || <p>Halte den Code eines Artikels in den Rahmen. {zahl(listen.gezaehlt.length)} von {zahl(umfang.length)} gezählt.</p>}</div></ScanFenster>}
      {a && !scan && <Dialog titel="Gezählte Menge" zu={() => { entwurf.current = ''; setAktiv(null); }}>{formular}</Dialog>}
      {schluss && (verbunden && !wartet ? (
        <Nachfrage titel="Inventur abschließen?" knopf={laeuft ? '…' : 'Abschließen und Bestände korrigieren'} zu={() => setSchluss(false)} tun={async () => { const n = await rpc<number>('inventur_abschliessen', { p_id: id }); await abgleichen(); setZeige('abweichung'); melde(n ? `Fertig. ${n} Bestände wurden korrigiert.` : 'Fertig. Alles hat gestimmt.'); }}>
          <p>{listen.abweichung.length ? `${listen.abweichung.length} Bestände werden auf den gezählten Wert korrigiert.` : 'Es gibt keine Abweichungen.'}</p>
          {!!listen.fehlt.length && <p><strong>{listen.fehlt.length} Artikel sind noch nicht gezählt.</strong> Ihr Bestand bleibt unverändert.</p>}
        </Nachfrage>
      ) : (
        <Dialog titel="Noch nicht möglich" zu={() => setSchluss(false)}><p>Zum Abschließen brauchst du Internet und alle Zählungen müssen übertragen sein. Weiterzählen geht auch offline.</p></Dialog>
      ))}
    </>
  );
}

function ZaehlForm({ a, vorher, entwurf, fertig }: { a: Artikel; vorher?: number; entwurf: { current: string }; fertig: (w: string) => void }) {
  const { ortVon } = useLager();
  const [w, setW] = useState('');
  const setze = (x: string) => { entwurf.current = x; setW(x); };
  return (
    <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); fertig(w); }}>
      <p><strong className="block text-xl">{a.name}</strong><Schild ort={ortVon.get(a.ort_id ?? '')} /></p>
      <p>Soll: <strong>{zahl(a.bestand)} {a.einheit}</strong>{vorher !== undefined && ` · bisher gezählt: ${zahl(vorher)}`}</p>
      <div className="flex gap-2"><input autoFocus inputMode="decimal" aria-label={`Gezählte Menge in ${a.einheit}`} placeholder="Ist-Menge" className="feld zahl !min-h-16 text-3xl" value={w} onChange={(e) => setze(e.target.value)} /><Knopf type="submit" className="min-h-16">Speichern</Knopf></div>
      <Knopf art="neben" className="w-full" onClick={() => fertig(String(a.bestand).replace('.', ','))}>Stimmt genau ({zahl(a.bestand)})</Knopf>
    </form>
  );
}
