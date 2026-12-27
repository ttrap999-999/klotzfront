import { CloudOff, History, House, LayoutGrid, Loader, Package, RefreshCw, ScanLine, Settings, ShoppingCart, ClipboardCheck, MapPin, QrCode, FileSpreadsheet, Users, Tags } from 'lucide-react';
import { useEffect } from 'react';
import { Link, NavLink, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { zahl, zustand } from '../lib/format';
import { useLager, useWahl } from '../lib/kontext';
import { empfange, handscanner, verteile, weckeTon } from '../lib/scan';
import { useSyncStatus } from '../lib/sync';
import { Logo } from './ui';

export const MENUE = [
  { zu: '/orte', name: 'Lagerplätze', icon: MapPin }, { zu: '/kategorien', name: 'Kategorien', icon: Tags }, { zu: '/etiketten', name: 'Etiketten', icon: QrCode },
  { zu: '/inventur', name: 'Inventur', icon: ClipboardCheck }, { zu: '/verlauf', name: 'Verlauf', icon: History }, { zu: '/daten', name: 'Import & Export', icon: FileSpreadsheet },
  { zu: '/team', name: 'Team', icon: Users }, { zu: '/einstellungen', name: 'Einstellungen', icon: Settings },
];

export function SyncAnzeige() {
  const s = useSyncStatus();
  const { ausgang } = useLager();
  const fehler = ausgang.filter((w) => w.fehler).length;
  const offen = ausgang.length - fehler;
  const [Icon, t] = fehler ? [CloudOff, `${fehler} nicht übertragen`] : !s.verbunden ? [CloudOff, offen ? `Offline · ${offen} warten` : 'Offline'] : offen ? [Loader, `${offen} werden übertragen`] : [RefreshCw, 'Alles aktuell'];
  return (
    <Link to="/abgleich" className={`inline-flex min-h-11 items-center gap-2 rounded-lg px-2 text-sm font-semibold ${fehler ? 'bg-rot text-auf-rot' : ''}`}>
      <Icon size={18} aria-hidden /> <span role="status">{t}</span>
    </Link>
  );
}
function LagerWahl() {
  const { lager, alleLager } = useLager();
  const { waehle } = useWahl();
  const nav = useNavigate();
  return (
    <select aria-label="Lager wechseln" className="min-h-11 min-w-0 flex-1 truncate rounded-lg bg-transparent font-eng text-xl font-bold [&>option]:bg-[#14191b] [&>option]:text-white" value={lager.id}
      onChange={(e) => { if (e.target.value === '+') nav('/neu'); else { waehle(e.target.value); nav('/'); } }}>
      {alleLager.map((l) => <option key={l.id} value={l.id}>{l.name}</option>)}
      <option value="+">+ Weiteres Lager …</option>
    </select>
  );
}

export function Layout() {
  const nav = useNavigate();
  const { pathname } = useLocation();
  const { artikel, einkauf } = useLager();
  const knapp = artikel.filter((a) => zustand(a) !== 'ok').length + einkauf.filter((e) => !e.erledigt).length;

  useEffect(() => {
    const taste = handscanner(verteile);
    window.addEventListener('keydown', taste, true);
    window.addEventListener('pointerdown', weckeTon);
    // Handscanner funktioniert auf jeder Seite: ohne eigenen Empfänger geht es zur Scan-Seite
    const weg = empfange((c) => nav(`/scan?code=${encodeURIComponent(c)}`), true);
    return () => { window.removeEventListener('keydown', taste, true); window.removeEventListener('pointerdown', weckeTon); weg(); };
  }, [nav]);
  useEffect(() => { window.scrollTo(0, 0); }, [pathname]);

  const seite = 'flex min-h-11 items-center gap-3 rounded-lg px-3 font-medium hover:bg-white/10 aria-[current=page]:bg-white aria-[current=page]:text-[#14191b]';
  const unten = 'flex min-h-16 flex-col items-center justify-center gap-0.5 text-xs font-semibold text-leise aria-[current=page]:text-tinte aria-[current=page]:[&>svg]:stroke-[2.75]';
  const zahlKnapp = knapp > 0 && <span className="rounded-full bg-fuchs px-2 text-sm font-bold text-auf-fuchs">{zahl(knapp)}</span>;
  return (
    <div className="lg:grid lg:min-h-dvh lg:grid-cols-[15rem_1fr]">
      <aside className="hidden bg-[#14191b] text-white lg:block">
        <div className="sticky top-0 flex h-dvh flex-col gap-1 overflow-y-auto p-3">
          <div className="mb-2 flex items-center gap-2"><Logo /><LagerWahl /></div>
          <NavLink to="/scan" className="mb-2 flex min-h-14 items-center justify-center gap-2 rounded-xl bg-[#ff8b42] text-lg font-bold text-[#1c0d02]"><ScanLine /> Scannen</NavLink>
          <nav aria-label="Hauptmenü" className="flex flex-col gap-0.5">
            <NavLink to="/" end className={seite}><House size={20} /> Übersicht</NavLink>
            <NavLink to="/einkauf" className={seite}><ShoppingCart size={20} /> <span className="mr-auto">Einkaufsliste</span>{zahlKnapp}</NavLink>
            {MENUE.map((m) => <NavLink key={m.zu} to={m.zu} className={seite}><m.icon size={20} /> {m.name}</NavLink>)}
          </nav>
          <div className="mt-auto"><SyncAnzeige /></div>
        </div>
      </aside>
      <div className="min-w-0">
        <header className="sicher-oben sticky top-0 z-20 bg-[#14191b] text-white lg:hidden">
          <div className="flex items-center gap-2 px-3 py-1"><Link to="/" aria-label="Zur Übersicht"><Logo size={30} /></Link><LagerWahl /><SyncAnzeige /></div>
        </header>
        <main className="mx-auto max-w-7xl px-4 pt-4 pb-36 lg:px-8 lg:pt-8 lg:pb-12"><Outlet /></main>
      </div>
      <nav aria-label="Hauptmenü" className="sicher-unten fixed inset-x-0 bottom-0 z-20 border-t border-linie bg-flaeche lg:hidden">
        <div className="mx-auto grid max-w-lg grid-cols-[1fr_1fr_6rem_1fr_1fr]">
          <NavLink to="/" end className={unten}><House /> Übersicht</NavLink>
          <NavLink to="/artikel" className={unten}><Package /> Artikel</NavLink>
          <Link to="/scan" aria-label="Scannen" className="relative -mt-8 grid size-24 place-items-center self-start rounded-full border-4 border-flaeche bg-fuchs text-auf-fuchs active:scale-95"><ScanLine size={44} strokeWidth={2.25} /></Link>
          <NavLink to="/einkauf" className={unten}><span className="relative"><ShoppingCart />{knapp > 0 && <span className="absolute -top-2 left-3 min-w-5 rounded-full bg-rot px-1 text-center text-xs leading-5 font-bold text-auf-rot">{knapp}</span>}</span> Einkauf</NavLink>
          <NavLink to="/mehr" className={unten}><LayoutGrid /> Mehr</NavLink>
        </div>
      </nav>
    </div>
  );
}
