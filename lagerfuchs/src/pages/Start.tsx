import { type ReactNode, useEffect, useState } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';
import { Feld, Knopf, Logo, useAblauf } from '../components/ui';
import type { Rolle } from '../lib/db';
import { ROLLE } from '../lib/format';
import { useAnmeldung, useWahl } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { abgleichen, useSyncStatus } from '../lib/sync';
import { deutsch, istApp, rpc, supabase, webUrl } from '../lib/supabase';

export function Huelle({ titel, children }: { titel: string; children: ReactNode }) {
  return (
    <main className="sicher-oben sicher-unten mx-auto flex min-h-dvh max-w-md flex-col justify-center px-4 py-8">
      <div aria-hidden className="sicher-oben fixed inset-x-0 top-0 bg-[#14191b]" />
      <div className="mb-6 flex items-center gap-3"><Logo size={48} /><span className="font-eng text-3xl font-bold">Lagerfuchs</span></div>
      <h1 className="mb-4 text-3xl leading-tight">{titel}</h1>
      <div className="space-y-4">{children}</div>
    </main>
  );
}
const wirf = ({ error }: { error: { message: string } | null }) => { if (error) throw new Error(deutsch(error.message)); };
export const EINLADUNG = 'lf-einladung';
const meinName = async () => ((await supabase.auth.getSession()).data.session?.user.user_metadata.name as string | undefined) ?? '';

export function Anmelden({ titel }: { titel?: string }) {
  const [art, setArt] = useState<'an' | 'neu' | 'vergessen'>(titel ? 'neu' : 'an');
  const [w, setW] = useState({ name: '', email: '', pw: '' });
  const [post, setPost] = useState('');
  const { form, laeuft } = useAblauf();
  const s = (k: keyof typeof w) => (e: { target: { value: string } }) => setW({ ...w, [k]: e.target.value });
  const ziel = webUrl ? `${webUrl}/` : undefined;
  if (post) return <Huelle titel="Sieh in dein Postfach"><p>{post}</p><Knopf className="w-full" onClick={() => { setPost(''); setArt('an'); }}>Zur Anmeldung</Knopf></Huelle>;
  return (
    <Huelle titel={titel ?? { an: 'Anmelden', neu: 'Konto erstellen', vergessen: 'Passwort vergessen' }[art]}>
      <form className="karte space-y-4" onSubmit={form(async () => {
        const email = w.email.trim();
        if (art === 'an') wirf(await supabase.auth.signInWithPassword({ email, password: w.pw }));
        if (art === 'neu') {
          if (w.pw.length < 8) throw new Error('Das Passwort braucht mindestens 8 Zeichen.');
          const r = await supabase.auth.signUp({ email, password: w.pw, options: { data: { name: w.name.trim() }, emailRedirectTo: ziel } });
          wirf(r);
          if (r.data.user?.identities?.length === 0) throw new Error('Zu dieser E-Mail gibt es schon ein Konto. Bitte anmelden.');
          if (!r.data.session) setPost(`Wir haben dir eine E-Mail an ${email} geschickt. Öffne den Link darin und melde dich dann an.`);
        }
        if (art === 'vergessen') { wirf(await supabase.auth.resetPasswordForEmail(email, { redirectTo: ziel })); setPost(`Falls es zu ${email} ein Konto gibt, bekommst du einen Link zum Zurücksetzen.`); }
      })}>
        {art === 'neu' && <Feld titel="Dein Name" hinweis="So sehen dich andere im Verlauf.">{(i) => <input id={i} required maxLength={80} autoComplete="name" className="feld" value={w.name} onChange={s('name')} />}</Feld>}
        <Feld titel="E-Mail">{(i) => <input id={i} type="email" required autoComplete="email" className="feld" value={w.email} onChange={s('email')} />}</Feld>
        {art !== 'vergessen' && <Feld titel="Passwort" hinweis={art === 'neu' && 'Mindestens 8 Zeichen.'}>{(i) => <input id={i} type="password" required autoComplete={art === 'neu' ? 'new-password' : 'current-password'} className="feld" value={w.pw} onChange={s('pw')} />}</Feld>}
        <Knopf type="submit" className="w-full" disabled={laeuft}>{laeuft ? 'Einen Moment …' : { an: 'Anmelden', neu: 'Konto erstellen', vergessen: 'Link schicken' }[art]}</Knopf>
      </form>
      <div className="flex flex-col">
        {art !== 'neu' && <Knopf art="leise" onClick={() => setArt('neu')}>Neues Konto erstellen</Knopf>}
        {art !== 'an' && <Knopf art="leise" onClick={() => setArt('an')}>Ich habe schon ein Konto</Knopf>}
        {art === 'an' && <Knopf art="leise" onClick={() => setArt('vergessen')}>Passwort vergessen</Knopf>}
        <Link to="/datenschutz" className="inline-flex min-h-11 items-center justify-center text-sm underline underline-offset-4">Datenschutz</Link>
      </div>
    </Huelle>
  );
}

export function NeuesPasswort({ fertig }: { fertig: () => void }) {
  const [pw, setPw] = useState('');
  const { form, laeuft } = useAblauf();
  return (
    <Huelle titel="Neues Passwort festlegen">
      <form className="karte space-y-4" onSubmit={form(async () => { if (pw.length < 8) throw new Error('Das Passwort braucht mindestens 8 Zeichen.'); wirf(await supabase.auth.updateUser({ password: pw })); melde('Passwort geändert.'); fertig(); })}>
        <Feld titel="Neues Passwort">{(i) => <input id={i} type="password" autoFocus autoComplete="new-password" className="feld" value={pw} onChange={(e) => setPw(e.target.value)} />}</Feld>
        <Knopf type="submit" className="w-full" disabled={laeuft}>Speichern</Knopf>
      </form>
    </Huelle>
  );
}

export function NeuesLager({ erstes }: { erstes?: boolean }) {
  const s = useSyncStatus();
  const nav = useNavigate();
  const { waehle } = useWahl();
  const { abmelden } = useAnmeldung();
  const [name, setName] = useState('');
  const [ich, setIch] = useState('');
  const [link, setLink] = useState('');
  const { form, laeuft } = useAblauf();
  useEffect(() => { void meinName().then((n) => setIch((alt) => alt || n)); }, []);
  if (erstes && !s.bereit)
    return <Huelle titel={s.verbunden ? 'Deine Lager werden geladen …' : 'Keine Verbindung'}><p role="status">{s.verbunden ? 'Einen Moment bitte.' : `Beim ersten Start wird Internet gebraucht. Danach geht alles auch offline.${s.hinweis ? ` (${s.hinweis})` : ''}`}</p>{!s.verbunden && <Knopf onClick={() => void abgleichen()}>Erneut versuchen</Knopf>}</Huelle>;
  return (
    <Huelle titel={erstes ? 'Willkommen! Leg dein Lager an.' : 'Weiteres Lager'}>
      <form className="karte space-y-4" onSubmit={form(async () => { const id = await rpc<string>('lager_erstellen', { p_name: name, p_mein_name: ich }); waehle(id); await abgleichen(); nav('/'); })}>
        <Feld titel="Name des Lagers">{(i) => <input id={i} required maxLength={80} placeholder="z. B. Werkstatt" className="feld" value={name} onChange={(e) => setName(e.target.value)} />}</Feld>
        <Feld titel="Dein Name">{(i) => <input id={i} required maxLength={80} autoComplete="name" className="feld" value={ich} onChange={(e) => setIch(e.target.value)} />}</Feld>
        <Knopf type="submit" className="w-full" disabled={laeuft}>Lager anlegen</Knopf>
      </form>
      <form className="karte space-y-3" onSubmit={(e) => { e.preventDefault(); const t = /[0-9a-f]{64}/.exec(link)?.[0]; if (t) nav(`/einladung/${t}`); else melde('Das ist kein gültiger Einladungslink.', 'fehler'); }}>
        <Feld titel="Du hast einen Einladungslink?">{(i) => <input id={i} placeholder="Link hier einfügen" className="feld" value={link} onChange={(e) => setLink(e.target.value)} />}</Feld>
        <Knopf type="submit" art="neben" className="w-full">Einem Lager beitreten</Knopf>
      </form>
      {erstes ? <Knopf art="leise" className="w-full" onClick={() => void abmelden()}>Abmelden</Knopf> : <Knopf art="leise" className="w-full" onClick={() => nav('/')}>Zurück</Knopf>}
    </Huelle>
  );
}

export function EinladungSeite({ ohneKonto }: { ohneKonto?: boolean }) {
  const { token = '' } = useParams();
  const [info, setInfo] = useState<{ lager: string; rolle: Rolle } | null | undefined>(undefined);
  const [fehler, setFehler] = useState('');
  useEffect(() => {
    if (ohneKonto) localStorage.setItem(EINLADUNG, token); // überlebt Registrierung und E-Mail-Bestätigung
    rpc<{ lager: string; rolle: Rolle } | null>('einladung_ansehen', { p_token: token }).then(setInfo).catch((e: Error) => setFehler(e.message));
  }, [token, ohneKonto]);
  if (fehler) return <Huelle titel="Einladung"><p>{fehler}</p><Knopf onClick={() => location.reload()}>Erneut versuchen</Knopf></Huelle>;
  if (info === undefined) return <Huelle titel="Einladung wird geprüft …"><span /></Huelle>;
  if (!info) return <Huelle titel="Diese Einladung ist nicht mehr gültig"><p>Der Link ist abgelaufen oder wurde schon benutzt. Bitte lass dir einen neuen schicken.</p><Link to="/" className="font-semibold underline" onClick={() => localStorage.removeItem(EINLADUNG)}>Zur Startseite</Link></Huelle>;
  return (
    <>
      {!istApp && /Android|iPhone|iPad/.test(navigator.userAgent) && <a href={`lagerfuchs://einladung/${token}`} className="block bg-tinte p-3 text-center font-semibold text-grund underline">App installiert? Hier in der App öffnen</a>}
      {ohneKonto ? <Anmelden titel={`Tritt „${info.lager}“ bei`} /> : <Beitreten token={token} info={info} />}
    </>
  );
}
function Beitreten({ token, info }: { token: string; info: { lager: string; rolle: Rolle } }) {
  const nav = useNavigate();
  const { waehle } = useWahl();
  const [ich, setIch] = useState('');
  const { form, laeuft } = useAblauf();
  useEffect(() => { void meinName().then((n) => setIch((alt) => alt || n)); }, []);
  return (
    <Huelle titel={`Tritt „${info.lager}“ bei`}>
      <form className="karte space-y-4" onSubmit={form(async () => { const id = await rpc<string>('einladung_annehmen', { p_token: token, p_mein_name: ich }); localStorage.removeItem(EINLADUNG); waehle(id); await abgleichen(); nav('/', { replace: true }); melde(`Willkommen bei „${info.lager}“!`); })}>
        <p>Deine Rolle: <strong>{ROLLE[info.rolle]}</strong></p>
        <Feld titel="Dein Name">{(i) => <input id={i} required maxLength={80} autoComplete="name" className="feld" value={ich} onChange={(e) => setIch(e.target.value)} />}</Feld>
        <Knopf type="submit" className="w-full" disabled={laeuft}>Beitreten</Knopf>
      </form>
      <Knopf art="leise" className="w-full" onClick={() => { localStorage.removeItem(EINLADUNG); nav('/', { replace: true }); }}>Nicht beitreten</Knopf>
    </Huelle>
  );
}

export function NichtEingerichtet() {
  return (
    <Huelle titel="Fast fertig: Datenbank verbinden">
      <ol className="karte list-decimal space-y-2 pl-9"><li>Auf supabase.com ein kostenloses Projekt anlegen.</li><li>Im SQL Editor die Datei <code>supabase/migrations/20260101000000_lagerfuchs.sql</code> ausführen.</li><li>Adresse und öffentlichen Schlüssel als <code>VITE_SUPABASE_URL</code> und <code>VITE_SUPABASE_KEY</code> eintragen und neu bauen.</li></ol>
      <p>Alle Schritte stehen ausführlich in der ANLEITUNG.md.</p>
    </Huelle>
  );
}
