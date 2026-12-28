import { Directory, Encoding, Filesystem } from '@capacitor/filesystem';
import { Share } from '@capacitor/share';
import { speichereInVorschau } from '../demo/speichern';
import { istApp, istDemo } from './supabase';

/** Im Browser: Download. In der App: Teilen-Menü (Speichern, Drucken, Senden). */
export async function gibAus(name: string, inhalt: string | Blob) {
  if (istApp) {
    const data = typeof inhalt === 'string' ? inhalt : await base64(inhalt);
    const { uri } = await Filesystem.writeFile({ path: name, data, directory: Directory.Cache, ...(typeof inhalt === 'string' && { encoding: Encoding.UTF8 }) });
    await Share.share({ title: name, files: [uri] }).catch((e: Error) => { if (!/cancel/i.test(e.message)) throw e; });
    return;
  }
  if (istDemo) return void (await speichereInVorschau(name, inhalt));
  const url = URL.createObjectURL(typeof inhalt === 'string' ? new Blob([inhalt], { type: 'text/csv;charset=utf-8' }) : inhalt);
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 60000);
}
const base64 = (b: Blob) => new Promise<string>((ok, nein) => {
  const r = new FileReader();
  r.onload = () => ok(String(r.result).split(',')[1]);
  r.onerror = () => nein(r.error);
  r.readAsDataURL(b);
});

export async function teileLink(titel: string, url: string): Promise<'geteilt' | 'kopiert' | 'abgebrochen'> {
  if (istApp || (navigator.share && matchMedia('(pointer: coarse)').matches)) {
    try {
      if (istApp) await Share.share({ title: titel, url });
      else await navigator.share({ title: titel, url });
      return 'geteilt';
    } catch (e) {
      if (/abort|cancel/i.test(String(e))) return 'abgebrochen';
    }
  }
  await navigator.clipboard.writeText(url);
  return 'kopiert';
}

export async function teileText(titel: string, inhalt: string): Promise<'geteilt' | 'kopiert' | 'abgebrochen'> {
  try {
    if (istApp) { await Share.share({ title: titel, text: inhalt }); return 'geteilt'; }
    if (navigator.share && matchMedia('(pointer: coarse)').matches) { await navigator.share({ title: titel, text: inhalt }); return 'geteilt'; }
  } catch (e) { if (/abort|cancel/i.test(String(e))) return 'abgebrochen'; }
  await navigator.clipboard.writeText(inhalt);
  return 'kopiert';
}
