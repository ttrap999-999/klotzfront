import { Torch } from '@capawesome/capacitor-torch';
import { BarcodeScanner } from '@capacitor-mlkit/barcode-scanning';
import { Flashlight, FlashlightOff, X } from 'lucide-react';
import { type ReactNode, useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { aendere, useEinstellungen } from '../lib/einstellungen';
import { empfange, weckeTon } from '../lib/scan';
import { istApp, istDemo } from '../lib/supabase';
import { Knopf, Symbol } from './ui';

/** Meldet einen Code nur einmal, solange er im Bild bleibt. Erst nach kurzem Wegnehmen zählt er erneut. */
export function einmalig(melde: (c: string) => void, pause = 1200, jetzt = () => performance.now()) {
  let letzter = '';
  let gesehen = -Infinity;
  return (c: string) => {
    const t = jetzt();
    const neu = c !== letzter || t - gesehen > pause;
    letzter = c;
    gesehen = t;
    if (neu) melde(c);
  };
}

const kameraFehler = (e: unknown) => {
  const n = (e as Error).name;
  if (istDemo && (n === 'NotAllowedError' || n === 'SecurityError')) return 'In dieser Vorschau ist die Kamera nicht freigegeben. Nimm einen Beispiel-Code.';
  if (n === 'NotAllowedError' || n === 'SecurityError') return 'Die Kamera ist gesperrt. Bitte erlaube sie in den Einstellungen des Browsers bzw. des Handys für Lagerfuchs.';
  if (n === 'NotFoundError' || n === 'OverconstrainedError') return 'Keine Kamera gefunden. Du kannst einen USB-Handscanner nutzen oder den Code eintippen.';
  if (n === 'NotReadableError') return 'Die Kamera wird gerade von einem anderen Programm benutzt.';
  return (e as Error).message || 'Die Kamera konnte nicht gestartet werden.';
};

export function Kamera({ onCode, className = '' }: { onCode: (c: string) => void; className?: string }) {
  const video = useRef<HTMLVideoElement>(null);
  const ziel = useRef(onCode);
  ziel.current = onCode;
  const [fehler, setFehler] = useState('');
  const [licht, setLicht] = useState<boolean | null>(null); // null = nicht vorhanden
  const [kameras, setKameras] = useState<MediaDeviceInfo[]>([]);
  const spur = useRef<MediaStreamTrack | null>(null);
  const { kamera } = useEinstellungen();

  useEffect(() => {
    let aus = false;
    const treffer = einmalig((c) => { if (!aus) ziel.current(c); });
    setFehler('');
    setLicht(null);

    if (istApp) {
      // Nacheinander starten und stoppen, sonst bleibt das Kamerabild hängen
      const gestartet = (async () => {
        const { camera } = await BarcodeScanner.requestPermissions();
        if (camera !== 'granted' && camera !== 'limited') throw Object.assign(new Error(), { name: 'NotAllowedError' });
        if (aus) return;
        await BarcodeScanner.addListener('barcodesScanned', (e) => { for (const b of e.barcodes) if (b.rawValue) treffer(b.rawValue); });
        document.documentElement.classList.add('scan-nativ');
        await BarcodeScanner.startScan();
        if ((await Torch.isAvailable()).available) setLicht(false);
      })().catch((e) => { document.documentElement.classList.remove('scan-nativ'); if (!aus) setFehler(kameraFehler(e)); });
      return () => {
        aus = true;
        void gestartet.then(async () => {
          document.documentElement.classList.remove('scan-nativ');
          await BarcodeScanner.removeAllListeners();
          await BarcodeScanner.stopScan();
        }).catch(() => {});
      };
    }

    let strom: MediaStream | null = null;
    let warte: ReturnType<typeof setTimeout> | undefined;
    void (async () => {
      if (!navigator.mediaDevices?.getUserMedia) throw new Error('Die Kamera geht nur über eine sichere Adresse (https://).');
      const [{ BarcodeDetector, prepareZXingModule }, { default: wasm }] = await Promise.all([import('barcode-detector/ponyfill'), import('zxing-wasm/reader/zxing_reader.wasm?url')]);
      if (istDemo) prepareZXingModule({ overrides: { wasmBinary: Uint8Array.from(atob(wasm.split(',')[1]), (c) => c.charCodeAt(0)).buffer } });
      else
      prepareZXingModule({ overrides: { locateFile: (p: string, prefix: string) => (p.endsWith('.wasm') ? new URL(wasm, document.baseURI).href : prefix + p) } });
      const groesse = { width: { ideal: 1280 }, height: { ideal: 720 } };
      strom = await navigator.mediaDevices.getUserMedia({ video: kamera ? { deviceId: { exact: kamera }, ...groesse } : { facingMode: 'environment', ...groesse } })
        .catch((e) => { if (kamera && ['OverconstrainedError', 'NotFoundError'].includes((e as Error).name)) { aendere({ kamera: '' }); } throw e; });
      if (aus) { strom.getTracks().forEach((t) => t.stop()); return; }
      spur.current = strom.getVideoTracks()[0];
      if ((spur.current.getCapabilities?.() as { torch?: boolean } | undefined)?.torch) setLicht(false);
      setKameras((await navigator.mediaDevices.enumerateDevices()).filter((g) => g.kind === 'videoinput' && g.deviceId));
      const v = video.current!;
      v.srcObject = strom;
      await v.play();
      const leser = new BarcodeDetector({ formats: ['ean_13', 'ean_8', 'upc_a', 'upc_e', 'code_128', 'code_39', 'code_93', 'codabar', 'itf', 'qr_code', 'data_matrix', 'aztec', 'pdf417'] });
      const schau = async () => {
        if (aus) return;
        try {
          if (v.readyState >= 2 && !document.hidden) for (const b of await leser.detect(v)) if (b.rawValue) treffer(b.rawValue);
        } catch (e) { console.warn('Scan:', e); }
        warte = setTimeout(() => void schau(), 100);
      };
      void schau();
    })().catch((e) => { if (!aus) setFehler(kameraFehler(e)); });
    return () => {
      aus = true;
      clearTimeout(warte);
      strom?.getTracks().forEach((t) => t.stop());
      spur.current = null;
    };
  }, [kamera]);

  const schalteLicht = async () => {
    const an = !licht;
    try {
      if (istApp) await (an ? Torch.enable() : Torch.disable());
      else await spur.current?.applyConstraints({ advanced: [{ torch: an } as MediaTrackConstraintSet] });
      setLicht(an);
    } catch { setLicht(null); }
  };

  return (
    <div className={`relative overflow-hidden ${istApp && !fehler ? '' : 'bg-[#0b0e0f]'} ${className}`}>
      {!istApp && <video ref={video} playsInline muted className="absolute inset-0 size-full object-cover" />}
      {fehler ? (
        <p role="alert" className="absolute inset-0 grid place-items-center p-8 text-center text-lg font-medium text-white">{fehler}</p>
      ) : (
        <div aria-hidden className="pointer-events-none absolute top-1/2 left-1/2 aspect-[8/5] w-[min(80%,26rem)] -translate-1/2 rounded-2xl border-4 border-white shadow-[0_0_0_100vmax_rgb(0_0_0/.45)]" />
      )}
      <div className="absolute right-3 bottom-3 left-3 flex justify-end gap-2">
        {kameras.length > 1 && (
          <select aria-label="Kamera wählen" className="min-h-12 max-w-[60%] rounded-lg bg-black/70 px-3 text-white" value={kamera} onChange={(e) => aendere({ kamera: e.target.value })}>
            <option value="">Kamera automatisch</option>
            {kameras.map((k, i) => <option key={k.deviceId} value={k.deviceId}>{k.label || `Kamera ${i + 1}`}</option>)}
          </select>
        )}
        {licht !== null && <Symbol name={licht ? 'Licht aus' : 'Licht an'} className="bg-black/70 text-white" onClick={() => void schalteLicht()}>{licht ? <FlashlightOff /> : <Flashlight />}</Symbol>}
      </div>
    </div>
  );
}

/** Kamera im Vollbild (Handy) bzw. als Fenster (PC). `children` liegt darunter. */
export function ScanFenster({ titel, zu, onCode, children }: { titel: ReactNode; zu: () => void; onCode: (c: string) => void; children?: ReactNode }) {
  const ziel = useRef(onCode);
  ziel.current = onCode;
  useEffect(() => { weckeTon(); return empfange((c) => ziel.current(c)); }, []);
  useEffect(() => {
    const esc = (e: KeyboardEvent) => { if (e.key === 'Escape' && !document.querySelector('dialog[open]')) zu(); };
    window.addEventListener('keydown', esc);
    return () => window.removeEventListener('keydown', esc);
  });
  return createPortal(
    <div role="dialog" aria-label="Scannen" className={`fixed inset-0 z-40 flex flex-col ${istApp ? '' : 'bg-[#0b0e0f]'} lg:bg-black/70 lg:p-8`}>
      <div className="flex min-h-0 w-full flex-1 flex-col overflow-hidden lg:mx-auto lg:max-w-2xl lg:rounded-2xl">
        <div className="sicher-oben bg-[#14191b] text-white">
          <div className="flex items-center gap-2 p-2">
            <div className="mr-auto min-w-0 pl-2 text-lg font-semibold">{titel}</div>
            <Symbol name="Scannen beenden" className="hover:bg-white/15" onClick={zu}><X /></Symbol>
          </div>
        </div>
        <Kamera onCode={onCode} className="min-h-40 flex-1" />
        <div className="sicher-unten max-h-[62%] shrink-0 overflow-y-auto bg-flaeche">{children}</div>
      </div>
    </div>,
    document.body,
  );
}

/** Einen einzelnen Code holen, z. B. für das Feld „Barcode“. */
export function EinzelScan({ titel, zu, onCode }: { titel: string; zu: () => void; onCode: (c: string) => void }) {
  return <ScanFenster titel={titel} zu={zu} onCode={(c) => { onCode(c); zu(); }}><div className="p-3"><Knopf art="neben" className="w-full" onClick={zu}>Abbrechen</Knopf></div></ScanFenster>;
}
