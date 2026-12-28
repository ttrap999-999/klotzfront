import { LogOut, RefreshCw, Trash2 } from 'lucide-react';
import { type ReactNode, useState } from 'react';
import { Link } from 'react-router-dom';
import { Feld, Knopf, Kopf, Nachfrage, Schalter, useAblauf } from '../components/ui';
import type { Wartend } from '../lib/db';
import { type Einstellungen as Werte, aendere, useEinstellungen } from '../lib/einstellungen';
import { ART, mitVorzeichen, zeit } from '../lib/format';
import { useAnmeldung, useLager, useWahl } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { signal } from '../lib/scan';
import { abgleichen, erneut, useSyncStatus, verwerfen } from '../lib/sync';
import { deutsch, istDemo, kontakt, rpc, supabase } from '../lib/supabase';

const Block = ({ titel, children }: { titel: string; children: ReactNode }) => <section className="karte space-y-3"><h2 className="text-2xl">{titel}</h2>{children}</section>;

async function loescheFotos(lager: string) {
  for (;;) {
    const { data, error } = await supabase.storage.from('fotos').list(lager, { limit: 100 });
    if (error) throw error;
    if (!data.length) return;
    const r = await supabase.storage.from('fotos').remove(data.map((f) => `${lager}/${f.name}`));
    if (r.error) throw r.error;
    if (!r.data.length) throw new Error('Die Fotos konnten nicht gelöscht werden.');
  }
}

export function EinstellungenSeite() {
  const e = useEinstellungen();
  const { lager, mitglieder, admin, ausgang } = useLager();
  const { konto, abmelden, kontoEntfernt } = useAnmeldung();
  const { waehle } = useWahl();
  const { verbunden } = useSyncStatus();
  const [name, setName] = useState(mitglieder.find((m) => m.user_id === konto?.id)?.name ?? '');
  const [lagerName, setLagerName] = useState(lager.name);
  const [pw, setPw] = useState('');
  const [frage, setFrage] = useState<'abmelden' | 'lager' | 'konto' | null>(null);
  const { form, laeuft } = useAblauf();
  const zeile = 'flex items-end gap-2 [&>div]:flex-1';
  return (
    <div className="mx-auto max-w-2xl space-y-4">
      <Kopf titel="Einstellungen" />
      <Block titel="Dieses Gerät">
        <Feld titel="Aussehen">{(i) => <select id={i} className="feld" value={e.design} onChange={(x) => aendere({ design: x.target.value as Werte['design'] })}><option value="auto">Wie das Gerät</option><option value="hell">Hell</option><option value="dunkel">Dunkel</option></select>}</Feld>
        <Schalter titel="Ton beim Scannen" an={e.ton} setze={(ton) => { aendere({ ton }); if (ton) signal('ok'); }} />
        <Schalter titel="Vibration beim Scannen" an={e.vibration} setze={(vibration) => { aendere({ vibration }); if (vibration) signal('ok'); }} />
        <Feld titel="Vor Ablaufdatum warnen">{(i) => <select id={i} className="feld" value={e.ablaufTage} onChange={(x) => aendere({ ablaufTage: Number(x.target.value) })}>{[7, 14, 30, 60, 90].map((t) => <option key={t} value={t}>{t} Tage vorher</option>)}</select>}</Feld>
      </Block>
      {!verbunden && <p className="karte">Die folgenden Einstellungen brauchen Internet.</p>}
      {admin && (
        <Block titel="Lager">
          <form className={zeile} onSubmit={form(async () => { if (!lagerName.trim()) throw new Error('Bitte einen Namen eingeben.'); await rpc('lager_umbenennen', { p_lager: lager.id, p_name: lagerName }); await abgleichen(); melde('Gespeichert.'); })}>
            <Feld titel="Name des Lagers">{(i) => <input id={i} maxLength={80} className="feld" value={lagerName} onChange={(x) => setLagerName(x.target.value)} />}</Feld><Knopf type="submit" art="neben" disabled={!verbunden || laeuft}>Speichern</Knopf>
          </form>
          <Knopf art="leise" className="text-rot" disabled={!verbunden} onClick={() => setFrage('lager')}><Trash2 size={20} /> Lager löschen</Knopf>
        </Block>
      )}
      <Block titel="Mein Konto">
        <p className="break-all">Angemeldet als <strong>{konto?.email}</strong></p>
        <form className={zeile} onSubmit={form(async () => { if (!name.trim()) throw new Error('Bitte einen Namen eingeben.'); await rpc('mein_name', { p_name: name }); await abgleichen(); melde('Gespeichert.'); })}>
          <Feld titel="Mein Name">{(i) => <input id={i} maxLength={80} autoComplete="name" className="feld" value={name} onChange={(x) => setName(x.target.value)} />}</Feld><Knopf type="submit" art="neben" disabled={!verbunden || laeuft}>Speichern</Knopf>
        </form>
        {!istDemo && <form className={zeile} onSubmit={form(async () => { if (pw.length < 8) throw new Error('Das Passwort braucht mindestens 8 Zeichen.'); const { error } = await supabase.auth.updateUser({ password: pw }); if (error) throw new Error(deutsch(error.message)); setPw(''); melde('Passwort geändert.'); })}>
          <Feld titel="Neues Passwort">{(i) => <input id={i} type="password" autoComplete="new-password" className="feld" value={pw} onChange={(x) => setPw(x.target.value)} />}</Feld><Knopf type="submit" art="neben" disabled={!verbunden || laeuft}>Ändern</Knopf>
        </form>}
        <div className="flex flex-wrap gap-2"><Knopf art="neben" onClick={() => setFrage('abmelden')}><LogOut size={20} /> Abmelden</Knopf><Knopf art="leise" className="text-rot" disabled={!verbunden} onClick={() => setFrage('konto')}><Trash2 size={20} /> Konto und Daten löschen</Knopf></div>
      </Block>
      <p className="text-center"><Link to="/datenschutz" className="inline-flex min-h-11 items-center font-semibold underline underline-offset-4">Datenschutz</Link></p>
      {frage === 'abmelden' && <Nachfrage titel="Abmelden?" knopf={ausgang.length ? 'Trotzdem abmelden' : 'Abmelden'} zu={() => setFrage(null)} tun={abmelden}>{ausgang.length ? <p><strong>{ausgang.length} Änderungen sind noch nicht übertragen und gehen dabei verloren.</strong> Warte besser, bis oben „Alles aktuell“ steht.</p> : <p>Die Daten auf diesem Gerät werden entfernt. Auf dem Server bleibt alles erhalten.</p>}</Nachfrage>}
      {frage === 'lager' && (
        <Nachfrage titel={`Lager „${lager.name}“ löschen?`} knopf="Endgültig löschen" tippen={lager.name} zu={() => setFrage(null)} tun={async () => { await loescheFotos(lager.id); await rpc('lager_loeschen', { p_lager: lager.id }); waehle(null); await abgleichen(); }}>
          <p>Alle Artikel, Fotos und Buchungen werden für das ganze Team gelöscht. Das lässt sich nicht rückgängig machen.</p><p>Tipp: Vorher unter „Import & Export“ sichern.</p>
        </Nachfrage>
      )}
      {frage === 'konto' && (
        <Nachfrage titel="Konto und Daten löschen?" knopf="Konto endgültig löschen" tippen="LÖSCHEN" zu={() => setFrage(null)} tun={async () => {
          const v = await rpc<{ wird_geloescht: { id: string }[]; blockiert: { name: string }[] }>('konto_vorschau');
          if (v.blockiert.length) throw new Error(`Bitte ernenne zuerst einen anderen Admin für: ${v.blockiert.map((x) => x.name).join(', ')}`);
          for (const l of v.wird_geloescht) await loescheFotos(l.id);
          await rpc('konto_loeschen');
          await kontoEntfernt();
        }}>
          <p>Dein Konto wird sofort gelöscht. Lager, in denen du allein bist, werden mit allen Artikeln und Fotos entfernt.</p><p>In gemeinsamen Lagern bleiben deine Buchungen ohne deinen Namen erhalten.</p>
        </Nachfrage>
      )}
    </div>
  );
}

export function Abgleich() {
  const s = useSyncStatus();
  const { ausgang, artikelVon, alleLager } = useLager();
  const { los, laeuft } = useAblauf();
  const [weg, setWeg] = useState<Wartend | null>(null);
  const beschreibe = ({ op }: Wartend) => {
    const a = 'artikel_id' in op ? (artikelVon.get(op.artikel_id)?.name ?? 'Artikel') : '';
    if (op.typ === 'buchen') return `${ART[op.art]}: ${a} ${mitVorzeichen(op.menge)}`;
    if (op.typ === 'zaehlen') return `Zählung: ${a} = ${op.ist}`;
    if (op.typ === 'foto') return `Foto: ${a}`;
    return `${{ artikel: 'Artikel', orte: 'Lagerplatz', kategorien: 'Kategorie', einkauf: 'Einkaufsliste', inventuren: 'Inventur' }[op.tabelle]} ${op.werte.geloescht_am ? 'löschen' : op.neu ? 'anlegen' : 'ändern'}${op.werte.name ? `: ${op.werte.name as string}` : op.tabelle === 'artikel' ? `: ${artikelVon.get(op.id)?.name ?? ''}` : ''}`;
  };
  return (
    <div className="mx-auto max-w-2xl">
      <Kopf titel="Abgleich"><Knopf art="neben" disabled={s.laeuft || laeuft} onClick={() => void los(abgleichen)}><RefreshCw size={20} /> Jetzt abgleichen</Knopf></Kopf>
      <div className="karte mb-4">
        <p className="text-lg font-semibold">{s.verbunden ? 'Verbunden' : 'Offline – du kannst normal weiterarbeiten'}</p>
        <p>{s.letzter ? `Zuletzt abgeglichen: ${zeit(new Date(s.letzter).toISOString())}` : 'Seit dem Start noch nicht abgeglichen.'}</p>
        {!s.verbunden && s.hinweis && <p className="text-sm text-leise">{s.hinweis}</p>}
      </div>
      <h2 className="mb-2 text-2xl">Wartende Änderungen</h2>
      {!ausgang.length && <p className="karte">Alles ist übertragen.</p>}
      <ul className="space-y-2">{ausgang.map((w) => (
        <li key={w.seq} className="karte !py-3">
          <strong className="block">{beschreibe(w)}</strong><span className="text-sm text-leise">{zeit(w.erstellt)} · {alleLager.find((l) => l.id === w.lager_id)?.name ?? 'Lager ohne Zugriff'}</span>
          {w.fehler && <><p className="font-semibold text-rot">{w.fehler}</p><div className="mt-2 flex gap-2"><Knopf art="neben" disabled={laeuft} onClick={() => void los(() => erneut(w.seq))}>Erneut versuchen</Knopf><Knopf art="leise" onClick={() => setWeg(w)}>Verwerfen</Knopf></div></>}
        </li>
      ))}</ul>
      {weg && <Nachfrage titel="Änderung verwerfen?" knopf="Verwerfen" zu={() => setWeg(null)} tun={() => verwerfen(weg)}><p>„{beschreibe(weg)}“ wird nicht übertragen und auf diesem Gerät zurückgenommen.</p></Nachfrage>}
    </div>
  );
}

export function Datenschutz() {
  return (
    <div className="mx-auto max-w-2xl space-y-4 p-4">
      <Kopf titel="Datenschutz" />
      <div className="karte space-y-3 [&_h2]:pt-2 [&_h2]:text-xl">
        {kontakt && <><h2 className="!pt-0">Verantwortlich</h2><p>{kontakt}</p></>}
        <h2>Welche Daten werden gespeichert?</h2><p>E-Mail-Adresse, Passwort (nur verschlüsselt), der von dir gewählte Name sowie alles, was du im Lager einträgst: Artikel, Fotos, Lagerplätze, Buchungen mit Zeitpunkt und Name, Inventuren und Einkaufslisten.</p>
        <h2>Wer sieht sie?</h2><p>Nur die Mitglieder deines Lagers. Die Daten liegen beim Dienstleister Supabase, der sie im Auftrag speichert. Es gibt keine Werbung und kein Tracking.</p>
        <h2>Kamera</h2><p>Das Kamerabild wird zum Scannen nur auf deinem Gerät ausgewertet. Übertragen werden nur Fotos, die du selbst einem Artikel hinzufügst.</p>
        <h2>Auf deinem Gerät</h2><p>Damit die App offline funktioniert, liegt eine Kopie der Lagerdaten auf dem Gerät. Beim Abmelden wird sie entfernt.</p>
        <h2>Löschen</h2><p>Unter Einstellungen › „Konto und Daten löschen“ kannst du dein Konto jederzeit selbst löschen. In gemeinsamen Lagern bleiben Buchungen ohne deinen Namen erhalten.</p>
      </div>
      <p className="text-center"><Link to="/" className="inline-flex min-h-11 items-center font-semibold underline underline-offset-4">Zurück zu Lagerfuchs</Link></p>
    </div>
  );
}
