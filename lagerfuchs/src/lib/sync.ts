import { App } from '@capacitor/app';
import type { PluginListenerHandle } from '@capacitor/core';
import type { RealtimeChannel } from '@supabase/supabase-js';
import { useSyncExternalStore } from 'react';
import { type Artikel, type Buchung, type Lager, type LagerDb, type Mitglied, type Op, type SyncTabelle, SYNC_TABELLEN, type Wartend, type Zaehlung, db } from './db';
import { melde } from './meldung';
import { ServerFehler, deutsch, istApp, rpc, supabase, text } from './supabase';

/** Vorübergehendes Problem (kein Netz, Server kurz weg): später erneut versuchen, nichts verwerfen. */
class Spaeter extends Error {}

// ---------- Status für die Anzeige ----------
export interface SyncStatus { verbunden: boolean; laeuft: boolean; bereit: boolean; letzter: number | null; hinweis: string }
let status: SyncStatus = { verbunden: navigator.onLine, laeuft: false, bereit: false, letzter: null, hinweis: '' };
const hoerer = new Set<() => void>();
function setze(s: Partial<SyncStatus>) { status = { ...status, ...s }; hoerer.forEach((h) => h()); }
export const useSyncStatus = () => useSyncExternalStore((h) => { hoerer.add(h); return () => { hoerer.delete(h); }; }, () => status);

// ---------- Immer nur ein Abgleich gleichzeitig ----------
let kette: Promise<unknown> = Promise.resolve();
function exklusiv<T>(f: () => Promise<T>): Promise<T> {
  const p = kette.then(f, f);
  kette = p.catch(() => {});
  return p;
}

const ZAHLEN = ['bestand', 'mindestbestand', 'menge', 'angefragt', 'bestand_danach', 'soll', 'ist', 'rev'];
const zeile = (r: Record<string, unknown>) => {
  for (const z of ZAHLEN) if (r[z] != null) r[z] = Number(r[z]);
  return r;
};
const schluessel = (t: SyncTabelle, r: Record<string, unknown>) => (t === 'zaehlungen' ? [r.inventur_id, r.artikel_id] : r.id) as string;
// Dexie-Tabellen haben je eigene Typen; für den Abgleich werden sie einheitlich behandelt.
const tab = (d: LagerDb, t: SyncTabelle) => d.table<Record<string, unknown>, string>(t);

/** Serverzeilen lokal übernehmen. Eigene, noch nicht übertragene Änderungen bleiben sichtbar. */
export async function uebernehmen(d: LagerDb, t: SyncTabelle, zeilen: Record<string, unknown>[], erzwingen = false, offen?: Wartend[]) {
  if (!zeilen.length) return;
  await d.transaction('rw', tab(d, t), d.ausgang, async () => {
    const wartend = (offen ?? (await d.ausgang.toArray())).filter((w) => !w.fehler);
    const alt = await tab(d, t).bulkGet(zeilen.map((r) => schluessel(t, r)));
    const neu = zeilen.map(zeile).filter((r, i) => erzwingen || !alt[i] || Number(r.rev) >= Number(alt[i].rev));
    for (const r of neu)
      for (const { op } of wartend) {
        if (op.typ === 'speichern' && op.tabelle === t && op.id === r.id && !op.neu) Object.assign(r, op.werte);
        if (op.typ === 'foto' && t === 'artikel' && op.artikel_id === r.id) r.foto = op.pfad;
        if (op.typ === 'zaehlen' && t === 'zaehlungen' && op.inventur_id === r.inventur_id && op.artikel_id === r.artikel_id) Object.assign(r, { soll: op.soll, ist: op.ist, gezaehlt_am: op.gezaehlt_am });
      }
    await tab(d, t).bulkPut(neu);
  });
}

// ---------- Senden ----------
interface Antwort { ok: boolean; code?: string; meldung?: string; id_neu?: string; zeile?: Record<string, unknown>; artikel?: Artikel; buchung?: Buchung; zaehlung?: Zaehlung }

async function sende(lager_id: string, ops: Op[]): Promise<Antwort[]> {
  try {
    return await rpc<Antwort[]>('abgleich', { p_lager: lager_id, p_ops: ops });
  } catch (e) {
    const f = e as ServerFehler;
    const spaeter = !f.status || f.status >= 500 || [401, 404, 408, 429].includes(f.status) || ['40001', '40P01', '55P03', '57014'].includes(f.code);
    if (spaeter) throw new Spaeter(f.message);
    return ops.map(() => ({ ok: false, code: f.code, meldung: f.message }));
  }
}

const VERWEIS = { artikel: 'artikel_id', orte: 'ort_id', kategorien: 'kategorie_id' } as const;

/** Gab es den Eintrag schon (z. B. gleicher Barcode auf anderem Gerät), alles Weitere auf ihn umlenken. */
async function umlenken(d: LagerDb, t: keyof typeof VERWEIS, von: string, nach: string) {
  const feld = VERWEIS[t];
  await tab(d, t).delete(von);
  await d.ausgang.toCollection().modify((w) => {
    const op = w.op as Record<string, unknown> & { werte?: Record<string, unknown> };
    if (op[feld] === von) op[feld] = nach;
    if (op.typ === 'speichern' && op.tabelle === t && op.id === von) op.id = nach;
    if (op.werte?.[feld] === von) op.werte[feld] = nach;
  });
  if (t === 'artikel') {
    await d.buchungen.toCollection().filter((b) => b.artikel_id === von).modify({ artikel_id: nach });
    for (const z of await d.zaehlungen.filter((x) => x.artikel_id === von).toArray()) {
      await d.zaehlungen.delete([z.inventur_id, von]);
      await d.zaehlungen.put({ ...z, artikel_id: nach });
    }
  } else await d.artikel.toCollection().filter((a) => a[feld as 'ort_id'] === von).modify({ [feld]: nach });
}

async function verbuche(d: LagerDb, stapel: Wartend[], antworten: Antwort[]) {
  const zeilen: Partial<Record<SyncTabelle, Record<string, unknown>[]>> = {};
  const nimm = (t: SyncTabelle, r?: object) => { if (r) (zeilen[t] ??= []).push(r as Record<string, unknown>); };
  const fertig: number[] = [];
  let umgelenkt = false;
  let fehler = 0;
  await d.transaction('rw', [d.ausgang, ...SYNC_TABELLEN.map((t) => d.table(t))], async () => {
    for (const [i, w] of stapel.entries()) {
      const { op } = w;
      const a = antworten[i];
      if (!a.ok) {
        // Nach einer Zusammenführung kannte der Server die alte Kennung nicht – mit der neuen gleich noch einmal senden.
        if (umgelenkt) continue;
        await d.ausgang.update(w.seq, { fehler: deutsch(a.meldung ?? 'Unbekannter Fehler') });
        fehler++;
        continue;
      }
      fertig.push(w.seq);
      if (op.typ === 'speichern') {
        if (a.id_neu) {
          umgelenkt = true;
          await umlenken(d, op.tabelle as keyof typeof VERWEIS, op.id, a.id_neu);
          if (op.tabelle === 'artikel') melde(`„${String(op.werte.name)}“ gab es schon – beide wurden zusammengeführt.`, 'warnung');
        }
        nimm(op.tabelle, a.zeile);
      }
      if (op.typ === 'buchen' && a.buchung) {
        if (a.buchung.id !== op.id) await d.buchungen.delete(op.id); // war schon storniert
        if (a.buchung.menge !== a.buchung.angefragt) melde(`${a.artikel?.name}: Inzwischen war weniger da. Bestand ist jetzt ${a.buchung.bestand_danach} – bitte nachzählen.`, 'warnung');
      }
      nimm('artikel', a.artikel);
      nimm('buchungen', a.buchung);
      nimm('zaehlungen', a.zaehlung);
    }
    await d.ausgang.bulkDelete(fertig);
    const offen = await d.ausgang.toArray();
    for (const t of SYNC_TABELLEN) await uebernehmen(d, t, zeilen[t] ?? [], false, offen);
  });
  if (fehler) melde('Eine Änderung konnte nicht übertragen werden. Siehe „Mehr“ › „Abgleich“.', 'fehler');
}

async function sendeAlles(d: LagerDb) {
  for (;;) {
    const erste = await d.ausgang.orderBy('seq').filter((w) => !w.fehler && w.op.typ !== 'foto').first();
    if (!erste) break;
    const stapel = await d.ausgang.orderBy('seq').filter((w) => !w.fehler && w.op.typ !== 'foto' && w.lager_id === erste.lager_id).limit(400).toArray();
    await verbuche(d, stapel, await sende(stapel[0].lager_id, stapel.map((w) => w.op)));
  }
  for (const w of await d.ausgang.orderBy('seq').toArray()) {
    if (w.fehler || w.op.typ !== 'foto') continue;
    const op = w.op;
    const f = await d.fotos.get(op.pfad);
    if (f) {
      const { error } = await supabase.storage.from('fotos').upload(op.pfad, new Blob([f.daten], { type: f.typ }), { upsert: true, contentType: f.typ });
      if (error) {
        const code = Number((error as { statusCode?: string; status?: number }).status ?? (error as { statusCode?: string }).statusCode ?? 0);
        if (!code || code >= 500 || code === 401 || code === 429) throw new Spaeter(error.message);
        await d.ausgang.update(w.seq, { fehler: `Foto: ${deutsch(error.message)}` });
        continue;
      }
      const [a] = await sende(w.lager_id, [{ typ: 'speichern', tabelle: 'artikel', id: op.artikel_id, werte: { foto: op.pfad } }]);
      if (!a.ok) { await d.ausgang.update(w.seq, { fehler: deutsch(a.meldung ?? '') }); continue; }
      await d.ausgang.delete(w.seq);
      if (a.zeile) await uebernehmen(d, 'artikel', [a.zeile]);
      if (op.alt) await supabase.storage.from('fotos').remove([op.alt]).catch(() => {});
    } else await d.ausgang.delete(w.seq);
  }
}

// ---------- Holen ----------
const SEITE = 1000;
const UEBERLAPPUNG = 1000; // fängt gleichzeitig laufende Buchungen auf dem Server ab
const VERLAUF_LOKAL = 5000;

function pruefe<T>(r: { data: T | null; error: { message: string } | null }): T {
  if (r.error) throw new Spaeter(r.error.message);
  return r.data as T;
}

async function holeLager(d: LagerDb, userId: string) {
  const [l, m] = await Promise.all([supabase.from('lager').select('id,name,rev'), supabase.from('mitglieder').select('*')]);
  const lager = pruefe(l) as Omit<Lager, 'rolle'>[];
  const mitglieder = pruefe(m) as Mitglied[];
  const ids = new Set(lager.map((x) => x.id));
  const weg = (await d.lager.toArray()).filter((x) => !ids.has(x.id));
  await d.transaction('rw', d.tables, async () => {
    for (const w of weg) {
      for (const t of SYNC_TABELLEN) await d.table(t).where('lager_id').equals(w.id).delete();
      await d.stand.where('id').startsWith(`${w.id}:`).delete();
      await d.fotos.where('pfad').startsWith(`${w.id}/`).delete();
    }
    await d.lager.clear();
    await d.lager.bulkPut(lager.map((x) => ({ ...x, rolle: mitglieder.find((y) => y.lager_id === x.id && y.user_id === userId)?.rolle ?? 'ansehen' })));
    await d.mitglieder.clear();
    await d.mitglieder.bulkPut(mitglieder);
  });
  for (const w of weg) melde(`Du hast keinen Zugriff mehr auf „${w.name}“.`, 'warnung');
  return ids;
}

async function holeTabelle(d: LagerDb, lager: string, t: SyncTabelle) {
  const key = `${lager}:${t}`;
  let ab = (await d.stand.get(key))?.rev;
  if (ab === undefined && t === 'buchungen') {
    // Erster Abruf: nur die neuesten Buchungen, Älteres auf Knopfdruck
    const max = pruefe(await supabase.from(t).select('rev').eq('lager_id', lager).order('rev', { ascending: false }).limit(1)) as { rev: number }[];
    for (let i = 0; i < VERLAUF_LOKAL; i += SEITE) {
      const z = pruefe(await supabase.from(t).select('*').eq('lager_id', lager).order('zeitpunkt', { ascending: false }).order('id').range(i, i + SEITE - 1));
      await uebernehmen(d, t, z);
      if (z.length < SEITE) break;
    }
    await d.stand.put({ id: key, rev: Number(max[0]?.rev ?? 0) });
    return;
  }
  ab = Math.max(0, (ab ?? 0) - UEBERLAPPUNG);
  for (;;) {
    const z: Record<string, unknown>[] = pruefe(await supabase.from(t).select('*').eq('lager_id', lager).gt('rev', ab).order('rev').limit(SEITE));
    await uebernehmen(d, t, z);
    if (z.length) ab = Number(z[z.length - 1].rev);
    const bisher = (await d.stand.get(key))?.rev ?? 0;
    await d.stand.put({ id: key, rev: Math.max(bisher, ab) });
    if (z.length < SEITE) break;
  }
}

/** Ältere Buchungen nachladen (nur online). Liefert die Anzahl. */
export async function holeAeltere(lager: string, artikel?: string) {
  const d = db();
  const aelteste = artikel
    ? await d.buchungen.where('[artikel_id+zeitpunkt]').between([artikel, ''], [artikel, '\uffff']).first()
    : await d.buchungen.where('[lager_id+zeitpunkt]').between([lager, ''], [lager, '\uffff']).first();
  let q = supabase.from('buchungen').select('*').eq('lager_id', lager).order('zeitpunkt', { ascending: false }).limit(500);
  if (artikel) q = q.eq('artikel_id', artikel);
  if (aelteste) q = q.lt('zeitpunkt', aelteste.zeitpunkt);
  const z = pruefe(await q);
  await uebernehmen(d, 'buchungen', z);
  return z.length;
}

// ---------- Ablauf ----------
let sitzung: { userId: string; lager: string | null } | null = null;
let kanal: RealtimeChannel | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;
let wartezeit = 3000;
let geplant: Promise<void> | null = null;

async function durchlauf() {
  const s = sitzung;
  if (!s) return;
  if (!navigator.onLine) { setze({ verbunden: false }); return; }
  setze({ laeuft: true });
  try {
    const { data } = await supabase.auth.getSession();
    if (data.session?.user.id !== s.userId) throw new Spaeter('Anmeldung wird erneuert');
    const d = db();
    const alles = async () => {
      await sendeAlles(d);
      const ids = await holeLager(d, s.userId);
      if (s.lager && ids.has(s.lager)) await Promise.all(SYNC_TABELLEN.map((t) => holeTabelle(d, s.lager!, t)));
    };
    // Mehrere offene Tabs teilen sich die Datenbank – nur einer gleicht ab.
    if (navigator.locks) await navigator.locks.request('lagerfuchs-abgleich', alles);
    else await alles();
    wartezeit = 3000;
    if (sitzung === s) setze({ verbunden: true, bereit: true, letzter: Date.now(), hinweis: '' });
  } catch (e) {
    if (sitzung !== s) return;
    if (!(e instanceof Spaeter)) console.error('Abgleich:', e);
    setze({ verbunden: false, hinweis: text(e) });
    clearTimeout(timer);
    timer = setTimeout(() => void abgleichen(), wartezeit);
    wartezeit = Math.min(wartezeit * 2, 60000);
  } finally {
    setze({ laeuft: false });
  }
}

/** Stößt einen Abgleich an; mehrere Aufrufe werden zusammengefasst. */
export function abgleichen(): Promise<void> {
  if (!geplant) {
    geplant = exklusiv(async () => { geplant = null; await durchlauf(); });
  }
  return geplant;
}

let puffer: { t: SyncTabelle; r: Record<string, unknown> }[] = [];
let pufferTimer: ReturnType<typeof setTimeout> | undefined;
function vomServer(t: SyncTabelle, r: Record<string, unknown>) {
  puffer.push({ t, r });
  pufferTimer ??= setTimeout(() => {
    pufferTimer = undefined;
    void exklusiv(async () => {
      const p = puffer;
      puffer = [];
      if (!sitzung) return;
      const d = db();
      await d.transaction('rw', [...SYNC_TABELLEN.map((x) => d.table(x)), d.ausgang], async () => {
        for (const x of SYNC_TABELLEN) await uebernehmen(d, x, p.filter((e) => e.t === x).map((e) => e.r));
      });
    }).catch((e) => console.error('Echtzeit:', e));
  }, 30);
}

const wecken = () => { if (document.visibilityState !== 'hidden') void abgleichen(); };
const getrennt = () => setze({ verbunden: false });
let resume: Promise<PluginListenerHandle> | undefined;
let takt: ReturnType<typeof setInterval> | undefined;

export function starte(userId: string, lager: string | null) {
  stoppe();
  sitzung = { userId, lager };
  setze({ bereit: false, verbunden: navigator.onLine, hinweis: '' });
  window.addEventListener('online', wecken);
  window.addEventListener('offline', getrennt);
  document.addEventListener('visibilitychange', wecken);
  if (istApp) resume = App.addListener('resume', wecken);
  takt = setInterval(wecken, 60000);
  void abgleichen();
  if (!lager) return;
  kanal = supabase.channel(`lager-${lager}`);
  for (const t of SYNC_TABELLEN)
    kanal.on('postgres_changes', { event: '*', schema: 'public', table: t, filter: `lager_id=eq.${lager}` }, (p) => {
      if (p.eventType !== 'DELETE') vomServer(t, p.new);
    });
  kanal.on('postgres_changes', { event: 'UPDATE', schema: 'public', table: 'lager', filter: `id=eq.${lager}` }, () => void abgleichen());
  kanal.subscribe((s) => { if (s === 'SUBSCRIBED') void abgleichen(); });
}

export function stoppe() {
  sitzung = null;
  clearInterval(takt);
  clearTimeout(timer);
  window.removeEventListener('online', wecken);
  window.removeEventListener('offline', getrennt);
  document.removeEventListener('visibilitychange', wecken);
  void resume?.then((h) => h.remove());
  resume = undefined;
  if (kanal) void supabase.removeChannel(kanal);
  kanal = null;
}

// ---------- Nicht übertragene Änderungen ----------
export async function erneut(seq: number) {
  await db().ausgang.where('seq').equals(seq).modify((w) => { delete w.fehler; });
  await abgleichen();
}

export async function verwerfen(w: Wartend) {
  const d = db();
  const { op } = w;
  await exklusiv(async () => {
    await d.ausgang.delete(w.seq);
    if (op.typ === 'buchen') await d.buchungen.delete(op.id);
    if (op.typ === 'zaehlen') await d.zaehlungen.delete([op.inventur_id, op.artikel_id]);
    const [t, id] = op.typ === 'speichern' ? [op.tabelle, op.id] : op.typ === 'foto' ? (['artikel', op.artikel_id] as const) : [null, ''];
    if (!t) return;
    const { data, error } = await supabase.from(t).select('*').eq('id', id).maybeSingle();
    if (error) return;
    if (data) await uebernehmen(d, t, [data], true);
    else await tab(d, t).delete(id);
  });
}
