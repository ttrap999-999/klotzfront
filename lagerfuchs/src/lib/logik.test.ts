import { describe, expect, test, vi } from 'vitest';
import { artikelCsv, dekodiere, leseCsv, leseDatum } from './csv';
import type { Artikel } from './db';
import { druckbar, BOEGEN, etikettenPdf } from './etiketten';
import { leseZahl, zustand } from './format';
import { leseCode, normiere, qrArtikel } from './scan';

vi.mock('./einstellungen', () => ({ einstellungen: () => ({}) }));
vi.mock('./supabase', () => ({ istApp: false }));

describe('Zahlen', () => {
  test.each([['1', 1], ['1,5', 1.5], ['1.5', 1.5], ['1.234,5', 1234.5], ['1.234.567', 1234567], ['0.125', 0.125], ['−3', -3], [' 12 ', 12], ['1 000', 1000]])('%s', (s, n) => expect(leseZahl(s)).toBe(n));
  test.each(['', 'abc', '1,2,3', '--1', '1e5'])('ungültig: %s', (s) => expect(leseZahl(s)).toBeNaN());
});
test('Mindestbestand', () => {
  expect(zustand({ bestand: 5, mindestbestand: 5 })).toBe('ok');
  expect(zustand({ bestand: 4, mindestbestand: 5 })).toBe('knapp');
  expect(zustand({ bestand: 0, mindestbestand: 5 })).toBe('leer');
  expect(zustand({ bestand: 0, mindestbestand: 0 })).toBe('ok');
});
describe('Codes', () => {
  const id = '3f2b8c1e-1111-4222-8333-abcdefabcdef';
  test('eigene Etiketten', () => expect(leseCode(qrArtikel(id))).toEqual({ art: 'artikel', id }));
  test('Handscanner mit US-Belegung am deutschen PC', () => expect(leseCode(`LFÖOÖ${id.replace(/-/g, 'ß')}`)).toEqual({ art: 'ort', id }));
  test('UPC und EAN sind derselbe Artikel', () => { expect(normiere('036000291452')).toBe('0036000291452'); expect(normiere('123456789012')).toBe('0123456789012'); expect(normiere('123456789013')).toBe('123456789013'); });
  test('leer', () => expect(leseCode('  ')).toBeNull());
});
describe('CSV', () => {
  const a = { id: 'a', name: '=SUMME(A1)', barcode: '0123', einheit: 'kg', bestand: 1.5, mindestbestand: 2, ablauf: '2027-03-01', notiz: 'Zeile 1\nmit ";"', ort_id: 'o', kategorie_id: 'k' } as Artikel;
  test('Export und Import ergeben wieder dasselbe', () => {
    const csv = artikelCsv([a], new Map([['o', { raum: 'Keller', regal: 'A', fach: '1' } as never]]), new Map([['k', { name: 'Öle' } as never]]));
    expect(csv).toContain("'=SUMME");
    expect(leseCsv(csv).zeilen[0]).toEqual({ nr: 2, name: a.name, barcode: '0123', bestand: 1.5, einheit: 'kg', mindestbestand: 2, kategorie: 'Öle', raum: 'Keller', regal: 'A', fach: '1', ablauf: '2027-03-01', notiz: a.notiz });
  });
  test('Komma-Trennung, andere Spaltennamen, Fehler', () => {
    const { zeilen } = leseCsv('Bezeichnung,EAN,Menge\nHammer,4006381333931,3\n,1,1\nZange,4006381333931,-2\nBohrer,"4,00638E+12",1');
    expect(zeilen[0]).toMatchObject({ name: 'Hammer', bestand: 3 });
    expect(zeilen.slice(1).every((z) => z.fehler)).toBe(true);
  });
  test('ohne Name-Spalte', () => expect(() => leseCsv('a;b\n1;2')).toThrow('Name'));
  test('Excel-Umlaute', () => expect(dekodiere(new Uint8Array([0x4d, 0xfc, 0x6c, 0x6c]).buffer)).toBe('Müll'));
  test('Datum', () => { expect(leseDatum('1.3.27')).toBe('2027-03-01'); expect(leseDatum('31.02.2027')).toBeNull(); });
});
test('Etiketten-PDF: Seitenzahl und Sonderzeichen', async () => {
  expect(druckbar('Łódź › Ä €')).toBe('Lódz / Ä ?');
  const e = Array.from({ length: 25 }, (_, i) => ({ code: qrArtikel(crypto.randomUUID()), titel: `Sehr langer Artikelname mit vielen Wörtern Nummer ${i}`, zeile: 'Keller / Regal A / Fach 3' }));
  for (const [b, seiten] of [[BOEGEN[0], 2], [BOEGEN[4], 25]] as const) {
    const pdf = await (await etikettenPdf(e, b)).text();
    expect(pdf.match(/\/Type \/Page\b(?!s)/g)).toHaveLength(seiten);
  }
});
