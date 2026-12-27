import { Download, Upload } from 'lucide-react';
import { useRef, useState } from 'react';
import { Link } from 'react-router-dom';
import { Knopf, Kopf, Schalter, knopf, useAblauf } from '../components/ui';
import { type ImportZeile, artikelCsv, dekodiere, leseCsv } from '../lib/csv';
import { gibAus } from '../lib/dateien';
import { heute, ortName, zahl } from '../lib/format';
import { importiere } from '../lib/import';
import { useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';

export function Daten() {
  const { lager, artikel, ortVon, kategorieVon, darf } = useLager();
  const { los, laeuft } = useAblauf();
  const datei = useRef<HTMLInputElement>(null);
  const [zeilen, setZeilen] = useState<ImportZeile[] | null>(null);
  const [bestand, setBestand] = useState(true);
  const gut = zeilen?.filter((z) => !z.fehler) ?? [];
  const schlecht = zeilen?.filter((z) => z.fehler) ?? [];
  return (
    <div className="mx-auto max-w-4xl space-y-4">
      <Kopf titel="Import & Export" />
      <section className="karte space-y-3">
        <h2 className="text-2xl">Export</h2>
        <p>Die CSV-Dateien öffnen sich in Excel, Numbers und LibreOffice.</p>
        <div className="flex flex-wrap gap-2">
          <Knopf disabled={laeuft || !artikel.length} onClick={() => void los(() => gibAus(`artikel-${heute()}.csv`, artikelCsv(artikel, ortVon, kategorieVon)))}><Download size={20} /> {zahl(artikel.length)} Artikel exportieren</Knopf>
          <Link to="/verlauf" className={knopf('neben')}>Verlauf exportieren</Link>
        </div>
      </section>
      {darf && (
        <section className="karte space-y-3">
          <h2 className="text-2xl">Import</h2>
          <p>Erste Zeile: Spaltennamen. Nötig ist nur <strong>Name</strong>. Erkannt werden auch Barcode, Bestand, Einheit, Mindestbestand, Kategorie, Raum, Regal, Fach, Ablaufdatum und Notiz. Vorhandene Artikel (gleicher Barcode oder Name) werden aktualisiert, nicht doppelt angelegt.</p>
          <div className="flex flex-wrap gap-2">
            <Knopf art="neben" onClick={() => datei.current?.click()}><Upload size={20} /> CSV-Datei auswählen</Knopf>
            <Knopf art="leise" onClick={() => void los(() => gibAus('lagerfuchs-vorlage.csv', '\ufeffName;Barcode;Bestand;Einheit;Mindestbestand;Kategorie;Raum;Regal;Fach;Ablaufdatum;Notiz\r\nHolzschrauben 4x40;4006381333931;12;Packung;5;Schrauben;Werkstatt;A;1;;Verzinkt\r\n'))}>Vorlage herunterladen</Knopf>
          </div>
          <input ref={datei} type="file" aria-label="CSV-Datei" accept=".csv,.txt,text/csv,text/plain,text/comma-separated-values,application/vnd.ms-excel" className="hidden"
            onChange={(e) => { const f = e.target.files?.[0]; e.target.value = ''; if (f) void los(async () => { setZeilen(null); const z = leseCsv(dekodiere(await f.arrayBuffer())).zeilen; if (!z.length) throw new Error('Die Datei enthält keine Artikel.'); if (z.length > 5000) throw new Error('Bitte höchstens 5000 Zeilen auf einmal importieren.'); setZeilen(z); }); }} />
          {zeilen && (
            <>
              <p role="status" className="font-semibold">{zahl(gut.length)} Zeilen können importiert werden{schlecht.length ? `, ${zahl(schlecht.length)} werden übersprungen` : ''}.</p>
              {!!schlecht.length && <ul className="max-h-40 overflow-y-auto text-rot">{schlecht.map((z) => <li key={z.nr}>Zeile {z.nr}{z.name && ` (${z.name})`}: {z.fehler}</li>)}</ul>}
              <div className="max-h-80 overflow-auto rounded-lg border border-linie">
                <table className="w-full text-left text-sm whitespace-nowrap [&_td]:px-3 [&_td]:py-1.5 [&_th]:px-3 [&_th]:py-2">
                  <thead className="sticky top-0 bg-tief"><tr>{['Name', 'Barcode', 'Bestand', 'Lagerplatz', 'Kategorie'].map((t) => <th key={t}>{t}</th>)}</tr></thead>
                  <tbody>{gut.slice(0, 50).map((z) => <tr key={z.nr}><td>{z.name}</td><td>{z.barcode}</td><td>{z.bestand !== undefined && zahl(z.bestand)} {z.einheit}</td><td>{ortName({ raum: z.raum ?? '', regal: z.regal ?? '', fach: z.fach ?? '' })}</td><td>{z.kategorie}</td></tr>)}</tbody>
                </table>
              </div>
              <Schalter titel="Bestand vorhandener Artikel auf den Wert aus der Datei setzen" an={bestand} setze={setBestand} />
              <Knopf disabled={laeuft || !gut.length} onClick={() => void los(async () => { const r = await importiere(lager.id, gut, bestand); setZeilen(null); melde(`${r.neu} neu angelegt, ${r.geaendert} aktualisiert.`); })}>{laeuft ? 'Importiere …' : `${zahl(gut.length)} Artikel importieren`}</Knopf>
            </>
          )}
        </section>
      )}
    </div>
  );
}
