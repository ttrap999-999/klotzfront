// Spielt Offline-Arbeit und Abgleich mit einem nachgebauten Server durch.
import 'fake-indexeddb/auto';
import { beforeEach, expect, test, vi } from 'vitest';

const server = vi.hoisted(() => ({ antwort: null as unknown as (ops: never[]) => unknown, artikel: [] as object[] }));
vi.hoisted(() => {
  const g = globalThis as Record<string, unknown>;
  Object.assign(g, { window: g, addEventListener() {}, removeEventListener() {} });
  g.document = { addEventListener() {}, removeEventListener() {}, visibilityState: 'visible' };
  Object.defineProperty(globalThis, 'navigator', { value: { onLine: true }, configurable: true });
});
vi.mock('./supabase', () => {
  class ServerFehler extends Error { code = ''; status = 0; constructor(m: string, c = '', s = 0) { super(m); this.code = c; this.status = s; } }
  const abfrage = (t: string) => {
    const daten = () => ({ data: t === 'lager' ? [{ id: 'L', name: 'Lager', rev: 1 }] : t === 'mitglieder' ? [{ lager_id: 'L', user_id: 'U', rolle: 'admin', name: 'Anna' }] : t === 'artikel' ? server.artikel : [], error: null });
    const q: Record<string, unknown> = { then: (f: (x: unknown) => void) => Promise.resolve(daten()).then(f) };
    for (const k of ['select', 'eq', 'gt', 'order', 'limit', 'range']) q[k] = () => q;
    return q;
  };
  const kanal = { on: () => kanal, subscribe: () => kanal };
  return {
    istApp: false, ServerFehler, deutsch: (m: string) => m, text: String,
    rpc: async (_: string, a: { p_ops: never[] }) => { const r = server.antwort(a.p_ops); if (r instanceof Error) throw r; return r; },
    supabase: { auth: { getSession: async () => ({ data: { session: { user: { id: 'U' } } } }) }, from: abfrage, channel: () => kanal, removeChannel() {} },
  };
});
import { artikelMitCode, buche, speichere, storniere } from './aktionen';
import { anzeigeBestand, db, oeffneDb } from './db';
import { importiere } from './import';
import { ServerFehler } from './supabase';
import { abgleichen, starte, stoppe, uebernehmen } from './sync';

const offline = () => { server.antwort = () => new ServerFehler('Failed to fetch'); };
const grund = { lager_id: 'L', barcode: null, geloescht_am: null };
beforeEach(async () => {
  stoppe();
  oeffneDb('U');
  await Promise.all(db().tables.map((t) => t.clear()));
  await db().lager.put({ id: 'L', name: 'Lager', rolle: 'admin', rev: 1 });
  server.artikel = [];
  offline();
});
const warte = async () => { await new Promise((r) => setTimeout(r, 20)); await abgleichen(); };

test('Offline buchen: Bestand stimmt sofort, nie unter null, Rückgängig geht', async () => {
  const id = await speichere('L', 'artikel', { name: 'Schraube', barcode: '1' });
  const b = await buche(id, 5);
  await buche(id, -2);
  expect(await anzeigeBestand(id)).toBe(3);
  await expect(buche(id, -4)).rejects.toThrow('Nicht genug');
  await expect(storniere(b)).rejects.toThrow('nicht mehr genug');
  await storniere(await buche(id, 1));
  expect(await anzeigeBestand(id)).toBe(3);
  await expect(speichere('L', 'artikel', { name: 'X', barcode: '1' })).rejects.toThrow('hat schon');
});

test('Kein Netz: alles bleibt im Ausgang und kommt danach genau einmal an', async () => {
  starte('U', 'L');
  const id = await speichere('L', 'artikel', { name: 'Schraube' });
  await buche(id, 5);
  await warte();
  expect(await db().ausgang.count()).toBe(2);
  const empfangen: string[] = [];
  let bestand = 0;
  server.antwort = (ops) => (ops as { typ: string; id: string; menge: number }[]).map((o) => {
    empfangen.push(o.typ);
    const a = { ...grund, id, name: 'Schraube', bestand: (bestand += o.menge ?? 0), rev: empfangen.length + 1 };
    return o.typ === 'buchen' ? { ok: true, artikel: a, buchung: { ...o, menge: o.menge, angefragt: o.menge, bestand_danach: bestand, rev: 9, lager_id: 'L' } } : { ok: true, zeile: a };
  });
  await warte();
  expect(empfangen).toEqual(['speichern', 'buchen']);
  expect(await db().ausgang.count()).toBe(0);
  expect(await anzeigeBestand(id)).toBe(5);
});

test('Barcode gab es schon: Buchungen wandern zum vorhandenen Artikel', async () => {
  const id = await speichere('L', 'artikel', { name: 'Doppelt', barcode: '4711' });
  await buche(id, 3);
  let runde = 0;
  server.antwort = (ops) => (++runde === 1
    ? [{ ok: true, id_neu: 'ALT', zeile: { ...grund, id: 'ALT', name: 'Original', barcode: '4711', bestand: 10, rev: 5 } }, { ok: false, meldung: 'Artikel nicht gefunden' }]
    : (ops as { artikel_id: string; id: string }[]).map((o) => { expect(o.artikel_id).toBe('ALT'); return { ok: true, artikel: { ...grund, id: 'ALT', name: 'Original', barcode: '4711', bestand: 13, rev: 6 }, buchung: { ...o, angefragt: 3, menge: 3, rev: 7, lager_id: 'L' } }; }));
  starte('U', 'L');
  await warte();
  expect(await db().ausgang.count()).toBe(0);
  expect(await db().artikel.get(id)).toBeUndefined();
  expect((await artikelMitCode('L', '4711'))?.name).toBe('Original');
  expect(await anzeigeBestand('ALT')).toBe(13);
});

test('Abgelehnte Änderung geht nicht verloren, sondern wird angezeigt', async () => {
  const id = await speichere('L', 'artikel', { name: 'A' });
  server.antwort = () => new ServerFehler('Du darfst dieses Lager nur ansehen', '42501', 403);
  starte('U', 'L');
  await warte();
  const [w] = await db().ausgang.toArray();
  expect(w.fehler).toContain('nur ansehen');
  expect(await db().artikel.get(id)).toBeTruthy();
});

test('Serverstand überschreibt eigene wartende Änderungen nicht; ältere Stände werden ignoriert', async () => {
  await uebernehmen(db(), 'artikel', [{ ...grund, id: 'A', name: 'Alt', bestand: 1, rev: 5 }]);
  await speichere('L', 'artikel', { name: 'Meins' }, 'A');
  await uebernehmen(db(), 'artikel', [{ ...grund, id: 'A', name: 'Fremd', bestand: 2, rev: 6 }]);
  await uebernehmen(db(), 'artikel', [{ ...grund, id: 'A', name: 'Uralt', bestand: 9, rev: 3 }]);
  expect(await db().artikel.get('A')).toMatchObject({ name: 'Meins', bestand: 2 });
});

test('CSV-Import: legt an, aktualisiert, setzt Bestand; bricht bei Fehlern ganz ab', async () => {
  const z = (n: number, o: object) => ({ nr: n, name: '', barcode: null, ...o });
  expect(await importiere('L', [z(2, { name: 'A', barcode: '1', bestand: 5, raum: 'Keller', kategorie: 'K' }), z(3, { name: 'B', bestand: 2, raum: 'keller', kategorie: 'k' })], true)).toEqual({ neu: 2, geaendert: 0 });
  expect(await db().orte.count()).toBe(1);
  expect(await db().kategorien.count()).toBe(1);
  expect(await importiere('L', [z(2, { name: 'A neu', barcode: '1', bestand: 3 }), z(3, { name: 'b', bestand: 2 })], true)).toEqual({ neu: 0, geaendert: 2 });
  const a = (await artikelMitCode('L', '1'))!;
  expect(a.name).toBe('A neu');
  expect(await anzeigeBestand(a.id)).toBe(3);
  await db().lager.update('L', { rolle: 'ansehen' });
  await expect(importiere('L', [z(2, { name: 'C' })], true)).rejects.toThrow('nur ansehen');
  expect(await db().artikel.count()).toBe(2);
});
