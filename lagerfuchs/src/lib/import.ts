import { buche, speichere } from './aktionen';
import type { ImportZeile } from './csv';
import { type Artikel, anzeigeBestand, db, runde } from './db';

/** Alles in einem Rutsch: Bricht der Import ab, bleibt das Lager unverändert. */
export async function importiere(lager: string, zeilen: ImportZeile[], bestandSetzen: boolean) {
  const d = db();
  return d.transaction('rw', [d.artikel, d.orte, d.kategorien, d.buchungen, d.ausgang, d.lager], async () => {
    const da = <T extends { geloescht_am: string | null }>(l: T[]) => l.filter((x) => !x.geloescht_am);
    const alle = da(await d.artikel.where('lager_id').equals(lager).toArray());
    const nachCode = new Map(alle.filter((a) => a.barcode).map((a) => [a.barcode!, a]));
    const nachName = new Map(alle.map((a) => [a.name.toLowerCase(), a]));
    const ortKey = (r = '', g = '', f = '') => [r, g, f].map((x) => x.trim().toLowerCase()).join('\u0000');
    const orte = new Map(da(await d.orte.where('lager_id').equals(lager).toArray()).map((o) => [ortKey(o.raum, o.regal, o.fach), o.id]));
    const kategorien = new Map(da(await d.kategorien.where('lager_id').equals(lager).toArray()).map((k) => [k.name.toLowerCase(), k.id]));
    let neu = 0;
    let geaendert = 0;
    for (const z of zeilen) {
      const w: Record<string, unknown> = { name: z.name };
      if (z.barcode) w.barcode = z.barcode;
      for (const k of ['einheit', 'mindestbestand', 'ablauf', 'notiz'] as const) if (z[k] !== undefined) w[k] = z[k];
      const raum = z.raum || (z.regal || z.fach ? 'Lager' : '');
      if (raum) {
        const k = ortKey(raum, z.regal, z.fach);
        if (!orte.has(k)) orte.set(k, await speichere(lager, 'orte', { raum, regal: z.regal ?? '', fach: z.fach ?? '' }));
        w.ort_id = orte.get(k);
      }
      if (z.kategorie) {
        const k = z.kategorie.toLowerCase();
        if (!kategorien.has(k)) kategorien.set(k, await speichere(lager, 'kategorien', { name: z.kategorie }));
        w.kategorie_id = kategorien.get(k);
      }
      // Gleicher Name zählt nur, wenn sich die Barcodes nicht widersprechen
      const gleich = nachName.get(z.name.toLowerCase());
      const alt = (z.barcode && nachCode.get(z.barcode)) || (gleich && (!z.barcode || !gleich.barcode) ? gleich : undefined);
      let id: string;
      if (alt) {
        for (const k of Object.keys(w)) if (w[k] === alt[k as keyof Artikel]) delete w[k];
        id = alt.id;
        if (Object.keys(w).length) await speichere(lager, 'artikel', w, id);
        geaendert++;
      } else {
        id = await speichere(lager, 'artikel', w);
        neu++;
      }
      const a = (await d.artikel.get(id))!;
      if (a.barcode) nachCode.set(a.barcode, a);
      nachName.set(a.name.toLowerCase(), a);
      if (z.bestand !== undefined && (bestandSetzen || !alt)) {
        const diff = runde(z.bestand - (alt ? await anzeigeBestand(id) : 0));
        if (diff) await buche(id, diff, { art: alt ? undefined : 'anfang', notiz: 'CSV-Import' });
      }
    }
    return { neu, geaendert };
  });
}
