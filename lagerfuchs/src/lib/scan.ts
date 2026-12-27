import { Haptics, ImpactStyle, NotificationType } from '@capacitor/haptics';
import { einstellungen } from './einstellungen';
import { istApp } from './supabase';

const UUID = '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}';
export type Code = { art: 'artikel'; id: string } | { art: 'ort'; id: string } | { art: 'barcode'; code: string };
export const qrArtikel = (id: string) => `LF:A:${id}`;
export const qrOrt = (id: string) => `LF:O:${id}`;

const pruefziffer = (s: string) => {
  let summe = 0;
  for (let i = 0; i < s.length - 1; i++) summe += Number(s[s.length - 2 - i]) * (i % 2 ? 1 : 3);
  return (10 - (summe % 10)) % 10 === Number(s[s.length - 1]);
};
/** US-Codes (UPC, 12 Ziffern) liefern manche Scanner mit, manche ohne führende Null – immer gleich speichern. */
export function normiere(roh: string): string {
  const c = roh.trim();
  return /^\d{12}$/.test(c) && pruefziffer(c) ? `0${c}` : c;
}
export function leseCode(roh: string): Code | null {
  // USB-Scanner mit US-Belegung machen am deutschen PC aus "-" ein "ß" und aus ":" ein "Ö"
  const c = roh.trim();
  const m = new RegExp(`^LF[:Ö]([AO])[:Ö](${UUID})$`, 'i').exec(c.replace(/ß/g, '-'));
  if (m) return { art: m[1].toUpperCase() === 'A' ? 'artikel' : 'ort', id: m[2].toLowerCase() } as Code;
  return c ? { art: 'barcode', code: normiere(c).slice(0, 200) } : null;
}

let audio: AudioContext | null = null;
/** Muss einmal nach einer Berührung aufgerufen werden, sonst bleibt der Ton stumm. */
export function weckeTon() {
  try {
    audio ??= new AudioContext();
    if (audio.state === 'suspended') void audio.resume();
  } catch { /* kein Ton möglich */ }
}
function ton(freq: number, ab: number, dauer: number) {
  if (!audio) return;
  const o = audio.createOscillator();
  const g = audio.createGain();
  const t = audio.currentTime + ab;
  o.type = 'square';
  o.frequency.value = freq;
  g.gain.setValueAtTime(0.12, t);
  g.gain.exponentialRampToValueAtTime(0.001, t + dauer);
  o.connect(g).connect(audio.destination);
  o.start(t);
  o.stop(t + dauer);
}
export function signal(art: 'ok' | 'fehler') {
  const e = einstellungen();
  if (e.ton) {
    weckeTon();
    if (art === 'ok') ton(1760, 0, 0.12);
    else { ton(330, 0, 0.18); ton(220, 0.2, 0.25); }
  }
  if (e.vibration) {
    if (istApp) void (art === 'ok' ? Haptics.impact({ style: ImpactStyle.Heavy }) : Haptics.notification({ type: NotificationType.Error })).catch(() => {});
    else navigator.vibrate?.(art === 'ok' ? 60 : [80, 60, 80]);
  }
}

// ---------- Scan-Empfänger: Der zuletzt geöffnete Bereich bekommt den Code ----------
type Empfaenger = (roh: string) => void;
const stapel: Empfaenger[] = [];
export function empfange(f: Empfaenger, nurSonst = false) {
  if (nurSonst) stapel.unshift(f); // kommt nur dran, wenn keine Seite den Code selbst annimmt
  else stapel.push(f);
  return () => { stapel.splice(stapel.indexOf(f), 1); };
}
export const verteile = (roh: string) => stapel[stapel.length - 1]?.(roh);

/** USB-Handscanner „tippen“ sehr schnell und drücken Enter. So unterscheiden wir sie von Menschen. */
export function handscanner(ziel: (roh: string) => void, jetzt = () => performance.now()) {
  let puffer = '';
  let letzte = 0;
  let feld: HTMLInputElement | null = null;
  let vorher = '';
  return (e: KeyboardEvent) => {
    if (e.ctrlKey || e.altKey || e.metaKey) return;
    const t = jetzt();
    const luecke = t - letzte;
    letzte = t;
    if (e.key === 'Enter' || (e.key === 'Tab' && puffer.length >= 6)) {
      const code = puffer;
      puffer = '';
      if (code.length < 4 || luecke > 100) return;
      e.preventDefault();
      e.stopPropagation();
      if (feld) { // Der Code landete in einem Eingabefeld: dort wieder herausnehmen
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value')!.set!.call(feld, vorher);
        feld.dispatchEvent(new Event('input', { bubbles: true }));
      }
      ziel(code);
      return;
    }
    if (e.key.length !== 1) return;
    if (luecke > 50 || !puffer) {
      puffer = '';
      const z = e.target;
      if (z instanceof HTMLTextAreaElement) return;
      feld = z instanceof HTMLInputElement ? z : null;
      vorher = feld?.value ?? '';
    }
    puffer += e.key;
  };
}
