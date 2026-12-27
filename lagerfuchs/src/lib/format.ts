import type { Artikel, Buchung, Ort } from './db';

export const zahl = (n: number) => n.toLocaleString('de-DE', { maximumFractionDigits: 3 });
export const mitVorzeichen = (n: number) => `${n > 0 ? '+' : n < 0 ? '−' : '±'}${zahl(Math.abs(n))}`;
export const EINHEITEN = ['Stück', 'Packung', 'Karton', 'Palette', 'Kiste', 'Flasche', 'Dose', 'Rolle', 'Paar', 'Set', 'kg', 'g', 'l', 'ml', 'm', 'cm', 'm²'];

/** „1.234,5“, „1234,5“ und „1234.5“ verstehen. */
export function leseZahl(s: string): number {
  let t = s.trim().replace(/[\s\u00a0']/g, '').replace('−', '-');
  if (!t) return NaN;
  if (t.includes(',')) t = t.replace(/\./g, '').replace(',', '.');
  else if (/^-?[1-9]\d{0,2}(\.\d{3}){2,}$/.test(t)) t = t.replace(/\./g, '');
  return /^-?\d*\.?\d+$/.test(t) || /^-?\d+\.$/.test(t) ? Number(t) : NaN;
}

export const heute = () => new Date().toLocaleDateString('sv-SE');
export const tageBis = (tag: string) => Math.round((Date.parse(`${tag}T00:00:00Z`) - Date.parse(`${heute()}T00:00:00Z`)) / 86400000);
export const datum = (s: string) => { const [j, m, t] = s.slice(0, 10).split('-'); return `${t}.${m}.${j}`; };
export const zeit = (s: string) => new Date(s).toLocaleString('de-DE', { day: '2-digit', month: '2-digit', year: '2-digit', hour: '2-digit', minute: '2-digit' });
export const tagName = (s: string) => {
  const d = new Date(s).toLocaleDateString('sv-SE');
  const g = new Date(); g.setDate(g.getDate() - 1);
  return d === heute() ? 'Heute' : d === g.toLocaleDateString('sv-SE') ? 'Gestern' : new Date(s).toLocaleDateString('de-DE', { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
};
export const ortName = (o?: Pick<Ort, 'raum' | 'regal' | 'fach'> | null) => (o ? [o.raum, o.regal, o.fach].filter(Boolean).join(' › ') : '');
export const vergleiche = (a: string, b: string) => a.localeCompare(b, 'de', { numeric: true, sensitivity: 'base' });

export type Zustand = 'ok' | 'knapp' | 'leer';
/** Warnung, sobald der Mindestbestand unterschritten ist oder nichts mehr da ist, obwohl es einen Mindestbestand gibt. */
export const zustand = (a: Pick<Artikel, 'bestand' | 'mindestbestand'>): Zustand =>
  a.mindestbestand > 0 && a.bestand < a.mindestbestand ? (a.bestand === 0 ? 'leer' : 'knapp') : 'ok';
export const ART: Record<Buchung['art'], string> = { zugang: 'Zugang', abgang: 'Abgang', anfang: 'Anfangsbestand', inventur: 'Inventur', storno: 'Rückgängig' };
export const ROLLE = { admin: 'Admin', mitarbeiter: 'Mitarbeiter', ansehen: 'Nur ansehen' } as const;
