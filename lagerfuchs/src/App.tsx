import { App as Native } from '@capacitor/app';
import { Component, type ReactNode, useEffect, useState } from 'react';
import { HashRouter, MemoryRouter, Route, Routes, useLocation, useNavigate } from 'react-router-dom';
import { useRegisterSW } from 'virtual:pwa-register/react';
import { Layout } from './components/Layout';
import { Knopf, Leer, Meldungen, knopf } from './components/ui';
import { AnmeldungAnbieter, LagerAnbieter, useAnmeldung } from './lib/kontext';
import { melde } from './lib/meldung';
import { deutsch, eingerichtet, istApp, istDemo, istPasswortLink, linkFehler } from './lib/supabase';
import { DemoEnde } from './demo/teile';
import { ArtikelDetail } from './pages/ArtikelDetail';
import { ArtikelForm } from './pages/ArtikelForm';
import { ArtikelSeite } from './pages/ArtikelListe';
import { Daten } from './pages/Daten';
import { Abgleich, Datenschutz, EinstellungenSeite } from './pages/Einstellungen';
import { EinkaufSeite } from './pages/Einkauf';
import { Etiketten } from './pages/Etiketten';
import { InventurDetail, InventurListe } from './pages/Inventur';
import { ScanSeite } from './pages/Scan';
import { Kategorien, Mehr, Orte } from './pages/Stammdaten';
import { Anmelden, EINLADUNG, EinladungSeite, Huelle, NeuesLager, NeuesPasswort, NichtEingerichtet } from './pages/Start';
import { Team } from './pages/Team';
import { Uebersicht } from './pages/Uebersicht';
import { Verlauf } from './pages/Verlauf';

function Seiten() {
  const { konto, bereit } = useAnmeldung();
  const [passwort, setPasswort] = useState(istPasswortLink);
  const nav = useNavigate();
  const { pathname } = useLocation();
  useEffect(() => { if (linkFehler) melde(deutsch(linkFehler), 'fehler'); }, []);
  useEffect(() => {
    if (!istApp) return;
    const h = Native.addListener('appUrlOpen', ({ url }) => { const t = /einladung\/([0-9a-f]{64})/.exec(url)?.[1]; if (t) nav(`/einladung/${t}`); });
    return () => { void h.then((x) => x.remove()); };
  }, [nav]);
  // Nach der Anmeldung zurück zur gemerkten Einladung
  useEffect(() => {
    const t = localStorage.getItem(EINLADUNG);
    if (konto && t && !pathname.startsWith('/einladung')) nav(`/einladung/${t}`, { replace: true });
  }, [konto, pathname, nav]);

  if (pathname === '/datenschutz') return <Datenschutz />;
  if (!bereit) return null;
  if (!konto && istDemo) return <Huelle titel="Abgemeldet"><DemoEnde /></Huelle>;
  if (!konto) return <Routes><Route path="/einladung/:token" element={<EinladungSeite ohneKonto />} /><Route path="*" element={<Anmelden />} /></Routes>;
  if (passwort) return <NeuesPasswort fertig={() => { setPasswort(false); nav('/', { replace: true }); }} />;
  return (
    <LagerAnbieter key={konto.id} konto={konto} ohne={<Routes><Route path="/einladung/:token" element={<EinladungSeite />} /><Route path="*" element={<NeuesLager erstes />} /></Routes>}>
      <Routes>
        <Route path="/einladung/:token" element={<EinladungSeite />} />
        <Route path="/neu" element={<NeuesLager />} />
        <Route element={<Layout />}>
          <Route index element={<Uebersicht />} />
          <Route path="artikel" element={<ArtikelSeite />} />
          <Route path="artikel/neu" element={<ArtikelForm />} />
          <Route path="artikel/:id" element={<ArtikelDetail />} />
          <Route path="artikel/:id/bearbeiten" element={<ArtikelForm />} />
          <Route path="scan" element={<ScanSeite />} />
          <Route path="einkauf" element={<EinkaufSeite />} />
          <Route path="mehr" element={<Mehr />} />
          <Route path="orte" element={<Orte />} />
          <Route path="kategorien" element={<Kategorien />} />
          <Route path="etiketten" element={<Etiketten />} />
          <Route path="inventur" element={<InventurListe />} />
          <Route path="inventur/:id" element={<InventurDetail />} />
          <Route path="verlauf" element={<Verlauf />} />
          <Route path="daten" element={<Daten />} />
          <Route path="team" element={<Team />} />
          <Route path="einstellungen" element={<EinstellungenSeite />} />
          <Route path="abgleich" element={<Abgleich />} />
          <Route path="*" element={<Leer titel="Diese Seite gibt es nicht"><a href="#/" className={knopf()}>Zur Übersicht</a></Leer>} />
        </Route>
      </Routes>
    </LagerAnbieter>
  );
}

const Router = istDemo ? MemoryRouter : HashRouter;

function NeueVersion() {
  const { needRefresh: [da], updateServiceWorker } = useRegisterSW();
  if (!da) return null;
  return <div className="sicher-unten fixed inset-x-0 bottom-0 z-50 flex items-center justify-center gap-3 bg-tinte p-3 font-semibold text-grund">Neue Version verfügbar <Knopf onClick={() => void updateServiceWorker(true)}>Aktualisieren</Knopf></div>;
}

class Auffangen extends Component<{ children: ReactNode }, { fehler: boolean }> {
  state = { fehler: false };
  static getDerivedStateFromError() { return { fehler: true }; }
  render() {
    return this.state.fehler ? <Huelle titel="Da ist etwas schiefgelaufen"><p>Deine Daten sind sicher gespeichert. Lade die App neu.</p><Knopf onClick={() => { location.hash = '#/'; location.reload(); }}>Neu laden</Knopf></Huelle> : this.props.children;
  }
}

export function App() {
  return (
    <Auffangen>
      <Meldungen />
      {!istApp && <NeueVersion />}
      <Router>{eingerichtet ? <AnmeldungAnbieter><Seiten /></AnmeldungAnbieter> : <NichtEingerichtet />}</Router>
    </Auffangen>
  );
}
