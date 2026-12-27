import { X } from 'lucide-react';
import { type ButtonHTMLAttributes, type FormEvent, type ReactNode, useEffect, useId, useRef, useState, useSyncExternalStore } from 'react';
import { createPortal } from 'react-dom';
import { type Meldung, abonniere, melde, schliesse } from '../lib/meldung';
import { text } from '../lib/supabase';

type Art = 'haupt' | 'neben' | 'leise' | 'gefahr';
const ARTEN: Record<Art, string> = {
  haupt: 'bg-fuchs text-auf-fuchs hover:brightness-110',
  neben: 'border-2 border-tinte bg-flaeche hover:bg-tief',
  leise: 'hover:bg-tief',
  gefahr: 'bg-rot text-auf-rot hover:brightness-110',
};
export const knopf = (art: Art = 'haupt', mehr = '') =>
  `inline-flex min-h-12 items-center justify-center gap-2 rounded-lg px-4 font-semibold active:scale-[.98] disabled:opacity-50 disabled:active:scale-100 ${ARTEN[art]} ${mehr}`;
export function Knopf({ art = 'haupt', className = '', ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { art?: Art }) {
  return <button type="button" {...p} className={knopf(art, className)} />;
}
export function Symbol({ name, className = '', ...p }: ButtonHTMLAttributes<HTMLButtonElement> & { name: string }) {
  return <button type="button" aria-label={name} title={name} {...p} className={`grid size-12 shrink-0 place-items-center rounded-lg hover:bg-tief disabled:opacity-40 ${className}`} />;
}

export function Feld({ titel, hinweis, children }: { titel: string; hinweis?: ReactNode; children: (id: string) => ReactNode }) {
  const id = useId();
  return (
    <div>
      <label htmlFor={id} className="mb-1 block font-semibold">{titel}</label>
      {children(id)}
      {hinweis && <p className="mt-1 text-sm text-leise">{hinweis}</p>}
    </div>
  );
}

export function Kopf({ titel, children, zurueck }: { titel: string; children?: ReactNode; zurueck?: ReactNode }) {
  return (
    <header className="mb-4 flex flex-wrap items-center gap-2">
      {zurueck}
      <h1 className="mr-auto min-w-0 text-3xl leading-tight break-words">{titel}</h1>
      {children}
    </header>
  );
}

export function Leer({ titel, children }: { titel: string; children?: ReactNode }) {
  return (
    <div className="karte flex flex-col items-center gap-3 py-10 text-center">
      <h2 className="text-xl">{titel}</h2>
      {children}
    </div>
  );
}

export function Dialog({ titel, zu, children }: { titel: string; zu: () => void; children: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();
  useEffect(() => { const d = ref.current; if (d && !d.open) d.showModal(); }, []);
  return createPortal(
    <dialog ref={ref} aria-labelledby={id} onCancel={(e) => { e.preventDefault(); zu(); }} onClick={(e) => { if (e.target === ref.current) zu(); }}
      className="max-h-[90dvh] w-[min(34rem,calc(100vw-1.5rem))] overflow-y-auto rounded-2xl bg-flaeche p-0">
      <div className="p-5">
        <div className="mb-3 flex items-start gap-2">
          <h2 id={id} className="mr-auto pt-2 text-2xl leading-tight">{titel}</h2>
          <Symbol name="Schließen" onClick={zu}><X /></Symbol>
        </div>
        {children}
      </div>
    </dialog>,
    document.body,
  );
}

/** Nachfrage vor endgültigen Schritten. `tippen`: Wort, das zur Sicherheit eingegeben werden muss. */
export function Nachfrage({ titel, knopf: k, children, tippen, tun, zu }: { titel: string; knopf: string; children?: ReactNode; tippen?: string; tun: () => unknown; zu: () => void }) {
  const [wort, setWort] = useState('');
  const { laeuft, los } = useAblauf();
  return (
    <Dialog titel={titel} zu={zu}>
      <form onSubmit={(e) => { e.preventDefault(); void los(async () => { await tun(); zu(); }); }}>
        <div className="mb-4 space-y-2">{children}</div>
        {tippen && <div className="mb-4"><Feld titel={`Zur Bestätigung „${tippen}“ eintippen`}>{(id) => <input id={id} className="feld" autoComplete="off" value={wort} onChange={(e) => setWort(e.target.value)} />}</Feld></div>}
        <div className="flex flex-wrap justify-end gap-2">
          <Knopf art="neben" onClick={zu}>Abbrechen</Knopf>
          <Knopf art="gefahr" type="submit" disabled={laeuft || (!!tippen && wort.trim() !== tippen)}>{laeuft ? 'Einen Moment …' : k}</Knopf>
        </div>
      </form>
    </Dialog>
  );
}

/** Führt etwas aus, sperrt solange den Knopf und zeigt Fehler verständlich an. */
export function useAblauf() {
  const [laeuft, setLaeuft] = useState(false);
  const aktiv = useRef(false);
  const los = async (f: () => unknown) => {
    if (aktiv.current) return;
    aktiv.current = true;
    setLaeuft(true);
    try { await f(); } catch (e) { console.warn(e); melde(text(e), 'fehler'); } finally { aktiv.current = false; setLaeuft(false); }
  };
  return { laeuft, los, form: (f: () => unknown) => (e: FormEvent) => { e.preventDefault(); void los(f); } };
}

export function Meldungen() {
  const [liste, setListe] = useState<Meldung[]>([]);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => abonniere(setListe), []);
  // Als „Popover“ neu geöffnet liegt die Meldung immer über offenen Dialogen
  useEffect(() => {
    const p = ref.current;
    if (!p?.showPopover) return;
    if (p.matches(':popover-open')) p.hidePopover();
    if (liste.length) p.showPopover();
  }, [liste]);
  return createPortal(
    <div ref={ref} popover="manual" role="status" aria-live="polite" className="sicher-oben pointer-events-none fixed inset-x-0 top-16 bottom-auto z-[60] m-0 w-auto flex-col items-center gap-2 overflow-visible border-0 bg-transparent px-3 text-inherit open:flex lg:top-4">
      {liste.map((m) => (
        <div key={m.id} className={`pointer-events-auto flex w-full max-w-md items-center gap-2 rounded-xl py-1 pr-1 pl-4 font-medium shadow-lg ${m.art === 'fehler' ? 'bg-rot text-auf-rot' : 'bg-tinte text-grund'}`}>
          <span className="mr-auto py-2">{m.art === 'warnung' && <strong>Achtung: </strong>}{m.text}</span>
          {m.aktion && <button type="button" className="min-h-11 rounded-lg px-3 font-bold underline underline-offset-4" onClick={() => { m.aktion!.tun(); schliesse(m.id); }}>{m.aktion.text}</button>}
          <button type="button" aria-label="Meldung schließen" className="grid size-11 shrink-0 place-items-center" onClick={() => schliesse(m.id)}><X size={18} /></button>
        </div>
      ))}
    </div>,
    document.body,
  );
}

export function Schalter({ titel, an, setze }: { titel: string; an: boolean; setze: (an: boolean) => void }) {
  return (
    <label className="flex min-h-12 cursor-pointer items-center gap-3 font-medium">
      <span className="mr-auto">{titel}</span>
      <input type="checkbox" role="switch" className="peer sr-only" checked={an} onChange={(e) => setze(e.target.checked)} />
      <span aria-hidden className="flex h-8 w-14 rounded-full border-2 border-tinte p-0.5 peer-checked:justify-end peer-checked:border-fuchs peer-checked:bg-fuchs peer-checked:[&>i]:bg-auf-fuchs peer-focus-visible:outline-3 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-fuchs"><i className="block size-6 rounded-full bg-tinte" /></span>
    </label>
  );
}

export function Logo({ size = 32 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" aria-hidden>
      <path fill="#e8590c" d="M6 6 24 18h16L58 6l-3 30-23 24L9 36z" />
      <path fill="#fff" d="m9 36 14-4 9 12 9-12 14 4-23 24z" />
      <path fill="#14191b" d="M32 60 26 53h12z M18 27h8v4h-8z M38 27h8v4h-8z" />
    </svg>
  );
}

const breit = matchMedia('(min-width: 1024px)');
/** PC-Ansicht? Es wird immer nur die passende Ansicht erzeugt. */
export const useBreit = () => useSyncExternalStore((h) => { breit.addEventListener('change', h); return () => breit.removeEventListener('change', h); }, () => breit.matches);
