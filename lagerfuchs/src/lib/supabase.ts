import { Capacitor } from '@capacitor/core';
import { Preferences } from '@capacitor/preferences';
import { createClient } from '@supabase/supabase-js';

export const istApp = Capacitor.isNativePlatform();
/** Vorschau ohne Server (npm run build:demo). Im normalen Bau immer false, der Demo-Code fällt dann weg. */
export const istDemo = import.meta.env.MODE === 'demo';
const url = import.meta.env.VITE_SUPABASE_URL as string | undefined;
const key = import.meta.env.VITE_SUPABASE_KEY as string | undefined;
export const eingerichtet = !!url && !!key && !url.includes('DEIN-PROJEKT') && !key.includes('DEIN_');

/** Adresse der Webseite, auch wenn wir gerade in der App laufen. */
export const webUrl = ((import.meta.env.VITE_WEB_URL as string | undefined) || (istApp ? '' : location.origin + location.pathname)).replace(/\/+$/, '');
export const kontakt = (import.meta.env.VITE_KONTAKT as string | undefined) || '';

// Supabase hängt nach Klick auf einen E-Mail-Link Infos an die Adresse. Vor dem Start der Seiten merken.
const start = new URLSearchParams(location.hash.replace(/^#\/?/, ''));
export const linkFehler = start.get('error_description');
export const istPasswortLink = start.get('type') === 'recovery';
if (linkFehler) history.replaceState(null, '', location.pathname);

export const supabase = createClient(url || 'http://localhost', key || 'fehlt', {
  auth: {
    flowType: 'implicit', // damit E-Mail-Links auch auf einem anderen Gerät funktionieren
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: !istApp,
    ...(istApp && {
      storage: {
        getItem: async (k: string) => (await Preferences.get({ key: k })).value,
        setItem: (k: string, value: string) => Preferences.set({ key: k, value }),
        removeItem: (k: string) => Preferences.remove({ key: k }),
      },
    }),
  },
});

export async function rpc<T>(name: string, args: Record<string, unknown> = {}): Promise<T> {
  const { data, error, status } = await supabase.rpc(name, args);
  if (error) throw new ServerFehler(deutsch(error.message), error.code, status);
  return data as T;
}

export class ServerFehler extends Error {
  code: string;
  status: number;
  constructor(m: string, code = '', status = 0) {
    super(m);
    this.code = code;
    this.status = status;
  }
}

export function deutsch(m: string): string {
  const liste: [RegExp, string][] = [
    [/invalid login credentials/i, 'E-Mail oder Passwort ist falsch.'],
    [/already (been )?registered/i, 'Zu dieser E-Mail gibt es schon ein Konto. Bitte anmelden.'],
    [/email not confirmed/i, 'Bitte bestätige zuerst deine E-Mail-Adresse (Link in der E-Mail).'],
    [/password should be|weak.?password/i, 'Das Passwort ist zu schwach. Nimm mindestens 8 Zeichen.'],
    [/different from the old/i, 'Das neue Passwort muss sich vom alten unterscheiden.'],
    [/rate limit|too many|security purposes/i, 'Zu viele Versuche. Bitte kurz warten.'],
    [/not authorized|sending .*email/i, 'Die E-Mail konnte nicht verschickt werden. In Supabase muss ein eigener E-Mail-Versand (SMTP) eingerichtet werden.'],
    [/validate email|invalid format|is invalid/i, 'Diese E-Mail-Adresse ist ungültig.'],
    [/expired/i, 'Der Link ist abgelaufen. Bitte fordere einen neuen an.'],
    [/failed to fetch|networkerror|load failed|fetch failed/i, 'Keine Verbindung. Bitte prüfe dein Internet.'],
    [/duplicate key.*barcode/i, 'Diesen Barcode hat schon ein anderer Artikel.'],
    [/duplicate key/i, 'Das gibt es schon.'],
    [/violates (check|foreign key)/i, 'Die Angaben sind ungültig.'],
    [/could not find the (function|table)|schema cache/i, 'Die Datenbank ist noch nicht eingerichtet (SQL-Datei in Supabase ausführen).'],
  ];
  return liste.find(([r]) => r.test(m))?.[1] ?? m;
}
export const text = (e: unknown) => deutsch(e instanceof Error ? e.message : String((e as { message?: string })?.message ?? e));
