import { Minus, Plus } from 'lucide-react';
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { bucheMitMeldung } from '../lib/aktionen';
import type { Artikel, Ort } from '../lib/db';
import { datum, leseZahl, ortName, tageBis, zahl, zustand } from '../lib/format';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { einstellungen } from '../lib/einstellungen';
import { Foto } from './Foto';
import { Knopf } from './ui';

export const Schild = ({ ort }: { ort?: Ort | null }) => (ort ? <span className="schild">{ortName(ort)}</span> : <span className="text-leise">Kein Lagerplatz</span>);

export function Bestand({ a, gross }: { a: Artikel; gross?: boolean }) {
  const z = zustand(a);
  return (
    <span className={z === 'ok' ? '' : z === 'leer' ? 'text-rot' : 'text-gelb'}>
      <span className={`zahl ${gross ? 'text-6xl leading-none' : 'text-2xl leading-none'}`}>{zahl(a.bestand)}</span>{' '}
      <span className={gross ? 'text-xl font-semibold' : 'text-sm font-semibold'}>{a.einheit}</span>
    </span>
  );
}
/** Warnungen immer als Text, nie nur als Farbe. */
export function Warnung({ a }: { a: Artikel }) {
  const z = zustand(a);
  const t = a.ablauf && a.bestand > 0 ? tageBis(a.ablauf) : null;
  return (
    <>
      {z !== 'ok' && <span className={`text-sm font-bold ${z === 'leer' ? 'text-rot' : 'text-gelb'}`}>{z === 'leer' ? 'Leer' : 'Knapp'} – mindestens {zahl(a.mindestbestand)}</span>}
      {t !== null && t <= einstellungen().ablaufTage && <span className={`text-sm font-bold ${t < 0 ? 'text-rot' : 'text-gelb'}`}>{t < 0 ? `Abgelaufen am ${datum(a.ablauf!)}` : t === 0 ? 'Läuft heute ab' : `Läuft in ${t} ${t === 1 ? 'Tag' : 'Tagen'} ab`}</span>}
    </>
  );
}

/** Die großen Knöpfe: −1, +1 und freie Menge. */
export function BuchKnoepfe({ a }: { a: Artikel }) {
  const { darf } = useLager();
  const [menge, setMenge] = useState('');
  const [notiz, setNotiz] = useState('');
  if (!darf) return null;
  const freie = async (vz: 1 | -1) => {
    const n = leseZahl(menge);
    if (!(n > 0)) { melde('Bitte zuerst eine Menge eingeben.', 'fehler'); return; }
    if (await bucheMitMeldung(a, vz * n, { notiz: notiz.trim() })) { setMenge(''); setNotiz(''); }
  };
  return (
    <div className="space-y-3">
      <div className="grid grid-cols-2 gap-3">
        <button type="button" aria-label="1 entnehmen" disabled={a.bestand < 1} onClick={() => void bucheMitMeldung(a, -1)}
          className="zahl flex h-24 items-center justify-center gap-1 rounded-2xl border-4 border-tinte bg-flaeche text-5xl active:scale-[.97] disabled:opacity-40"><Minus size={36} strokeWidth={4} />1</button>
        <button type="button" aria-label="1 einlagern" onClick={() => void bucheMitMeldung(a, 1)}
          className="zahl flex h-24 items-center justify-center gap-1 rounded-2xl bg-fuchs text-5xl text-auf-fuchs active:scale-[.97]"><Plus size={36} strokeWidth={4} />1</button>
      </div>
      <form className="grid grid-cols-[1fr_auto_auto] gap-2" onSubmit={(e) => e.preventDefault()}>
        <input aria-label={`Menge in ${a.einheit}`} placeholder={`Menge (${a.einheit})`} inputMode="decimal" className="feld" value={menge} onChange={(e) => setMenge(e.target.value)} />
        <Knopf art="neben" onClick={() => void freie(-1)}>Raus</Knopf>
        <Knopf onClick={() => void freie(1)}>Rein</Knopf>
        {menge && <input aria-label="Notiz zur Buchung" placeholder="Notiz (optional)" maxLength={500} className="feld col-span-3" value={notiz} onChange={(e) => setNotiz(e.target.value)} />}
      </form>
    </div>
  );
}

export function ArtikelTafel({ a }: { a: Artikel }) {
  const { ortVon } = useLager();
  return (
    <section aria-label={a.name} className="space-y-4">
      <div className="flex gap-4">
        <Foto pfad={a.foto} className="size-24" />
        <div className="min-w-0 flex-1 space-y-1">
          <h2 className="text-2xl leading-tight break-words"><Link to={`/artikel/${a.id}`} className="underline-offset-4 hover:underline">{a.name}</Link></h2>
          <Schild ort={ortVon.get(a.ort_id ?? '')} />
          <div className="flex flex-wrap gap-x-3"><Warnung a={a} /></div>
        </div>
      </div>
      <div aria-live="polite"><Bestand a={a} gross /></div>
      <BuchKnoepfe a={a} />
    </section>
  );
}
