import Dexie from 'dexie';
import { type Art, type Artikel, type Buchung, type Op, type StammTabelle, anzeigeBestand, db, runde } from './db';
import { melde } from './meldung';
import { abgleichen } from './sync';
import { text } from './supabase';

export const neueId = (): string => {
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID();
  const b = crypto.getRandomValues(new Uint8Array(16)); // ältere Geräte
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  return [...b].map((x, i) => ([4, 6, 8, 10].includes(i) ? '-' : '') + x.toString(16).padStart(2, '0')).join('');
};

let ich = { userId: '', name: '' };
export const setzeIch = (userId: string, name: string) => { ich = { userId, name }; };

/** Auch aus einer laufenden Transaktion heraus (CSV-Import) aufrufbar. */
const anstossen = () => Dexie.ignoreTransaction(() => setTimeout(() => void abgleichen(), 0));

async function darfSchreiben(lager_id: string) {
  const l = await db().lager.get(lager_id);
  if (!l || l.rolle === 'ansehen') throw new Error('Du darfst dieses Lager nur ansehen.');
}
const einreihen = (lager_id: string, op: Op) => db().ausgang.add({ lager_id, op, erstellt: new Date().toISOString() });

/** Stammdaten anlegen oder ändern: sofort lokal, danach auf dem Server. */
export async function speichere(lager_id: string, tabelle: StammTabelle, werte: Record<string, unknown>, id?: string): Promise<string> {
  await darfSchreiben(lager_id);
  const d = db();
  const neu = !id;
  const zeile = id ?? neueId();
  await d.transaction('rw', d.table(tabelle), d.artikel, d.ausgang, async () => {
    if (tabelle === 'artikel' && werte.barcode) {
      const doppelt = await artikelMitCode(lager_id, String(werte.barcode));
      if (doppelt && doppelt.id !== zeile) throw new Error(`Diesen Barcode hat schon „${doppelt.name}“.`);
    }
    if (neu) {
      const basis: Record<StammTabelle, object> = {
        artikel: { barcode: null, einheit: 'Stück', kategorie_id: null, ort_id: null, mindestbestand: 0, ablauf: null, foto: null, notiz: '', bestand: 0, erstellt_am: new Date().toISOString() },
        orte: { regal: '', fach: '' }, kategorien: {}, einkauf: { menge: 1, einheit: 'Stück', erledigt: false },
        inventuren: { raum: '', status: 'offen', gestartet_am: new Date().toISOString(), abgeschlossen_am: null },
      };
      await d.table(tabelle).add({ ...basis[tabelle], ...werte, id: zeile, lager_id, geloescht_am: null, rev: 0 });
    } else {
      await d.table(tabelle).update(zeile, werte);
      if (werte.geloescht_am && (tabelle === 'orte' || tabelle === 'kategorien')) {
        const feld = tabelle === 'orte' ? 'ort_id' : 'kategorie_id';
        await d.artikel.where('lager_id').equals(lager_id).filter((a) => a[feld] === zeile).modify({ [feld]: null });
      }
    }
    await einreihen(lager_id, { typ: 'speichern', tabelle, id: zeile, werte, ...(neu && { neu }) });
  });
  anstossen();
  return zeile;
}
export const loesche = (lager_id: string, tabelle: StammTabelle, id: string) => speichere(lager_id, tabelle, { geloescht_am: new Date().toISOString() }, id);

export async function artikelMitCode(lager_id: string, barcode: string): Promise<Artikel | undefined> {
  return (await db().artikel.where('barcode').equals(barcode).toArray()).find((a) => a.lager_id === lager_id && !a.geloescht_am);
}

export async function buche(artikel_id: string, menge: number, o: { art?: Art; notiz?: string; storno_von?: string } = {}): Promise<Buchung> {
  const d = db();
  menge = runde(menge);
  if (!Number.isFinite(menge) || Math.abs(menge) > 1e9) throw new Error('Bitte eine gültige Menge eingeben.');
  if (menge === 0 && !o.storno_von) throw new Error('Die Menge darf nicht 0 sein.');
  const b = await d.transaction('rw', d.artikel, d.buchungen, d.ausgang, d.lager, async () => {
    const a = await d.artikel.get(artikel_id);
    if (!a) throw new Error('Artikel nicht gefunden');
    await darfSchreiben(a.lager_id);
    const danach = runde((await anzeigeBestand(artikel_id)) + menge);
    if (danach < 0) throw new Error(o.storno_von ? 'Rückgängig nicht möglich: Es ist nicht mehr genug auf Lager.' : `Nicht genug auf Lager (nur ${(danach - menge).toLocaleString('de-DE')} ${a.einheit}).`);
    const neu: Buchung = {
      id: neueId(), lager_id: a.lager_id, artikel_id, menge, angefragt: menge, bestand_danach: danach, art: o.art ?? (menge > 0 ? 'zugang' : 'abgang'),
      notiz: o.notiz ?? '', user_id: ich.userId, user_name: ich.name, zeitpunkt: new Date().toISOString(), storno_von: o.storno_von ?? null, rev: 0,
    };
    await d.buchungen.add(neu);
    await einreihen(a.lager_id, {
      typ: 'buchen', id: neu.id, artikel_id, menge, art: neu.art, notiz: neu.notiz, zeitpunkt: neu.zeitpunkt, ...(o.storno_von && { storno_von: o.storno_von }),
    });
    return neu;
  });
  anstossen();
  return b;
}

export async function storniere(b: Buchung) {
  if (b.art === 'storno') throw new Error('Ein Storno kann nicht rückgängig gemacht werden.');
  if (await db().buchungen.where('storno_von').equals(b.id).count()) throw new Error('Diese Buchung ist schon rückgängig gemacht.');
  const aktuell = (await db().buchungen.get(b.id)) ?? b;
  return buche(aktuell.artikel_id, -aktuell.menge, { art: 'storno', storno_von: b.id });
}

/** Bucht und zeigt eine Meldung mit „Rückgängig“. */
export async function bucheMitMeldung(a: Pick<Artikel, 'id' | 'name' | 'einheit'>, menge: number, o?: Parameters<typeof buche>[2]) {
  try {
    const b = await buche(a.id, menge, o);
    melde(`${a.name}: ${menge > 0 ? '+' : '−'}${Math.abs(menge).toLocaleString('de-DE')} → ${b.bestand_danach.toLocaleString('de-DE')} ${a.einheit}`, 'ok', {
      text: 'Rückgängig',
      tun: () => void storniere(b).then(() => melde('Buchung rückgängig gemacht.')).catch((e) => melde(text(e), 'fehler')),
    });
    return b;
  } catch (e) {
    melde(text(e), 'fehler');
    return null;
  }
}

export async function zaehle(lager_id: string, inventur_id: string, artikel_id: string, soll: number, ist: number) {
  await darfSchreiben(lager_id);
  if (!Number.isFinite(ist) || ist < 0) throw new Error('Bitte eine gültige Menge eingeben.');
  const d = db();
  const gezaehlt_am = new Date().toISOString();
  soll = runde(soll);
  ist = runde(ist);
  await d.transaction('rw', d.zaehlungen, d.ausgang, async () => {
    const alt = await d.zaehlungen.get([inventur_id, artikel_id]);
    await d.zaehlungen.put({ inventur_id, artikel_id, lager_id, soll, ist, gezaehlt_am, user_name: ich.name, rev: alt?.rev ?? 0 });
    await einreihen(lager_id, { typ: 'zaehlen', inventur_id, artikel_id, soll, ist, gezaehlt_am });
  });
  anstossen();
}

export async function setzeFoto(a: Pick<Artikel, 'id' | 'lager_id' | 'foto'>, datei: Blob) {
  await darfSchreiben(a.lager_id);
  const bild = await verkleinere(datei);
  const pfad = `${a.lager_id}/${neueId()}.jpg`;
  const daten = await bild.arrayBuffer();
  const d = db();
  await d.transaction('rw', d.fotos, d.artikel, d.ausgang, async () => {
    await d.fotos.put({ pfad, daten, typ: 'image/jpeg' });
    await d.artikel.update(a.id, { foto: pfad });
    await einreihen(a.lager_id, { typ: 'foto', artikel_id: a.id, pfad, alt: a.foto });
  });
  anstossen();
}

async function verkleinere(datei: Blob): Promise<Blob> {
  const url = URL.createObjectURL(datei);
  try {
    const img = new Image();
    img.src = url;
    await img.decode().catch(() => { throw new Error('Dieses Bild kann nicht gelesen werden. Bitte JPG oder PNG nehmen.'); });
    const f = Math.min(1, 1200 / Math.max(img.naturalWidth, img.naturalHeight));
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(img.naturalWidth * f));
    c.height = Math.max(1, Math.round(img.naturalHeight * f));
    const ctx = c.getContext('2d')!;
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, c.width, c.height);
    ctx.drawImage(img, 0, 0, c.width, c.height);
    return await new Promise((ok, nein) => c.toBlob((b) => (b ? ok(b) : nein(new Error('Bild konnte nicht verkleinert werden.'))), 'image/jpeg', 0.8));
  } finally {
    URL.revokeObjectURL(url);
  }
}
