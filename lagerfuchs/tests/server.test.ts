// Prüft Datenbank, Zugriffsregeln und Echtzeit gegen ein laufendes Supabase.
// Lokal starten:  npx supabase start   danach:  npm run test:server
import { createClient, type SupabaseClient } from '@supabase/supabase-js';
import { beforeAll, expect, test } from 'vitest';

const URL_ = process.env.SUPABASE_URL ?? 'http://127.0.0.1:54321';
const KEY = process.env.SUPABASE_KEY ?? 'sb_publishable_ACJWlzQHlZjBrEguHvfOxg_3BJgxAaH';
const id = () => crypto.randomUUID();
const neuerClient = () => createClient(URL_, KEY, { auth: { persistSession: false } });

async function konto(name: string) {
  const c = neuerClient();
  const { data, error } = await c.auth.signUp({ email: `${name}-${id().slice(0, 8)}@test.de`, password: 'geheim1234' });
  if (error) throw error;
  return { c, uid: data.user!.id };
}
const rpc = async (c: SupabaseClient, f: string, args: object = {}) => {
  const { data, error } = await c.rpc(f, args);
  if (error) throw new Error(error.message);
  return data;
};
type U = Awaited<ReturnType<typeof konto>>;
let admin: U, mitarbeiter: U, gast: U, fremd: U, lager: string;
const ab = (u: U, ...ops: object[]) => rpc(u.c, 'abgleich', { p_lager: lager, p_ops: ops });
const artikel = async (start = 0, barcode: string | null = null) => {
  const a = id();
  await ab(admin, { typ: 'speichern', tabelle: 'artikel', neu: true, id: a, werte: { name: 'Schraube', barcode } });
  if (start) await ab(admin, { typ: 'buchen', id: id(), artikel_id: a, menge: start, art: 'anfang' });
  return a;
};
const bestand = async (a: string) => (await admin.c.from('artikel').select('bestand').eq('id', a).single()).data!.bestand;

beforeAll(async () => {
  [admin, mitarbeiter, gast, fremd] = await Promise.all(['admin', 'ma', 'gast', 'fremd'].map(konto));
  lager = await rpc(admin.c, 'lager_erstellen', { p_name: 'Testlager', p_mein_name: 'Anna' });
  for (const [u, rolle, name] of [[mitarbeiter, 'mitarbeiter', 'Ben'], [gast, 'ansehen', 'Gast']] as const) {
    const e = await rpc(admin.c, 'einladung_erstellen', { p_lager: lager, p_rolle: rolle, p_tage: 7, p_nutzungen: 1 });
    expect(await rpc(neuerClient(), 'einladung_ansehen', { p_token: e.token })).toEqual({ lager: 'Testlager', rolle });
    await rpc(u.c, 'einladung_annehmen', { p_token: e.token, p_mein_name: name });
    await expect(rpc(fremd.c, 'einladung_annehmen', { p_token: e.token, p_mein_name: 'x' })).rejects.toThrow('schon benutzt');
  }
});

test('Fremde und nicht Angemeldete sehen nichts', async () => {
  await artikel(1);
  for (const t of ['lager', 'mitglieder', 'einladungen', 'orte', 'kategorien', 'artikel', 'buchungen', 'einkauf', 'inventuren', 'zaehlungen']) {
    expect((await fremd.c.from(t).select('*')).data).toEqual([]);
    expect((await neuerClient().from(t).select('*')).error).toBeTruthy();
  }
  await expect(ab(fremd, {})).rejects.toThrow('Kein Zugriff');
});

test('Niemand kann Tabellen direkt beschreiben', async () => {
  const a = await artikel(5);
  expect((await admin.c.from('artikel').update({ bestand: 999 }).eq('id', a)).error).toBeTruthy();
  expect((await gast.c.from('mitglieder').update({ rolle: 'admin' }).eq('user_id', gast.uid)).error).toBeTruthy();
  expect((await admin.c.from('buchungen').delete().eq('artikel_id', a)).error).toBeTruthy();
  const [r] = await ab(admin, { typ: 'speichern', tabelle: 'artikel', id: a, werte: { bestand: 999, name: 'Neu' } });
  expect(r.zeile).toMatchObject({ bestand: 5, name: 'Neu' });
});

test('Rollen: ansehen darf nichts ändern, Mitarbeiter nicht löschen oder verwalten', async () => {
  const a = await artikel(5);
  await expect(ab(gast, { typ: 'buchen', id: id(), artikel_id: a, menge: 1, art: 'zugang' })).rejects.toThrow('nur ansehen');
  expect((await gast.c.from('artikel').select('id').eq('id', a)).data).toHaveLength(1);
  const r = await ab(mitarbeiter,
    { typ: 'buchen', id: id(), artikel_id: a, menge: 1, art: 'zugang' },
    { typ: 'speichern', tabelle: 'artikel', id: a, werte: { geloescht_am: new Date().toISOString() } });
  expect(r.map((x: { ok: boolean }) => x.ok)).toEqual([true, false]);
  for (const [f, args] of [
    ['mitglied_rolle', { p_lager: lager, p_user: mitarbeiter.uid, p_rolle: 'admin' }],
    ['mitglied_entfernen', { p_lager: lager, p_user: gast.uid }],
    ['einladung_erstellen', { p_lager: lager, p_rolle: 'admin', p_tage: 1, p_nutzungen: 1 }],
    ['lager_umbenennen', { p_lager: lager, p_name: 'x' }], ['lager_loeschen', { p_lager: lager }],
  ] as const) await expect(rpc(mitarbeiter.c, f, args)).rejects.toThrow('nur Admins');
  expect((await mitarbeiter.c.from('einladungen').select('*')).data).toEqual([]);
  await expect(rpc(admin.c, 'mitglied_rolle', { p_lager: lager, p_user: admin.uid, p_rolle: 'ansehen' })).rejects.toThrow('mindestens ein Admin');
});

test('Bestand nie unter null, doppelte Übertragung zählt nur einmal', async () => {
  const a = await artikel(5);
  const op = { typ: 'buchen', id: id(), artikel_id: a, menge: -3, art: 'abgang' };
  await ab(admin, op); await ab(admin, op);
  expect(await bestand(a)).toBe(2);
  const [r] = await ab(mitarbeiter, { ...op, id: id() });
  expect(r.buchung).toMatchObject({ menge: -2, angefragt: -3, bestand_danach: 0 });
  expect(await bestand(a)).toBe(0);
});

test('50 gleichzeitige Buchungen von zwei Geräten gehen nicht verloren', async () => {
  const a = await artikel(10);
  await Promise.all(Array.from({ length: 50 }, (_, i) => ab(i % 2 ? admin : mitarbeiter, { typ: 'buchen', id: id(), artikel_id: a, menge: 1, art: 'zugang' })));
  expect(await bestand(a)).toBe(60);
});

test('Rückgängig funktioniert genau einmal', async () => {
  const a = await artikel(5); const b = id();
  await ab(admin, { typ: 'buchen', id: b, artikel_id: a, menge: 4, art: 'zugang' });
  const s = id();
  await ab(admin, { typ: 'buchen', id: s, artikel_id: a, storno_von: b });
  await ab(mitarbeiter, { typ: 'buchen', id: id(), artikel_id: a, storno_von: b });
  expect(await bestand(a)).toBe(5);
  const [r] = await ab(admin, { typ: 'buchen', id: id(), artikel_id: a, storno_von: s });
  expect(r.ok).toBe(false);
});

test('Gleicher Barcode auf zwei Geräten wird zusammengeführt', async () => {
  const code = id(); const a = await artikel(2, code); const b = id();
  const [r] = await ab(mitarbeiter, { typ: 'speichern', tabelle: 'artikel', neu: true, id: b, werte: { name: 'Doppelt', barcode: code } });
  expect(r.id_neu).toBe(a);
});

test('Ein fehlerhafter Eintrag hält die übrigen nicht auf', async () => {
  const a = await artikel(1);
  const r = await ab(admin, { typ: 'buchen', id: id(), artikel_id: id(), menge: 1, art: 'zugang' }, { typ: 'quatsch' },
    { typ: 'speichern', tabelle: 'artikel', id: a, werte: { ort_id: id() } }, { typ: 'buchen', id: id(), artikel_id: a, menge: 1, art: 'zugang' });
  expect(r.map((x: { ok: boolean }) => x.ok)).toEqual([false, false, false, true]);
});

test('Inventur: Differenz wird gebucht, verspätete Zählung nachgetragen', async () => {
  const [a, b] = [await artikel(10), await artikel(10)]; const inv = id(); const jetzt = new Date().toISOString();
  await ab(mitarbeiter, { typ: 'speichern', tabelle: 'inventuren', neu: true, id: inv, werte: { name: 'Jahr' } },
    { typ: 'zaehlen', inventur_id: inv, artikel_id: a, soll: 10, ist: 7, gezaehlt_am: jetzt },
    { typ: 'buchen', id: id(), artikel_id: a, menge: 5, art: 'zugang' });
  await expect(rpc(mitarbeiter.c, 'inventur_abschliessen', { p_id: inv })).rejects.toThrow('Nur Admins');
  expect(await rpc(admin.c, 'inventur_abschliessen', { p_id: inv })).toBe(1);
  expect(await rpc(admin.c, 'inventur_abschliessen', { p_id: inv })).toBe(0);
  expect(await bestand(a)).toBe(12);
  const spaet = { typ: 'zaehlen', inventur_id: inv, artikel_id: b, soll: 10, ist: 9, gezaehlt_am: jetzt };
  await ab(mitarbeiter, spaet); await ab(mitarbeiter, spaet);
  expect(await bestand(b)).toBe(9);
});

test('Fotos: nur Mitglieder lesen, nur Berechtigte schreiben', async () => {
  const bild = new Blob([new Uint8Array(100)], { type: 'image/jpeg' }); const pfad = `${lager}/${id()}.jpg`;
  expect((await mitarbeiter.c.storage.from('fotos').upload(pfad, bild)).error).toBeNull();
  expect((await gast.c.storage.from('fotos').download(pfad)).data?.size).toBe(100);
  expect((await fremd.c.storage.from('fotos').download(pfad)).error).toBeTruthy();
  expect((await gast.c.storage.from('fotos').upload(`${lager}/x.jpg`, bild)).error).toBeTruthy();
  expect((await fremd.c.storage.from('fotos').upload(`${lager}/y.jpg`, bild)).error).toBeTruthy();
});

test('Echtzeit: Buchung kommt bei anderem Mitglied an, bei Fremden nicht', async () => {
  const a = await artikel(1); const fremdes: unknown[] = [];
  const kanal = (u: U, cb: (n: { id: string; bestand: number }) => void) => new Promise<void>((ok) => {
    u.c.channel('t').on('postgres_changes', { event: '*', schema: 'public', table: 'artikel', filter: `lager_id=eq.${lager}` }, (p) => cb(p.new as never))
      .subscribe((s) => { if (s === 'SUBSCRIBED') setTimeout(ok, 2500); });
  });
  let da!: (v: number) => void; const angekommen = new Promise<number>((r) => { da = r; });
  await Promise.all([kanal(gast, (n) => { if (n.id === a && n.bestand === 3) da(Number(n.bestand)); }), kanal(fremd, (n) => fremdes.push(n))]);
  await ab(admin, { typ: 'buchen', id: id(), artikel_id: a, menge: 2, art: 'zugang' });
  expect(await angekommen).toBe(3);
  expect(fremdes).toEqual([]);
}, 20000);

test('Konto löschen: blockiert als letzter Admin, entfernt sonst Konto und Namen', async () => {
  await expect(rpc(admin.c, 'konto_loeschen')).rejects.toThrow('ernenne zuerst');
  const u = await konto('weg'); const allein = await rpc(u.c, 'lager_erstellen', { p_name: 'Allein', p_mein_name: 'Weg' });
  const e = await rpc(admin.c, 'einladung_erstellen', { p_lager: lager, p_rolle: 'mitarbeiter', p_tage: 7, p_nutzungen: 1 });
  await rpc(u.c, 'einladung_annehmen', { p_token: e.token, p_mein_name: 'Weg' });
  const a = await artikel(1); const b = id();
  await ab(u, { typ: 'buchen', id: b, artikel_id: a, menge: 1, art: 'zugang' });
  expect((await rpc(u.c, 'konto_vorschau')).wird_geloescht[0].id).toBe(allein);
  await rpc(u.c, 'konto_loeschen');
  expect((await admin.c.from('buchungen').select('user_id,user_name').eq('id', b).single()).data).toEqual({ user_id: null, user_name: 'Gelöschtes Konto' });
  expect((await admin.c.from('mitglieder').select('*').eq('user_id', u.uid)).data).toEqual([]);
});
