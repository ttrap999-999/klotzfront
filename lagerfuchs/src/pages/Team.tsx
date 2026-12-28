import { Copy, Link2, Share2, Trash2, UserMinus } from 'lucide-react';
import { useCallback, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Dialog, Feld, Knopf, Kopf, Nachfrage, Symbol, useAblauf } from '../components/ui';
import type { Mitglied, Rolle } from '../lib/db';
import { teileLink } from '../lib/dateien';
import { ROLLE, zeit } from '../lib/format';
import { useAnmeldung, useLager } from '../lib/kontext';
import { melde } from '../lib/meldung';
import { abgleichen, useSyncStatus } from '../lib/sync';
import { istDemo, rpc, supabase, webUrl } from '../lib/supabase';

interface Einladung { id: string; token: string; rolle: Rolle; laeuft_ab: string; max_nutzungen: number; genutzt: number }
const linkVon = (t: string) => (webUrl ? `${webUrl}/#/einladung/${t}` : `lagerfuchs://einladung/${t}`);
const ERKLAERUNG: Record<Rolle, string> = {
  mitarbeiter: 'Scannen, buchen, Artikel und Plätze anlegen, zählen', ansehen: 'Alles sehen, nichts ändern', admin: 'Alles, auch löschen, Inventur abschließen und Team verwalten',
};

export function Team() {
  const { lager, mitglieder, admin } = useLager();
  const { konto } = useAnmeldung();
  const { verbunden } = useSyncStatus();
  const nav = useNavigate();
  const { los, laeuft } = useAblauf();
  const [einladungen, setEinladungen] = useState<Einladung[]>([]);
  const [neu, setNeu] = useState(false);
  const [zeige, setZeige] = useState<Einladung | null>(null);
  const [weg, setWeg] = useState<Mitglied | null>(null);
  const lade = useCallback(async () => {
    if (!admin || !verbunden) return;
    const { data } = await supabase.from('einladungen').select('*').eq('lager_id', lager.id).gt('laeuft_ab', new Date().toISOString()).order('erstellt_am', { ascending: false });
    setEinladungen(((data ?? []) as Einladung[]).filter((e) => e.genutzt < e.max_nutzungen));
  }, [admin, lager.id, verbunden]);
  useEffect(() => { void lade(); }, [lade, mitglieder.length]);
  return (
    <div className="mx-auto max-w-3xl">
      <Kopf titel="Team">{admin && <Knopf disabled={!verbunden} onClick={() => setNeu(true)}><Link2 size={20} /> Einladen</Knopf>}</Kopf>
      {!verbunden && <p className="karte mb-4">Zum Verwalten des Teams brauchst du Internet.</p>}
      <ul className="space-y-2">{mitglieder.map((m) => {
        const ich = m.user_id === konto?.id;
        return (
          <li key={m.user_id} className="karte flex flex-wrap items-center gap-3 !py-2">
            <span className="min-w-40 flex-1"><strong className="block">{m.name || m.email}{ich && ' (du)'}</strong><span className="block text-sm break-all text-leise">{m.email}</span></span>
            {admin ? (
              <select aria-label={`Rolle von ${m.name}`} className="feld !w-auto" disabled={!verbunden || laeuft} value={m.rolle} onChange={(e) => { const r = e.target.value; void los(async () => { await rpc('mitglied_rolle', { p_lager: lager.id, p_user: m.user_id, p_rolle: r }); await abgleichen(); melde('Rolle geändert.'); }); }}>
                {Object.entries(ROLLE).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </select>
            ) : <span className="font-semibold">{ROLLE[m.rolle]}</span>}
            {(admin || ich) && <Symbol name={ich ? 'Lager verlassen' : `${m.name} entfernen`} disabled={!verbunden} onClick={() => setWeg(m)}><UserMinus size={20} /></Symbol>}
          </li>
        );
      })}</ul>
      {admin && !!einladungen.length && (
        <section className="mt-6">
          <h2 className="mb-2 text-2xl">Offene Einladungen</h2>
          <ul className="space-y-2">{einladungen.map((e) => (
            <li key={e.id} className="karte flex items-center gap-2 !py-2">
              <span className="flex-1"><strong className="block">{ROLLE[e.rolle]}</strong><span className="text-sm">gültig bis {zeit(e.laeuft_ab)} · {e.genutzt} von {e.max_nutzungen} benutzt</span></span>
              <Knopf art="neben" onClick={() => setZeige(e)}>Link</Knopf>
              <Symbol name="Einladung löschen" onClick={() => void los(async () => { await rpc('einladung_loeschen', { p_id: e.id }); await lade(); })}><Trash2 size={20} /></Symbol>
            </li>
          ))}</ul>
        </section>
      )}
      {neu && <NeueEinladung zu={() => setNeu(false)} fertig={(e) => { setNeu(false); setZeige(e); void lade(); }} />}
      {zeige && <LinkDialog e={zeige} zu={() => setZeige(null)} />}
      {weg && (
        <Nachfrage titel={weg.user_id === konto?.id ? `„${lager.name}“ verlassen?` : `${weg.name || weg.email} entfernen?`} knopf={weg.user_id === konto?.id ? 'Lager verlassen' : 'Entfernen'} zu={() => setWeg(null)}
          tun={async () => { const ich = weg.user_id === konto?.id; await rpc('mitglied_entfernen', { p_lager: lager.id, p_user: weg.user_id }); await abgleichen(); if (ich) nav('/'); }}>
          <p>Der Zugriff auf dieses Lager endet sofort. Die Buchungen bleiben im Verlauf.</p>
        </Nachfrage>
      )}
    </div>
  );
}

function NeueEinladung({ zu, fertig }: { zu: () => void; fertig: (e: Einladung) => void }) {
  const { lager } = useLager();
  const [rolle, setRolle] = useState<Rolle>('mitarbeiter');
  const [tage, setTage] = useState('7');
  const [n, setN] = useState('1');
  const { form, laeuft } = useAblauf();
  return (
    <Dialog titel="Jemanden einladen" zu={zu}>
      <form className="space-y-4" onSubmit={form(async () => fertig(await rpc<Einladung>('einladung_erstellen', { p_lager: lager.id, p_rolle: rolle, p_tage: Number(tage), p_nutzungen: Number(n) })))}>
        <fieldset className="space-y-2"><legend className="mb-1 font-semibold">Rolle</legend>
          {(Object.keys(ERKLAERUNG) as Rolle[]).map((r) => <label key={r} className="flex min-h-14 cursor-pointer items-center gap-3 rounded-lg border-2 border-linie px-3 py-2 has-checked:border-fuchs"><input type="radio" name="rolle" className="size-5 accent-fuchs" checked={rolle === r} onChange={() => setRolle(r)} /><span><strong className="block">{ROLLE[r]}</strong><span className="text-sm">{ERKLAERUNG[r]}</span></span></label>)}
        </fieldset>
        <div className="grid grid-cols-2 gap-3">
          <Feld titel="Gültig">{(i) => <select id={i} className="feld" value={tage} onChange={(e) => setTage(e.target.value)}><option value="1">1 Tag</option><option value="7">7 Tage</option><option value="30">30 Tage</option></select>}</Feld>
          <Feld titel="Für">{(i) => <select id={i} className="feld" value={n} onChange={(e) => setN(e.target.value)}><option value="1">1 Person</option><option value="5">bis 5 Personen</option><option value="25">bis 25 Personen</option></select>}</Feld>
        </div>
        <Knopf type="submit" disabled={laeuft} className="w-full">Link erstellen</Knopf>
      </form>
    </Dialog>
  );
}

function LinkDialog({ e, zu }: { e: Einladung; zu: () => void }) {
  const { lager } = useLager();
  const { los } = useAblauf();
  const link = linkVon(e.token);
  const [qr, setQr] = useState('');
  useEffect(() => { void import('qrcode').then((q) => q.default.toDataURL(link, { margin: 2, width: 480 })).then(setQr); }, [link]);
  return (
    <Dialog titel="Einladungslink" zu={zu}>
      <div className="space-y-4 text-center">
        {qr && <img src={qr} alt="QR-Code mit dem Einladungslink" className="mx-auto size-56 rounded-lg" />}
        <p className="rounded-lg bg-tief p-3 text-left text-sm break-all select-all">{link}</p>
        <div className="grid grid-cols-2 gap-2">
          <Knopf art="neben" onClick={() => void los(async () => { await navigator.clipboard.writeText(link); melde('Link kopiert.'); })}><Copy size={20} /> Kopieren</Knopf>
          <Knopf onClick={() => void los(async () => { if ((await teileLink(`Einladung zu „${lager.name}“ in Lagerfuchs`, link)) === 'kopiert') melde('Link kopiert.'); })}><Share2 size={20} /> Teilen</Knopf>
        </div>
        {istDemo && <p className="font-semibold">In der Vorschau führt der Link noch nirgendwohin.</p>}
        <p className="text-sm">Rolle: {ROLLE[e.rolle]}. Wer den Link hat, kann beitreten – schick ihn nur an die richtige Person.</p>
      </div>
    </Dialog>
  );
}
