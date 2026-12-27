import Papa from 'papaparse';
import type { Artikel, Buchung, Kategorie, Ort } from './db';
import { ART, datum, leseZahl, ortName } from './format';
import { normiere } from './scan';

const nr = (n: number) => String(n).replace('.', ',');
// Text, der mit = + - @ beginnt, würde Excel als Formel ausführen.
const sicher = (s: string) => (/^[=+\-@\t\r]/.test(s) ? `'${s}` : s);
const klar = (s: string) => (/^'[=+\-@]/.test(s) ? s.slice(1) : s);
const schreibe = (fields: string[], data: string[][]) => `\ufeff${Papa.unparse({ fields, data }, { delimiter: ';', newline: '\r\n' })}`;

export function artikelCsv(artikel: Artikel[], orte: Map<string, Ort>, kategorien: Map<string, Kategorie>) {
  return schreibe(
    ['Name', 'Barcode', 'Bestand', 'Einheit', 'Mindestbestand', 'Kategorie', 'Raum', 'Regal', 'Fach', 'Ablaufdatum', 'Notiz'],
    artikel.map((a) => {
      const o = orte.get(a.ort_id ?? '');
      return [sicher(a.name), sicher(a.barcode ?? ''), nr(a.bestand), sicher(a.einheit), nr(a.mindestbestand), sicher(kategorien.get(a.kategorie_id ?? '')?.name ?? ''),
        sicher(o?.raum ?? ''), sicher(o?.regal ?? ''), sicher(o?.fach ?? ''), a.ablauf ? datum(a.ablauf) : '', sicher(a.notiz)];
    }),
  );
}
export function verlaufCsv(buchungen: Buchung[], artikel: Map<string, Artikel>, orte: Map<string, Ort>) {
  return schreibe(
    ['Zeitpunkt', 'Artikel', 'Barcode', 'Lagerplatz', 'Art', 'Menge', 'Bestand danach', 'Einheit', 'Wer', 'Notiz'],
    buchungen.map((b) => {
      const a = artikel.get(b.artikel_id);
      return [new Date(b.zeitpunkt).toLocaleString('de-DE'), sicher(a?.name ?? ''), sicher(a?.barcode ?? ''), sicher(ortName(orte.get(a?.ort_id ?? ''))), ART[b.art], nr(b.menge), nr(b.bestand_danach), sicher(a?.einheit ?? ''), sicher(b.user_name), sicher(b.notiz)];
    }),
  );
}
export const einkaufCsv = (z: { name: string; menge: number; einheit: string; bestand: string }[]) =>
  schreibe(['Artikel', 'Menge', 'Einheit', 'Aktueller Bestand'], z.map((x) => [sicher(x.name), nr(x.menge), sicher(x.einheit), x.bestand]));
export const inventurCsv = (z: { name: string; ort: string; soll: number; ist: number | null; einheit: string }[]) =>
  schreibe(['Artikel', 'Lagerplatz', 'Soll', 'Ist', 'Differenz', 'Einheit'], z.map((x) => [sicher(x.name), sicher(x.ort), nr(x.soll), x.ist === null ? 'nicht gezählt' : nr(x.ist), x.ist === null ? '' : nr(Math.round((x.ist - x.soll) * 1000) / 1000), sicher(x.einheit)]));

/** Excel speichert CSV oft nicht als UTF-8 – sonst wären Umlaute kaputt. */
export function dekodiere(b: ArrayBuffer): string {
  try { return new TextDecoder('utf-8', { fatal: true }).decode(b); } catch { return new TextDecoder('windows-1252').decode(b); }
}

export interface ImportZeile {
  nr: number; name: string; barcode: string | null; bestand?: number; einheit?: string; mindestbestand?: number; kategorie?: string;
  raum?: string; regal?: string; fach?: string; ablauf?: string | null; notiz?: string; fehler?: string;
}
type Feld = Exclude<keyof ImportZeile, 'nr' | 'fehler'>;
const SPALTEN: Record<Feld, string[]> = {
  name: ['name', 'artikel', 'artikelname', 'bezeichnung', 'produkt', 'titel'], barcode: ['barcode', 'ean', 'gtin', 'code', 'strichcode', 'upc'],
  bestand: ['bestand', 'menge', 'anzahl', 'lagerbestand', 'stock', 'quantity'], einheit: ['einheit', 'me', 'unit'],
  mindestbestand: ['mindestbestand', 'min', 'minimum', 'meldebestand'], kategorie: ['kategorie', 'gruppe', 'warengruppe', 'category'],
  raum: ['raum', 'lagerort', 'ort', 'lagerplatz', 'lager'], regal: ['regal'], fach: ['fach', 'platz'],
  ablauf: ['ablaufdatum', 'ablauf', 'mhd', 'haltbarbis', 'mindesthaltbarkeit'], notiz: ['notiz', 'bemerkung', 'kommentar', 'beschreibung'],
};
const kopf = (s: string) => s.toLowerCase().replace(/[^a-zäöüß]/g, '');

export function leseDatum(s: string): string | null {
  const de = /^(\d{1,2})[./](\d{1,2})[./](\d{2}|\d{4})$/.exec(s);
  const iso = /^(\d{4})-(\d{2})-(\d{2})/.exec(s);
  const [j, m, t] = de ? [de[3].length === 2 ? 2000 + Number(de[3]) : Number(de[3]), Number(de[2]), Number(de[1])] : iso ? [Number(iso[1]), Number(iso[2]), Number(iso[3])] : [0, 0, 0];
  const d = new Date(Date.UTC(j, m - 1, t));
  return j > 1900 && d.getUTCMonth() === m - 1 && d.getUTCDate() === t ? d.toISOString().slice(0, 10) : null;
}

export function leseCsv(inhalt: string): { zeilen: ImportZeile[]; spalten: Feld[] } {
  const { data } = Papa.parse<string[]>(inhalt.replace(/^\ufeff/, ''), { skipEmptyLines: 'greedy' });
  const [erste, ...rest] = data;
  const zuordnung = (erste ?? []).map((h) => (Object.keys(SPALTEN) as Feld[]).find((f) => SPALTEN[f].includes(kopf(h))));
  if (!zuordnung.includes('name')) throw new Error('In der ersten Zeile fehlt eine Spalte „Name“ (oder „Artikel“, „Bezeichnung“).');
  const spalten = [...new Set(zuordnung.filter((f) => f !== undefined))];
  const codes = new Set<string>();
  const zeilen = rest.map((r, i) => {
    const z: ImportZeile = { nr: i + 2, name: '', barcode: null };
    const maengel: string[] = [];
    zuordnung.forEach((f, k) => {
      if (!f || (r[k] ?? '').trim() === '') return;
      const w = klar(r[k].trim());
      if (f === 'bestand' || f === 'mindestbestand') {
        const n = leseZahl(w);
        if (Number.isNaN(n) || n < 0 || n > 1e9) maengel.push(`„${w}“ ist kein gültiger ${f === 'bestand' ? 'Bestand' : 'Mindestbestand'}`);
        else z[f] = n;
      } else if (f === 'ablauf') {
        z.ablauf = leseDatum(w);
        if (!z.ablauf) maengel.push(`„${w}“ ist kein Datum`);
      } else if (f === 'barcode') {
        if (/^\d+[.,]\d+E\+\d+$/i.test(w)) maengel.push('Barcode von Excel verstümmelt (Spalte als Text formatieren)');
        else z.barcode = normiere(w).slice(0, 200);
      } else z[f] = w.slice(0, { name: 200, einheit: 30, notiz: 2000 }[f as 'name'] ?? 60);
    });
    if (!z.name) maengel.push('Name fehlt');
    if (z.barcode) {
      if (codes.has(z.barcode)) maengel.push('Barcode kommt in der Datei doppelt vor');
      codes.add(z.barcode);
    }
    if (maengel.length) z.fehler = maengel.join(', ');
    return z;
  });
  return { zeilen, spalten };
}
