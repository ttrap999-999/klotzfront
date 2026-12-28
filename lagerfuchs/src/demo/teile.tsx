import { RotateCcw } from 'lucide-react';
import { useState } from 'react';
import { Knopf, Nachfrage } from '../components/ui';
import { verteile } from '../lib/scan';
import { CODES } from './beispiel';

function neuStarten() {
  for (const k of ['lf-demo-stand', 'lf-demo-abgemeldet', 'lf-lager']) localStorage.removeItem(k);
  location.reload();
}

export function DemoHinweis() {
  const [frage, setFrage] = useState(false);
  return (
    <div className="mb-4 flex flex-wrap items-center gap-x-3 text-sm">
      <p className="flex-1 basis-60">Vorschau mit erfundenen Beispieldaten. Was du änderst, bleibt nur in diesem Browser.</p>
      <Knopf art="leise" onClick={() => setFrage(true)}><RotateCcw size={18} /> Zurücksetzen</Knopf>
      {frage && <Nachfrage titel="Vorschau zurücksetzen?" knopf="Zurücksetzen" zu={() => setFrage(false)} tun={async () => neuStarten()}><p>Alle Änderungen verschwinden und die Beispieldaten sind wieder da.</p></Nachfrage>}
    </div>
  );
}

export function DemoCodes() {
  return (
    <section>
      <h2 className="mb-2 font-sans text-base">Kein Barcode zur Hand? Tu so, als hättest du das hier gescannt:</h2>
      <div className="flex flex-wrap gap-2">{CODES.map((c) => <Knopf key={c.code} art="neben" onClick={() => verteile(c.code)}>{c.name}</Knopf>)}</div>
    </section>
  );
}

export const DemoEnde = () => <><p>Du hast dich aus der Vorschau abgemeldet. In der fertigen App steht hier die Anmeldung mit E-Mail und Passwort.</p><Knopf className="w-full" onClick={neuStarten}>Vorschau neu starten</Knopf></>;
