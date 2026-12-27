import { useLiveQuery } from 'dexie-react-hooks';
import { Camera, ImagePlus, Package } from 'lucide-react';
import { useEffect, useMemo, useRef, useState } from 'react';
import { db } from '../lib/db';
import { useSyncStatus } from '../lib/sync';
import { supabase } from '../lib/supabase';
import { knopf } from './ui';

const laedt = new Set<string>();
let frei = 4; // höchstens vier Fotos gleichzeitig laden
const schlange: (() => void)[] = [];
async function lade(pfad: string) {
  if (laedt.has(pfad)) return;
  laedt.add(pfad);
  if (frei > 0) frei--; else await new Promise<void>((r) => schlange.push(r));
  try {
    const { data } = await supabase.storage.from('fotos').download(pfad);
    if (data) await db().fotos.put({ pfad, daten: await data.arrayBuffer(), typ: data.type || 'image/jpeg' });
  } finally {
    laedt.delete(pfad);
    const n = schlange.shift();
    if (n) n(); else frei++;
  }
}

export function Foto({ pfad, alt = '', className = 'size-14' }: { pfad: string | null; alt?: string; className?: string }) {
  const { verbunden } = useSyncStatus();
  const datei = useLiveQuery(async () => (pfad ? ((await db().fotos.get(pfad)) ?? 'fehlt') : null), [pfad]);
  const url = useMemo(() => (datei && datei !== 'fehlt' ? URL.createObjectURL(new Blob([datei.daten], { type: datei.typ })) : null), [datei]);
  useEffect(() => () => { if (url) URL.revokeObjectURL(url); }, [url]);
  useEffect(() => { if (pfad && datei === 'fehlt' && verbunden) void lade(pfad).catch(() => {}); }, [pfad, datei, verbunden]);
  return (
    <span className={`grid shrink-0 place-items-center overflow-hidden rounded-lg bg-tief text-leise ${className}`}>
      {url ? <img src={url} alt={alt} className="size-full object-cover" /> : <Package aria-hidden className="size-1/2" strokeWidth={1.5} />}
    </span>
  );
}

const touch = matchMedia('(pointer: coarse)').matches;
/** Foto aufnehmen oder auswählen, mit Vorschau. */
export function FotoWahl({ datei, pfad, setze }: { datei: Blob | null; pfad: string | null; setze: (b: Blob) => void }) {
  const [url, setUrl] = useState<string | null>(null);
  const kamera = useRef<HTMLInputElement>(null);
  const galerie = useRef<HTMLInputElement>(null);
  useEffect(() => {
    if (!datei) { setUrl(null); return; }
    const u = URL.createObjectURL(datei);
    setUrl(u);
    return () => URL.revokeObjectURL(u);
  }, [datei]);
  const nimm = (e: React.ChangeEvent<HTMLInputElement>) => { const f = e.target.files?.[0]; if (f) setze(f); e.target.value = ''; };
  return (
    <div className="flex items-center gap-3">
      {url ? <img src={url} alt="Vorschau" className="size-24 shrink-0 rounded-lg object-cover" /> : <Foto pfad={pfad} className="size-24" />}
      <div className="flex flex-1 flex-col gap-2 sm:flex-row">
        {touch && <button type="button" className={knopf('neben')} onClick={() => kamera.current?.click()}><Camera size={20} /> Foto aufnehmen</button>}
        <button type="button" className={knopf('neben')} onClick={() => galerie.current?.click()}><ImagePlus size={20} /> Bild auswählen</button>
      </div>
      <input ref={kamera} type="file" accept="image/*" capture="environment" className="hidden" aria-label="Foto aufnehmen" onChange={nimm} />
      <input ref={galerie} type="file" accept="image/*" className="hidden" aria-label="Bild auswählen" onChange={nimm} />
    </div>
  );
}
