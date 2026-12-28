/**
 * Nur für die Vorschau (`npm run build:demo`): ein kleiner Ersatz für Supabase, der im Browser läuft.
 * Er verhält sich wie die Funktionen in supabase/migrations, damit die App selbst unverändert bleibt.
 */
import { beispiel } from './beispiel';

export type Zeile = Record<string, any>;
const TABELLEN = ['lager', 'mitglieder', 'einladungen', 'orte', 'kategorien', 'artikel', 'buchungen', 'einkauf', 'inventuren', 'zaehlungen'] as const;
type Tabelle = (typeof TABELLEN)[number];
export type Stand = Record<Tabelle, Zeile[]> & { rev: number };
export const ICH = '00000000-0000-4000-8000-000000000001';
const EMAIL = 'demo@lagerfuchs.example';
const MERK = 'lf-demo-stand'; // auch in teile.tsx
const WEG = 'lf-demo-abgemeldet'; // auch in teile.tsx

const lade = (): Stand | null => { try { return JSON.parse(localStorage.getItem(MERK) ?? 'null') as Stand | null; } catch { return null; } };
const vorhanden = lade();
/** Frische Beispieldaten: dann muss auch die lokale Datenbank der App leer beginnen. */
export const neuBegonnen = !vorhanden;
const s: Stand = vorhanden ?? beispiel(ICH, EMAIL);
const fotos = new Map<string, Blob>();
let angemeldet = localStorage.getItem(WEG) !== '1';

const merke = () => { try { localStorage.setItem(MERK, JSON.stringify(s)); } catch { /* Speicher voll oder gesperrt: gilt nur bis zum Schließen */ } };
if (!vorhanden) merke();

const jetzt = () => new Date().toISOString();
const id = () => crypto.randomUUID?.() ?? '10000000-1000-4000-8000-100000000000'.replace(/[018]/g, (c) => (Number(c) ^ (crypto.getRandomValues(new Uint8Array(1))[0] & (15 >> (Number(c) / 4)))).toString(16));
const kopie = <T>(x: T): T => JSON.parse(JSON.stringify(x)) as T;
const runde = (n: number) => Math.round(n * 1000) / 1000;
const klein = (x: unknown) => String(x ?? '').toLowerCase();

class Fehler extends Error { constructor(m: string, public code = '22023') { super(m); } }
const wirf = (m: string, code?: string): never => { throw new Fehler(m, code); };

// ---------- Echtzeit ----------
interface Zuhoerer { tabelle: string; filter: string; tun: (p: { eventType: string; new: Zeile }) => void }
const kanaele = new Set<{ hoerer: Zuhoerer[] }>();
function geaendert(t: Tabelle, z: Zeile) {
  z.rev = ++s.rev;
  const p = { eventType: 'UPDATE', new: kopie(z) };
  setTimeout(() => kanaele.forEach((k) => k.hoerer.forEach((h) => { const [f, w] = h.filter.split('=eq.'); if (h.tabelle === t && String(z[f]) === w) h.tun(p); })), 20);
  return z;
}

// ---------- Rechte ----------
const mitglied = (lager: string) => s.mitglieder.find((m) => m.lager_id === lager && m.user_id === ICH);
const nurAdmin = (lager: string) => { if (mitglied(lager)?.rolle !== 'admin') wirf('Das dürfen nur Admins', '42501'); };
const letzterAdmin = (lager: string, user: string) => { if (!s.mitglieder.some((m) => m.lager_id === lager && m.rolle === 'admin' && m.user_id !== user)) wirf('Es muss mindestens ein Admin übrig bleiben'); };
const finde = (t: Tabelle, lager: string, i: string) => s[t].find((z) => z.id === i && z.lager_id === lager);
const wecke = (lager: string) => { const l = s.lager.find((x) => x.id === lager); if (l) geaendert('lager', l); };

// ---------- Änderungen ----------
function buchen(lager: string, op: Zeile, name: string) {
  const a = finde('artikel', lager, op.artikel_id) ?? wirf('Artikel nicht gefunden', 'P0002');
  const schon = s.buchungen.find((b) => b.id === op.id);
  if (schon) return { artikel: a, buchung: schon };
  let menge = Number(op.menge);
  let art = op.art as string;
  if (op.storno_von) {
    const o = s.buchungen.find((b) => b.id === op.storno_von && b.artikel_id === a.id) ?? wirf('Buchung nicht gefunden', 'P0002');
    if (o.art === 'storno') wirf('Ein Storno kann nicht rückgängig gemacht werden');
    const b = s.buchungen.find((x) => x.storno_von === op.storno_von);
    if (b) return { artikel: a, buchung: b };
    menge = -o.menge;
    art = 'storno';
  } else if (!menge) wirf('Menge fehlt');
  const neu = Math.max(0, runde(a.bestand + menge));
  const b: Zeile = {
    id: op.id, lager_id: lager, artikel_id: a.id, menge: runde(neu - a.bestand), angefragt: menge, bestand_danach: neu, art, notiz: op.notiz ?? '',
    user_id: ICH, user_name: name, zeitpunkt: op.zeitpunkt ?? jetzt(), gebucht_am: jetzt(), storno_von: op.storno_von ?? null,
  };
  s.buchungen.push(b);
  a.bestand = neu;
  return { artikel: geaendert('artikel', a), buchung: geaendert('buchungen', b) };
}

const LEER: Record<string, Zeile> = {
  artikel: { barcode: null, einheit: 'Stück', kategorie_id: null, ort_id: null, mindestbestand: 0, ablauf: null, foto: null, notiz: '', geloescht_am: null },
  orte: { regal: '', fach: '', geloescht_am: null }, kategorien: { geloescht_am: null },
  einkauf: { menge: 1, einheit: 'Stück', erledigt: false, geloescht_am: null }, inventuren: { raum: '', geloescht_am: null },
};
const gleich: Record<string, (a: Zeile, b: Zeile) => boolean> = {
  artikel: (a, b) => !!a.barcode && a.barcode === b.barcode,
  orte: (a, b) => klein(a.raum) === klein(b.raum) && klein(a.regal) === klein(b.regal) && klein(a.fach) === klein(b.fach),
  kategorien: (a, b) => klein(a.name) === klein(b.name),
};
function speichern(lager: string, rolle: string, op: Zeile) {
  const t = op.tabelle as Tabelle;
  const w = op.werte as Zeile;
  if (!LEER[t]) wirf('Unbekannte Tabelle');
  if ('geloescht_am' in w && t !== 'einkauf' && rolle !== 'admin') wirf('Nur Admins dürfen löschen', '42501');
  const da = finde(t, lager, op.id);
  const doppelt = (z: Zeile) => (z.geloescht_am ? undefined : s[t].find((x) => x.id !== z.id && x.lager_id === lager && !x.geloescht_am && gleich[t]?.(x, z)));
  if (op.neu) {
    if (da) return { zeile: da };
    const z: Zeile = { ...LEER[t], ...w, id: op.id, lager_id: lager };
    if (t === 'artikel') Object.assign(z, { bestand: 0, erstellt_am: jetzt() });
    if (t === 'inventuren') Object.assign(z, { status: 'offen', gestartet_am: w.gestartet_am ?? jetzt(), abgeschlossen_am: null });
    const alt = doppelt(z);
    if (alt) return { zeile: alt, id_neu: alt.id };
    s[t].push(z);
    return { zeile: geaendert(t, z) };
  }
  if (!da) return wirf('Eintrag nicht gefunden', 'P0002');
  const fest = ['id', 'lager_id', 'rev', 'bestand', 'erstellt_am', 'status', 'abgeschlossen_am', 'gestartet_am'];
  const neu = Object.fromEntries(Object.entries(w).filter(([k]) => !fest.includes(k)));
  if (doppelt({ ...da, ...neu })) wirf(`duplicate key ${t === 'artikel' ? 'barcode' : ''}`, '23505');
  Object.assign(da, neu);
  const verweis = { orte: 'ort_id', kategorien: 'kategorie_id' }[t as string];
  if (da.geloescht_am && verweis) for (const a of s.artikel) if (a[verweis] === da.id) { a[verweis] = null; geaendert('artikel', a); }
  return { zeile: geaendert(t, da) };
}

function zaehlen(lager: string, op: Zeile, name: string) {
  const i = finde('inventuren', lager, op.inventur_id) ?? wirf('Inventur nicht gefunden', 'P0002');
  let z = s.zaehlungen.find((x) => x.inventur_id === i.id && x.artikel_id === op.artikel_id);
  const werte = { soll: op.soll, ist: op.ist, gezaehlt_am: op.gezaehlt_am, user_name: name };
  let mehr = {};
  if (!z) {
    z = { inventur_id: i.id, artikel_id: op.artikel_id, lager_id: lager, ...werte };
    s.zaehlungen.push(z);
    if (i.status !== 'offen' && op.ist !== op.soll) mehr = buchen(lager, { id: id(), artikel_id: op.artikel_id, menge: runde(op.ist - op.soll), art: 'inventur', notiz: `Nachgezählt: ${i.name}` }, name);
  } else if (i.status === 'offen' && op.gezaehlt_am >= z.gezaehlt_am) Object.assign(z, werte);
  return { ...mehr, zaehlung: geaendert('zaehlungen', z) };
}

const loescheLager = (l: string) => { for (const t of TABELLEN) s[t] = s[t].filter((z) => (t === 'lager' ? z.id : z.lager_id) !== l); };

const funktionen: Record<string, (p: Zeile) => unknown> = {
  abgleich: ({ p_lager, p_ops }) => {
    const m = mitglied(p_lager) ?? wirf('Kein Zugriff auf dieses Lager', '42501');
    if (m.rolle === 'ansehen') wirf('Du darfst dieses Lager nur ansehen', '42501');
    return (p_ops as Zeile[]).map((op) => {
      try {
        const r = op.typ === 'buchen' ? buchen(p_lager, op, m.name) : op.typ === 'speichern' ? speichern(p_lager, m.rolle, op) : zaehlen(p_lager, op, m.name);
        return { ok: true, ...r };
      } catch (e) { return { ok: false, code: (e as Fehler).code, meldung: (e as Error).message }; }
    });
  },
  inventur_abschliessen: ({ p_id }) => {
    const i = s.inventuren.find((x) => x.id === p_id) ?? wirf('Inventur nicht gefunden', 'P0002');
    nurAdmin(i.lager_id);
    if (i.status === 'abgeschlossen') return 0;
    const z = s.zaehlungen.filter((x) => x.inventur_id === p_id && x.ist !== x.soll);
    for (const x of z) buchen(i.lager_id, { id: id(), artikel_id: x.artikel_id, menge: runde(x.ist - x.soll), art: 'inventur', notiz: i.name }, mitglied(i.lager_id)!.name);
    Object.assign(i, { status: 'abgeschlossen', abgeschlossen_am: jetzt() });
    geaendert('inventuren', i);
    return z.length;
  },
  lager_erstellen: ({ p_name, p_mein_name }) => {
    const l = geaendert('lager', { id: id(), name: String(p_name).trim(), erstellt_am: jetzt() });
    s.lager.push(l);
    s.mitglieder.push({ lager_id: l.id, user_id: ICH, rolle: 'admin', name: String(p_mein_name).trim(), email: EMAIL, seit: jetzt() });
    return l.id;
  },
  lager_umbenennen: ({ p_lager, p_name }) => { nurAdmin(p_lager); const l = s.lager.find((x) => x.id === p_lager)!; l.name = String(p_name).trim(); wecke(p_lager); },
  lager_loeschen: ({ p_lager }) => { nurAdmin(p_lager); loescheLager(p_lager); },
  einladung_erstellen: ({ p_lager, p_rolle, p_tage, p_nutzungen }) => {
    nurAdmin(p_lager);
    const e = { id: id(), lager_id: p_lager, token: (id() + id()).replace(/-/g, ''), rolle: p_rolle, laeuft_ab: new Date(Date.now() + p_tage * 86400000).toISOString(), max_nutzungen: p_nutzungen, genutzt: 0, erstellt_am: jetzt() };
    s.einladungen.push(e);
    return e;
  },
  einladung_loeschen: ({ p_id }) => { s.einladungen = s.einladungen.filter((e) => e.id !== p_id); },
  mitglied_rolle: ({ p_lager, p_user, p_rolle }) => {
    nurAdmin(p_lager);
    if (p_rolle !== 'admin') letzterAdmin(p_lager, p_user);
    s.mitglieder.find((m) => m.lager_id === p_lager && m.user_id === p_user)!.rolle = p_rolle;
    wecke(p_lager);
  },
  mitglied_entfernen: ({ p_lager, p_user }) => {
    if (p_user !== ICH) nurAdmin(p_lager);
    letzterAdmin(p_lager, p_user);
    s.mitglieder = s.mitglieder.filter((m) => m.lager_id !== p_lager || m.user_id !== p_user);
    wecke(p_lager);
  },
  mein_name: ({ p_name }) => { for (const m of s.mitglieder) if (m.user_id === ICH) { m.name = String(p_name).trim(); wecke(m.lager_id); } },
  konto_vorschau: () => {
    const meine = s.mitglieder.filter((m) => m.user_id === ICH).map((m) => ({ m, l: s.lager.find((l) => l.id === m.lager_id)!, andere: s.mitglieder.filter((x) => x.lager_id === m.lager_id && x.user_id !== ICH) }));
    const kurz = (x: (typeof meine)[number]) => ({ id: x.l.id, name: x.l.name });
    return {
      wird_geloescht: meine.filter((x) => !x.andere.length).map(kurz),
      blockiert: meine.filter((x) => x.andere.length && x.m.rolle === 'admin' && !x.andere.some((y) => y.rolle === 'admin')).map(kurz),
    };
  },
  konto_loeschen: () => { setTimeout(() => localStorage.removeItem(MERK), 0); },
};

// ---------- Die Teile des Supabase-Clients, die die App benutzt ----------
function abfrage(t: Tabelle) {
  const filter: ((z: Zeile) => boolean)[] = [];
  const sortierung: [string, boolean][] = [];
  let von = 0;
  let bis = 1000;
  let einzeln = false;
  const zeilen = () => {
    const meine = new Set(s.mitglieder.filter((m) => m.user_id === ICH).map((m) => m.lager_id));
    const r = s[t].filter((z) => meine.has(t === 'lager' ? z.id : z.lager_id) && filter.every((f) => f(z)));
    r.sort((a, b) => { for (const [f, auf] of sortierung) if (a[f] !== b[f]) return (a[f] < b[f] ? -1 : 1) * (auf ? 1 : -1); return 0; });
    return kopie(r.slice(von, bis));
  };
  const q = {
    select: () => q,
    eq: (f: string, w: unknown) => { filter.push((z) => z[f] === w); return q; },
    gt: (f: string, w: any) => { filter.push((z) => z[f] > w); return q; },
    lt: (f: string, w: any) => { filter.push((z) => z[f] < w); return q; },
    order: (f: string, o?: { ascending?: boolean }) => { sortierung.push([f, o?.ascending !== false]); return q; },
    limit: (n: number) => { bis = von + n; return q; },
    range: (a: number, b: number) => { von = a; bis = b + 1; return q; },
    maybeSingle: () => { einzeln = true; return q; },
    then: (ok: (r: unknown) => unknown, nein?: (e: unknown) => unknown) => Promise.resolve().then(() => { const r = zeilen(); return { data: einzeln ? (r[0] ?? null) : r, error: null }; }).then(ok, nein),
  };
  return q;
}

const sitzung = () => (angemeldet ? { user: { id: ICH, email: EMAIL, user_metadata: { name: 'Demo' } } } : null);
const gehtNicht = async () => ({ data: null, error: { message: 'Das geht in der Vorschau nicht.' } });

export const createClient = () => ({
  auth: {
    getSession: async () => ({ data: { session: sitzung() }, error: null }),
    onAuthStateChange: () => ({ data: { subscription: { unsubscribe() {} } } }),
    signOut: async () => { angemeldet = false; try { localStorage.setItem(WEG, '1'); } catch { /* egal */ } return { error: null }; },
    signInWithPassword: gehtNicht, signUp: gehtNicht, updateUser: gehtNicht, resetPasswordForEmail: gehtNicht,
  },
  from: abfrage,
  rpc: async (name: string, p: Zeile) => {
    try {
      const data = kopie((funktionen[name] ?? (() => wirf('Das geht in der Vorschau nicht.')))(p) ?? null);
      merke();
      return { data, error: null, status: 200 };
    } catch (e) { return { data: null, error: { message: (e as Error).message, code: (e as Fehler).code }, status: 400 }; }
  },
  storage: {
    from: () => ({
      download: async (p: string) => ({ data: fotos.get(p) ?? null, error: null }),
      upload: async (p: string, b: Blob) => { fotos.set(p, b); return { data: { path: p }, error: null }; },
      remove: async (l: string[]) => ({ data: l.filter((p) => fotos.delete(p)).map((name) => ({ name })), error: null }),
      list: async (l: string) => ({ data: [...fotos.keys()].filter((p) => p.startsWith(`${l}/`)).map((p) => ({ name: p.slice(l.length + 1) })), error: null }),
    }),
  },
  channel: () => {
    const k = {
      hoerer: [] as Zuhoerer[],
      on: (_: string, f: { table: string; filter: string }, tun: Zuhoerer['tun']) => { k.hoerer.push({ tabelle: f.table, filter: f.filter, tun }); return k; },
      subscribe: (cb: (st: string) => void) => { kanaele.add(k); setTimeout(() => cb('SUBSCRIBED'), 0); return k; },
    };
    return k;
  },
  removeChannel: async (k: { hoerer: Zuhoerer[] }) => { kanaele.delete(k); },
});
