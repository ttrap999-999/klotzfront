import { useLiveQuery } from 'dexie-react-hooks';
import { type ReactNode, createContext, useContext, useEffect, useMemo, useState } from 'react';
import { setzeIch } from './aktionen';
import { type Artikel, type Einkauf, type Inventur, type Kategorie, type Lager, type LagerDb, type Mitglied, type Ort, type Wartend, db, offeneMengen, oeffneDb, runde } from './db';
import { ortName, vergleiche } from './format';
import { starte, stoppe } from './sync';
import { supabase } from './supabase';

// ---------- Anmeldung ----------
export interface Konto { id: string; email: string }
const MERK = 'lf-konto';
const gemerkt = (): Konto | null => { try { return JSON.parse(localStorage.getItem(MERK) ?? 'null'); } catch { return null; } };
interface Anmeldung { konto: Konto | null; bereit: boolean; abmelden: () => Promise<void>; kontoEntfernt: () => Promise<void> }
const AnmeldungKtx = createContext<Anmeldung>(null!);
export const useAnmeldung = () => useContext(AnmeldungKtx);

export function AnmeldungAnbieter({ children }: { children: ReactNode }) {
  const [konto, setKonto] = useState<Konto | null>(null);
  const [bereit, setBereit] = useState(false);
  useEffect(() => {
    const setze = (k: Konto | null) => {
      if (k) { localStorage.setItem(MERK, JSON.stringify(k)); oeffneDb(k.id); } else localStorage.removeItem(MERK);
      setKonto((alt) => (alt?.id === k?.id && alt?.email === k?.email ? alt : k));
      setBereit(true);
    };
    // Offline mit abgelaufener Anmeldung: mit den gespeicherten Daten weiterarbeiten.
    const m = gemerkt();
    if (m && !navigator.onLine) setze(m);
    void supabase.auth.getSession().then(({ data, error }) => {
      if (data.session) setze({ id: data.session.user.id, email: data.session.user.email ?? '' });
      else setze(error ? gemerkt() : navigator.onLine ? null : gemerkt());
    });
    const { data } = supabase.auth.onAuthStateChange((e, s) => {
      if (s) setze({ id: s.user.id, email: s.user.email ?? '' });
      else if (e === 'SIGNED_OUT') setze(null);
    });
    return () => data.subscription.unsubscribe();
  }, []);

  const wert = useMemo<Anmeldung>(() => {
    const aufraeumen = async () => {
      stoppe();
      const d = db();
      await supabase.auth.signOut({ scope: 'local' });
      localStorage.removeItem(MERK);
      localStorage.removeItem('lf-lager');
      setKonto(null);
      await d.delete();
      location.reload(); // alles frisch: keine Daten des alten Kontos im Speicher
    };
    return { konto, bereit, abmelden: aufraeumen, kontoEntfernt: aufraeumen };
  }, [konto, bereit]);
  return <AnmeldungKtx value={wert}>{children}</AnmeldungKtx>;
}

// ---------- Aktuelles Lager ----------
export interface LagerDaten {
  lager: Lager; alleLager: Lager[]; admin: boolean; darf: boolean;
  artikel: Artikel[]; artikelVon: Map<string, Artikel>;
  orte: Ort[]; ortVon: Map<string, Ort>; kategorien: Kategorie[]; kategorieVon: Map<string, Kategorie>;
  einkauf: Einkauf[]; inventuren: Inventur[]; mitglieder: Mitglied[]; ausgang: Wartend[];
}
const LagerKtx = createContext<LagerDaten>(null!);
export const useLager = () => useContext(LagerKtx);
interface Wahl { lagerId: string | null; waehle: (id: string | null) => void }
const WahlKtx = createContext<Wahl>(null!);
export const useWahl = () => useContext(WahlKtx);

/** `ohne` wird gezeigt, solange kein Lager da ist (neu anlegen oder beitreten). */
export function LagerAnbieter({ konto, children, ohne }: { konto: Konto; children: ReactNode; ohne: ReactNode }) {
  const [wunsch, setWunsch] = useState(() => localStorage.getItem('lf-lager'));
  const alleLager = useLiveQuery(() => db().lager.toArray(), [konto.id]);
  const lager = alleLager?.find((l) => l.id === wunsch) ?? alleLager?.[0];
  const id = lager?.id ?? null;
  const geladen = !!alleLager;

  useEffect(() => {
    if (!geladen) return;
    starte(konto.id, id);
    return stoppe;
  }, [konto.id, id, geladen]);

  const wahl = useMemo<Wahl>(() => ({
    lagerId: id,
    waehle: (n) => { if (n) localStorage.setItem('lf-lager', n); else localStorage.removeItem('lf-lager'); setWunsch(n); },
  }), [id]);

  const d = useLiveQuery(async () => {
    if (!id) return null;
    const x: LagerDb = db();
    const [artikel, orte, kategorien, einkauf, inventuren, mitglieder, ausgang] = await Promise.all([
      x.artikel.where('lager_id').equals(id).toArray(), x.orte.where('lager_id').equals(id).toArray(), x.kategorien.where('lager_id').equals(id).toArray(),
      x.einkauf.where('lager_id').equals(id).toArray(), x.inventuren.where('lager_id').equals(id).toArray(), x.mitglieder.where('lager_id').equals(id).toArray(),
      x.ausgang.toArray(),
    ]);
    return { id, artikel, orte, kategorien, einkauf, inventuren, mitglieder, ausgang };
  }, [id, konto.id]);

  const daten = useMemo<LagerDaten | null>(() => {
    if (!d || !lager || d.id !== lager.id) return null;
    const offen = offeneMengen(d.ausgang);
    // Gelöschte Artikel bleiben für den Verlauf nachschlagbar
    const alle = d.artikel.map((a) => (offen.has(a.id) ? { ...a, bestand: Math.max(0, runde(a.bestand + offen.get(a.id)!)) } : a));
    const da = <T extends { geloescht_am: string | null }>(l: T[]) => l.filter((x) => !x.geloescht_am);
    const ich = d.mitglieder.find((m) => m.user_id === konto.id);
    setzeIch(konto.id, ich?.name || konto.email);
    return {
      lager, alleLager: alleLager!, admin: lager.rolle === 'admin', darf: lager.rolle !== 'ansehen',
      artikel: da(alle).sort((a, b) => vergleiche(a.name, b.name)), artikelVon: new Map(alle.map((a) => [a.id, a])),
      orte: da(d.orte).sort((a, b) => vergleiche(ortName(a), ortName(b))), ortVon: new Map(d.orte.map((o) => [o.id, o])),
      kategorien: da(d.kategorien).sort((a, b) => vergleiche(a.name, b.name)), kategorieVon: new Map(d.kategorien.map((k) => [k.id, k])),
      einkauf: da(d.einkauf), inventuren: da(d.inventuren).sort((a, b) => b.gestartet_am.localeCompare(a.gestartet_am)),
      mitglieder: d.mitglieder.sort((a, b) => vergleiche(a.name, b.name)), ausgang: d.ausgang,
    };
  }, [d, lager, alleLager, konto.id, konto.email]);

  return (
    <WahlKtx value={wahl}>
      {daten ? <LagerKtx value={daten}>{children}</LagerKtx> : geladen && !id ? ohne : null}
    </WahlKtx>
  );
}
