import type { Stand, Zeile } from './server';

/** Beispiel-Codes zum Ausprobieren ohne Kamera. */
export const CODES = [
  { name: 'Holzschrauben', code: '4006381333931' }, { name: 'Handschuhe', code: '4012345678901' }, { name: 'Milch', code: '4311501659946' }, { name: 'Unbekannter Artikel', code: '9783161484100' },
];

const tag = (n: number) => { const d = new Date(); d.setDate(d.getDate() + n); return d.toLocaleDateString('sv-SE'); };
const vor = (stunden: number) => new Date(Date.now() - stunden * 3600000).toISOString();

export function beispiel(ich: string, email: string): Stand {
  let n = 100;
  let rev = 0;
  const id = () => `00000000-0000-4000-8000-${String(++n).padStart(12, '0')}`;
  const lager = id();
  const z = (w: Zeile): Zeile => ({ lager_id: lager, rev: ++rev, ...w });
  const leute = [{ id: ich, name: 'Demo', rolle: 'admin', email }, { id: id(), name: 'Mia', rolle: 'mitarbeiter', email: 'mia@lagerfuchs.example' }, { id: id(), name: 'Tom', rolle: 'ansehen', email: 'tom@lagerfuchs.example' }];
  const orte = [['Werkstatt', 'A', '1'], ['Werkstatt', 'A', '2'], ['Werkstatt', 'B', '1'], ['Keller', 'Regal 1', 'oben'], ['Keller', 'Regal 1', 'unten'], ['Küche', 'Kühlschrank', '']].map(([raum, regal, fach]) => z({ id: id(), raum, regal, fach, geloescht_am: null }));
  const kategorien = ['Schrauben & Dübel', 'Arbeitsschutz', 'Farben', 'Elektro', 'Lebensmittel', 'Putzmittel'].map((name) => z({ id: id(), name, geloescht_am: null }));
  // Name, Barcode, Einheit, Kategorie, Platz, Bestand, Mindestbestand, Ablauf in Tagen
  const liste: [string, string | null, string, number, number, number, number, number?][] = [
    ['Holzschrauben 4×40', '4006381333931', 'Packung', 0, 0, 12, 5],
    ['Holzschrauben 5×60', '4006381333948', 'Packung', 0, 0, 3, 5],
    ['Dübel 8 mm', '4048962091557', 'Stück', 0, 1, 240, 100],
    ['Arbeitshandschuhe Gr. 9', '4012345678901', 'Paar', 1, 2, 8, 10],
    ['Schutzbrille', '4012345678918', 'Stück', 1, 2, 6, 2],
    ['Wandfarbe weiß 10 l', '4025331000123', 'Stück', 2, 4, 4, 2, 400],
    ['Abdeckfolie', '4025331000130', 'Rolle', 2, 4, 0, 3],
    ['Malerkrepp 30 mm', '4025331000147', 'Rolle', 2, 1, 15, 6],
    ['Kabel NYM 3×1,5', '4011160000019', 'm', 3, 3, 87.5, 50],
    ['Batterien AA', '4008496850594', 'Packung', 3, 3, 9, 4, 700],
    ['LED-Lampe E27', '4058075127180', 'Stück', 3, 3, 11, 4],
    ['H-Milch 1 l', '4311501659946', 'Packung', 4, 5, 10, 6, 12],
    ['Kaffee gemahlen 500 g', '4000508076502', 'Packung', 4, 5, 2, 3, 90],
    ['Joghurt natur', '4025500287610', 'Stück', 4, 5, 4, 0, -2],
    ['Spülmittel', '4015000960908', 'Flasche', 5, 4, 5, 2],
    ['Müllbeutel 60 l', null, 'Rolle', 5, 4, 7, 3],
  ];
  const artikel: Zeile[] = [];
  const buchungen: Zeile[] = [];
  liste.forEach(([name, barcode, einheit, k, o, bestand, mindestbestand, ablauf], i) => {
    const a = z({ id: id(), name, barcode, einheit, kategorie_id: kategorien[k].id, ort_id: orte[o].id, mindestbestand, ablauf: ablauf === undefined ? null : tag(ablauf), foto: null, notiz: '', bestand, erstellt_am: vor(24 * 30), geloescht_am: null });
    artikel.push(a);
    // Anfangsbestand, danach ein bis zwei Bewegungen, die genau zum heutigen Bestand führen
    const bewegungen = i % 3 === 0 ? [-2, 5] : i % 3 === 1 ? [-1] : [4, -3];
    let stand = bestand - bewegungen.reduce((x, y) => x + y, 0);
    if (stand < 0 || stand + bewegungen[0] < 0) { bewegungen.splice(0, 9, -2); stand = bestand + 2; }
    const buche = (menge: number, art: string, wann: string, wer: (typeof leute)[number]) => buchungen.push(z({ id: id(), artikel_id: a.id, menge, angefragt: menge, bestand_danach: stand, art, notiz: '', user_id: wer.id, user_name: wer.name, zeitpunkt: wann, gebucht_am: wann, storno_von: null }));
    buche(stand, 'anfang', vor(24 * 30 - i / 60), leute[0]);
    bewegungen.forEach((m, j) => { stand += m; buche(m, m > 0 ? 'zugang' : 'abgang', vor((bewegungen.length - j) * 7 + i * 5), leute[(i + j) % 2]); });
  });
  const einkauf = [z({ id: id(), name: 'Pinsel-Set', menge: 2, einheit: 'Set', erledigt: false, geloescht_am: null })];
  return {
    lager: [{ id: lager, name: 'Beispiel-Lager', erstellt_am: vor(24 * 31), rev: ++rev }],
    mitglieder: leute.map((l) => ({ lager_id: lager, user_id: l.id, rolle: l.rolle, name: l.name, email: l.email, seit: vor(24 * 30) })),
    einladungen: [], orte, kategorien, artikel, buchungen, einkauf, inventuren: [], zaehlungen: [], rev,
  };
}
