import { useSyncExternalStore } from 'react';

export interface Einstellungen { design: 'auto' | 'hell' | 'dunkel'; ton: boolean; vibration: boolean; ablaufTage: number; serie: boolean; kamera: string }
const standard: Einstellungen = { design: 'auto', ton: true, vibration: true, ablaufTage: 30, serie: false, kamera: '' };
let wert: Einstellungen = standard;
try { wert = { ...standard, ...JSON.parse(localStorage.getItem('lf-einstellungen') ?? '{}') }; } catch { /* beschädigt: Standard nehmen */ }
const hoerer = new Set<() => void>();
const dunkelSystem = matchMedia('(prefers-color-scheme: dark)');

function wendeAn() {
  const rahmen = import.meta.env.MODE === 'demo' ? document.documentElement.dataset.theme : undefined; // die Vorschau folgt dem Rahmen, in dem sie läuft
  const dunkel = wert.design === 'dunkel' || (wert.design === 'auto' && (rahmen ? rahmen === 'dark' : dunkelSystem.matches));
  document.documentElement.classList.toggle('dark', dunkel);
  document.querySelector('meta[name=theme-color]')?.setAttribute('content', dunkel ? '#0e1213' : '#14191b');
}
wendeAn();
dunkelSystem.addEventListener('change', wendeAn);
if (import.meta.env.MODE === 'demo') new MutationObserver(wendeAn).observe(document.documentElement, { attributeFilter: ['data-theme'] });

export const einstellungen = () => wert;
export function aendere(e: Partial<Einstellungen>) {
  wert = { ...wert, ...e };
  localStorage.setItem('lf-einstellungen', JSON.stringify(wert));
  wendeAn();
  hoerer.forEach((h) => h());
}
export const useEinstellungen = () => useSyncExternalStore((h) => { hoerer.add(h); return () => { hoerer.delete(h); }; }, einstellungen);
