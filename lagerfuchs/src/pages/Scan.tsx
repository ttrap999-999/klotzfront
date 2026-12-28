import { Camera, Keyboard, Undo2 } from 'lucide-react';
import { useCallback, useEffect, useRef, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { DemoCodes } from '../demo/teile';
import { ArtikelTafel } from '../components/Buchen';
import { Kamera, ScanFenster } from '../components/Kamera';
import { Knopf, Kopf, Symbol, knopf, useBreit } from '../components/ui';
import { artikelMitCode, buche, storniere } from '../lib/aktionen';
import type { Artikel, Buchung } from '../lib/db';
import { aendere, useEinstellungen } from '../lib/einstellungen';
import { mitVorzeichen, zahl } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { empfange, leseCode, signal } from '../lib/scan';
import { istApp, istDemo, text } from '../lib/supabase';

interface Eintrag { key: string; artikelId?: string; code?: string; buchungen: Buchung[] }

export function ScanSeite() {
  const { lager, artikelVon, darf } = useLager();
  const nav = useNavigate();
  const [param, setParam] = useSearchParams();
  const e = useEinstellungen();
  const serie = e.serie && darf;
  const [richtung, setRichtung] = useState<1 | -1>(1);
  const [treffer, setTreffer] = useState<string | null>(null);
  const [unbekannt, setUnbekannt] = useState<string | null>(null);
  const [liste, setListe] = useState<Eintrag[]>([]);
  const pc = useBreit() && !istApp; // in der App liegt die Kamera hinter der Oberfläche und braucht das Vollbild
  const [webcam, setWebcam] = useState(false);

  const verarbeite = useCallback(async (roh: string) => {
    const c = leseCode(roh);
    if (!c) return;
    if (c.art === 'ort') { signal('ok'); nav(`/artikel?ort=${c.id}`); return; }
    const a: Artikel | undefined = c.art === 'artikel' ? artikelVon.get(c.id) : await artikelMitCode(lager.id, c.code);
    if (!a || a.geloescht_am) {
      signal('fehler');
      if (c.art === 'artikel') { melde('Dieses Etikett gehört zu einem gelöschten Artikel oder einem anderen Lager.', 'fehler'); return; }
      if (serie) setListe((l) => (l.some((x) => x.code === c.code) ? l : [{ key: c.code, code: c.code, buchungen: [] }, ...l]));
      else { setTreffer(null); setUnbekannt(c.code); }
      return;
    }
    if (!serie) {
      if (treffer !== a.id) signal('ok');
      setUnbekannt(null);
      setTreffer(a.id);
      return;
    }
    try {
      const b = await buche(a.id, richtung, { notiz: 'Serienscan' });
      signal('ok');
      setListe((l) => {
        const alt = l.find((x) => x.artikelId === a.id);
        return [{ key: a.id, artikelId: a.id, buchungen: [...(alt?.buchungen ?? []), b] }, ...l.filter((x) => x !== alt)];
      });
    } catch (f) { signal('fehler'); melde(`${a.name}: ${text(f)}`, 'fehler'); }
  }, [lager.id, artikelVon, serie, richtung, treffer, nav]);

  const v = useRef(verarbeite);
  v.current = verarbeite;
  useEffect(() => empfange((c) => void v.current(c)), []);
  const code = param.get('code');
  useEffect(() => { if (code) { setParam({}, { replace: true }); void v.current(code); } }, [code, setParam]);

  const zuruecknehmen = async (x: Eintrag) => {
    const b = x.buchungen[x.buchungen.length - 1];
    try {
      await storniere(b);
      setListe((l) => l.map((y) => (y === x ? { ...y, buchungen: y.buchungen.slice(0, -1) } : y)).filter((y) => y.code || y.buchungen.length));
    } catch (f) { melde(text(f), 'fehler'); }
  };

  const a = treffer ? artikelVon.get(treffer) : undefined;
  const art = 'min-h-12 rounded-md px-3 font-semibold aria-pressed:bg-tinte aria-pressed:text-grund';
  const modus = darf && (
    <div className="flex flex-wrap gap-2">
      <div role="group" aria-label="Scan-Art" className="flex flex-1 rounded-lg bg-tief p-1 [&>button]:flex-1">
        <button type="button" className={art} aria-pressed={!serie} onClick={() => aendere({ serie: false })}>Einzeln</button>
        <button type="button" className={art} aria-pressed={serie} onClick={() => { aendere({ serie: true }); setTreffer(null); setUnbekannt(null); }}>Serie</button>
      </div>
      {serie && (
        <div role="group" aria-label="Jeder Scan bucht" className="flex flex-1 rounded-lg bg-tief p-1 [&>button]:flex-1">
          <button type="button" className={art} aria-pressed={richtung === -1} onClick={() => setRichtung(-1)}>−1 raus</button>
          <button type="button" className={art} aria-pressed={richtung === 1} onClick={() => setRichtung(1)}>+1 rein</button>
        </div>
      )}
    </div>
  );
  const ergebnis = serie ? (
    <ul className="divide-y divide-linie">
      {liste.map((x) => {
        const y = artikelVon.get(x.artikelId ?? '');
        return (
          <li key={x.key} className="flex min-h-14 items-center gap-2 py-1">
            {y ? (
              <>
                <span className="mr-auto min-w-0"><strong className="block truncate">{y.name}</strong><span className="text-sm text-leise">Bestand {zahl(y.bestand)} {y.einheit}</span></span>
                <span className="zahl text-3xl">{mitVorzeichen(x.buchungen.reduce((s, b) => s + b.menge, 0))}</span>
                <Symbol name={`Letzten Scan von ${y.name} zurücknehmen`} onClick={() => void zuruecknehmen(x)}><Undo2 /></Symbol>
              </>
            ) : (
              <>
                <span className="mr-auto min-w-0"><strong className="block text-rot">Unbekannt</strong><span className="block truncate text-sm">{x.code}</span></span>
                <Knopf art="neben" onClick={() => nav(`/artikel/neu?code=${encodeURIComponent(x.code!)}&zurueck=scan`)}>Anlegen</Knopf>
              </>
            )}
          </li>
        );
      })}
      {!liste.length && <li className="py-3 text-leise">Jeder Scan bucht sofort {richtung === 1 ? 'einen Zugang' : 'einen Abgang'}. Für mehrere gleiche Teile den Code kurz aus dem Bild nehmen und erneut scannen.</li>}
    </ul>
  ) : a ? <ArtikelTafel key={a.id} a={a} /> : unbekannt ? (
    <section className="space-y-3">
      <h2 className="text-2xl">Diesen Artikel gibt es noch nicht</h2>
      <p className="font-medium break-all">Code: {unbekannt}</p>
      {darf ? <Knopf className="min-h-16 w-full text-xl" onClick={() => nav(`/artikel/neu?code=${encodeURIComponent(unbekannt)}&zurueck=scan`)}>Artikel anlegen</Knopf> : <p>Du darfst dieses Lager nur ansehen.</p>}
    </section>
  ) : <p className="text-leise">{pc ? 'Scanne mit dem USB-Handscanner, der Webcam oder tippe den Code ein.' : 'Halte den Barcode oder das QR-Etikett in den Rahmen.'}</p>;

  if (pc)
    return (
      <>
        <Kopf titel="Scannen" />
        <div className="grid grid-cols-2 items-start gap-6">
          <div className="space-y-4">
            {modus}
            {istDemo && <DemoCodes />}
            <Tippen onCode={verarbeite} auto />
            {webcam ? (
              <><Kamera onCode={(c) => void verarbeite(c)} className="aspect-video rounded-xl" /><Knopf art="neben" className="w-full" onClick={() => setWebcam(false)}>Webcam ausschalten</Knopf></>
            ) : <button type="button" className={knopf('neben', 'w-full')} onClick={() => setWebcam(true)}><Camera size={20} /> Mit der Webcam scannen</button>}
          </div>
          <div className="karte">{ergebnis}</div>
        </div>
      </>
    );
  return (
    <ScanFenster titel="Scannen" zu={() => nav('/')} onCode={(c) => void verarbeite(c)}>
      <div className="space-y-3 p-3">{ergebnis}{modus}{istDemo && <DemoCodes />}<TippenKlappe onCode={verarbeite} /></div>
    </ScanFenster>
  );
}

function Tippen({ onCode, auto }: { onCode: (c: string) => Promise<void>; auto?: boolean }) {
  const [c, setC] = useState('');
  return (
    <form className="flex gap-2" onSubmit={(e) => { e.preventDefault(); if (c.trim()) { void onCode(c); setC(''); } }}>
      <input autoFocus={auto} aria-label="Barcode eintippen" placeholder="Barcode eintippen" className="feld" autoComplete="off" autoCapitalize="off" value={c} onChange={(e) => setC(e.target.value)} />
      <Knopf type="submit">Suchen</Knopf>
    </form>
  );
}
function TippenKlappe({ onCode }: { onCode: (c: string) => Promise<void> }) {
  const [auf, setAuf] = useState(false);
  return auf ? <Tippen auto onCode={async (c) => { setAuf(false); await onCode(c); }} /> : <Knopf art="leise" className="w-full" onClick={() => setAuf(true)}><Keyboard size={20} /> Code eintippen</Knopf>;
}
