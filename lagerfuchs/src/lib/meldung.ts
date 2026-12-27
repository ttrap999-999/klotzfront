export interface Meldung { id: number; text: string; art: 'ok' | 'warnung' | 'fehler'; aktion?: { text: string; tun: () => void } }
type Hoerer = (m: Meldung[]) => void;
let liste: Meldung[] = [];
const hoerer = new Set<Hoerer>();
let n = 0;
const melde_ = () => hoerer.forEach((h) => h(liste));
export function schliesse(id: number) { liste = liste.filter((m) => m.id !== id); melde_(); }
export function melde(text: string, art: Meldung['art'] = 'ok', aktion?: Meldung['aktion']) {
  const id = ++n;
  liste = [...liste.slice(-1), { id, text, art, aktion }];
  melde_();
  setTimeout(() => schliesse(id), art === 'ok' ? 4000 : 8000);
}
export function abonniere(h: Hoerer) { hoerer.add(h); h(liste); return () => { hoerer.delete(h); }; }
