import { Printer } from 'lucide-react';
import { useMemo, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { Feld, Knopf, Kopf, Leer, useAblauf } from '../components/ui';
import { gibAus } from '../lib/dateien';
import { BOEGEN, etikettenPdf } from '../lib/etiketten';
import { heute, ortName, zahl } from '../lib/format';
import { useLager } from '../lib/kontext';
import { qrArtikel, qrOrt } from '../lib/scan';
import { suche } from './ArtikelListe';

export function Etiketten() {
  const l = useLager();
  const [p] = useSearchParams();
  const [was, setWas] = useState<'artikel' | 'orte'>(p.get('raum') ? 'orte' : 'artikel');
  const [wahl, setWahl] = useState(() => new Set(p.get('artikel') ? [p.get('artikel')!] : p.get('raum') ? l.orte.filter((o) => o.raum === p.get('raum')).map((o) => o.id) : []));
  const [q, setQ] = useState('');
  const [bogenId, setBogenId] = useState(() => localStorage.getItem('lf-bogen') ?? BOEGEN[0].id);
  const [kopien, setKopien] = useState('1');
  const [start, setStart] = useState('1');
  const { los, laeuft } = useAblauf();
  const bogen = BOEGEN.find((b) => b.id === bogenId) ?? BOEGEN[0];
  const proSeite = bogen.spalten * bogen.zeilen;

  const zeilen = useMemo(() => (was === 'artikel'
    ? l.artikel.filter((a) => !q.trim() || suche(l, a, q.trim())).map((a) => ({ id: a.id, code: qrArtikel(a.id), titel: a.name, zeile: ortName(l.ortVon.get(a.ort_id ?? '')) }))
    : l.orte.filter((o) => ortName(o).toLowerCase().includes(q.trim().toLowerCase())).map((o) => ({ id: o.id, code: qrOrt(o.id), titel: [o.regal, o.fach].filter(Boolean).join(' › ') || o.raum, zeile: o.regal || o.fach ? o.raum : '' }))), [was, l, q]);
  const gewaehlt = (was === 'artikel' ? l.artikel : l.orte).filter((x) => wahl.has(x.id)).length;
  const alle = zeilen.length > 0 && zeilen.every((z) => wahl.has(z.id));
  const wechsle = (id: string) => setWahl((w) => { const n = new Set(w); if (!n.delete(id)) n.add(id); return n; });

  const drucke = () => los(async () => {
    const n = Number(kopien);
    const s = Number(start);
    if (!Number.isInteger(n) || n < 1 || n > 200) throw new Error('Kopien: bitte 1 bis 200 eingeben.');
    if (!Number.isInteger(s) || s < 1 || s > proSeite) throw new Error(`Startfeld: bitte 1 bis ${proSeite} eingeben.`);
    const quelle = was === 'artikel'
      ? l.artikel.map((a) => ({ id: a.id, code: qrArtikel(a.id), titel: a.name, zeile: ortName(l.ortVon.get(a.ort_id ?? '')) }))
      : l.orte.map((o) => ({ id: o.id, code: qrOrt(o.id), titel: [o.regal, o.fach].filter(Boolean).join(' › ') || o.raum, zeile: o.regal || o.fach ? o.raum : '' }));
    const e = quelle.filter((z) => wahl.has(z.id)).flatMap((z) => Array.from({ length: n }, () => z));
    if (e.length > 5000) throw new Error('Höchstens 5000 Etiketten auf einmal.');
    localStorage.setItem('lf-bogen', bogen.id);
    await gibAus(`etiketten-${heute()}.pdf`, await etikettenPdf(e, bogen, s - 1));
  });
  const art = 'min-h-12 flex-1 rounded-md px-3 font-semibold aria-pressed:bg-tinte aria-pressed:text-grund';
  return (
    <>
      <Kopf titel="QR-Etiketten" />
      <div className="grid items-start gap-6 lg:grid-cols-[1fr_22rem]">
        <section className="lg:order-none">
          <div role="group" aria-label="Was drucken" className="mb-2 flex rounded-lg bg-tief p-1">
            <button type="button" className={art} aria-pressed={was === 'artikel'} onClick={() => { setWas('artikel'); setWahl(new Set()); }}>Artikel</button>
            <button type="button" className={art} aria-pressed={was === 'orte'} onClick={() => { setWas('orte'); setWahl(new Set()); }}>Lagerplätze</button>
          </div>
          <input type="search" aria-label="Suchen" placeholder="Suchen" className="feld mb-2" value={q} onChange={(e) => setQ(e.target.value)} />
          {!zeilen.length ? <Leer titel="Nichts gefunden" /> : (
            <ul className="max-h-[55dvh] divide-y divide-linie/50 overflow-y-auto rounded-xl bg-flaeche px-4">
              <li><label className="flex min-h-12 items-center gap-3 font-bold"><input type="checkbox" className="size-6 accent-fuchs" checked={alle} onChange={() => setWahl((w) => { const n = new Set(w); for (const z of zeilen) { if (alle) n.delete(z.id); else n.add(z.id); } return n; })} /> Alle {zahl(zeilen.length)} auswählen</label></li>
              {zeilen.slice(0, 500).map((z) => <li key={z.id}><label className="flex min-h-12 items-center gap-3 py-1"><input type="checkbox" className="size-6 shrink-0 accent-fuchs" checked={wahl.has(z.id)} onChange={() => wechsle(z.id)} /><span className="min-w-0"><span className="block font-semibold">{z.titel}</span>{z.zeile && <span className="text-sm text-leise">{z.zeile}</span>}</span></label></li>)}
              {zeilen.length > 500 && <li className="py-3 text-sm">Nur die ersten 500 werden angezeigt. „Alle auswählen“ nimmt trotzdem alle.</li>}
            </ul>
          )}
        </section>
        <section className="karte space-y-4 lg:sticky lg:top-8">
          <Feld titel="Etiketten-Format">{(i) => <select id={i} className="feld" value={bogen.id} onChange={(e) => { setBogenId(e.target.value); setStart('1'); }}>{BOEGEN.map((b) => <option key={b.id} value={b.id}>{b.name}</option>)}</select>}</Feld>
          <div className="grid grid-cols-2 gap-3">
            <Feld titel="Kopien">{(i) => <input id={i} inputMode="numeric" className="feld" value={kopien} onChange={(e) => setKopien(e.target.value)} />}</Feld>
            {proSeite > 1 && <Feld titel="Ab Feld Nr.">{(i) => <input id={i} inputMode="numeric" className="feld" value={start} onChange={(e) => setStart(e.target.value)} />}</Feld>}
          </div>
          <Knopf className="w-full" disabled={!gewaehlt || laeuft} onClick={() => void drucke()}><Printer size={20} /> {laeuft ? 'PDF wird erstellt …' : gewaehlt ? `PDF mit ${zahl(gewaehlt * (Number(kopien) || 1))} Etiketten` : 'Etiketten auswählen'}</Knopf>
          <p className="text-sm text-leise">Beim Drucken „Tatsächliche Größe“ bzw. 100 % einstellen, sonst passen die Etiketten nicht genau.{proSeite > 1 && ' Mit „Ab Feld Nr.“ nutzt du angefangene Bögen weiter.'}</p>
        </section>
      </div>
    </>
  );
}
