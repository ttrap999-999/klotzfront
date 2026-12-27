import Dexie, { type EntityTable, type Table } from 'dexie';

export type Rolle = 'admin' | 'mitarbeiter' | 'ansehen';
export interface Lager { id: string; name: string; rolle: Rolle; rev: number }
export interface Mitglied { lager_id: string; user_id: string; rolle: Rolle; name: string; email: string; seit: string }
export interface Ort { id: string; lager_id: string; raum: string; regal: string; fach: string; geloescht_am: string | null; rev: number }
export interface Kategorie { id: string; lager_id: string; name: string; geloescht_am: string | null; rev: number }
export interface Artikel {
  id: string; lager_id: string; name: string; barcode: string | null; einheit: string; kategorie_id: string | null; ort_id: string | null;
  mindestbestand: number; ablauf: string | null; foto: string | null; notiz: string; bestand: number; erstellt_am: string; geloescht_am: string | null; rev: number;
}
export type Art = 'zugang' | 'abgang' | 'anfang' | 'inventur' | 'storno';
export interface Buchung {
  id: string; lager_id: string; artikel_id: string; menge: number; angefragt: number; bestand_danach: number; art: Art; notiz: string;
  user_id: string | null; user_name: string; zeitpunkt: string; storno_von: string | null; rev: number;
}
export interface Einkauf { id: string; lager_id: string; name: string; menge: number; einheit: string; erledigt: boolean; geloescht_am: string | null; rev: number }
export interface Inventur { id: string; lager_id: string; name: string; raum: string; status: 'offen' | 'abgeschlossen'; gestartet_am: string; abgeschlossen_am: string | null; geloescht_am: string | null; rev: number }
export interface Zaehlung { inventur_id: string; artikel_id: string; lager_id: string; soll: number; ist: number; gezaehlt_am: string; user_name: string; rev: number }

export type StammTabelle = 'artikel' | 'orte' | 'kategorien' | 'einkauf' | 'inventuren';
export type SyncTabelle = StammTabelle | 'buchungen' | 'zaehlungen';
export const SYNC_TABELLEN: SyncTabelle[] = ['orte', 'kategorien', 'artikel', 'buchungen', 'einkauf', 'inventuren', 'zaehlungen'];

export type Op =
  | { typ: 'speichern'; tabelle: StammTabelle; id: string; neu?: boolean; werte: Record<string, unknown> }
  | { typ: 'buchen'; id: string; artikel_id: string; menge: number; art: Art; notiz: string; zeitpunkt: string; storno_von?: string }
  | { typ: 'zaehlen'; inventur_id: string; artikel_id: string; soll: number; ist: number; gezaehlt_am: string }
  | { typ: 'foto'; artikel_id: string; pfad: string; alt: string | null };
/** Ausgang: jede Änderung wartet hier, bis der Server sie bestätigt hat. */
export interface Wartend { seq: number; lager_id: string; op: Op; fehler?: string; erstellt: string }
export interface FotoDatei { pfad: string; daten: ArrayBuffer; typ: string }

export class LagerDb extends Dexie {
  lager!: EntityTable<Lager, 'id'>;
  mitglieder!: Table<Mitglied, [string, string]>;
  orte!: EntityTable<Ort, 'id'>;
  kategorien!: EntityTable<Kategorie, 'id'>;
  artikel!: EntityTable<Artikel, 'id'>;
  buchungen!: EntityTable<Buchung, 'id'>;
  einkauf!: EntityTable<Einkauf, 'id'>;
  inventuren!: EntityTable<Inventur, 'id'>;
  zaehlungen!: Table<Zaehlung, [string, string]>;
  ausgang!: EntityTable<Wartend, 'seq'>;
  fotos!: EntityTable<FotoDatei, 'pfad'>;
  stand!: Table<{ id: string; rev: number }, string>;
  constructor(userId: string) {
    super(`lagerfuchs-${userId}`);
    this.version(1).stores({
      lager: 'id', mitglieder: '[lager_id+user_id], lager_id', orte: 'id, lager_id', kategorien: 'id, lager_id',
      artikel: 'id, lager_id, barcode', buchungen: 'id, [lager_id+zeitpunkt], [artikel_id+zeitpunkt], lager_id, storno_von', einkauf: 'id, lager_id', inventuren: 'id, lager_id',
      zaehlungen: '[inventur_id+artikel_id], lager_id, inventur_id', ausgang: '++seq, lager_id, op.artikel_id', fotos: 'pfad', stand: 'id',
    });
  }
}

let aktuell: LagerDb | null = null;
export function oeffneDb(userId: string) {
  if (aktuell?.name !== `lagerfuchs-${userId}`) {
    aktuell?.close();
    aktuell = new LagerDb(userId);
  }
  return aktuell;
}
export function db(): LagerDb {
  if (!aktuell) throw new Error('Nicht angemeldet');
  return aktuell;
}

export const runde = (n: number) => Math.round(n * 1000) / 1000;

/** Wartende Buchungen je Artikel – werden zum Serverbestand addiert. */
export function offeneMengen(ausgang: Wartend[]): Map<string, number> {
  const m = new Map<string, number>();
  for (const w of ausgang) if (w.op.typ === 'buchen' && !w.fehler) m.set(w.op.artikel_id, runde((m.get(w.op.artikel_id) ?? 0) + w.op.menge));
  return m;
}
export async function anzeigeBestand(artikelId: string): Promise<number> {
  const a = await db().artikel.get(artikelId);
  if (!a) throw new Error('Artikel nicht gefunden');
  const offen = offeneMengen(await db().ausgang.where('op.artikel_id').equals(artikelId).toArray());
  return Math.max(0, runde(a.bestand + (offen.get(artikelId) ?? 0)));
}
