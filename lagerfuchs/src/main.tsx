import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { App } from './App';
import './index.css';
import { eingerichtet, supabase } from './lib/supabase';

// Browser bitten, die Offline-Daten nicht von sich aus zu löschen
void navigator.storage?.persist?.().catch(() => {});
// Erst Anmeldung aus einem E-Mail-Link übernehmen, dann die Seiten starten (beide nutzen die Adresse hinter „#“)
const vorher = eingerichtet && /access_token=/.test(location.hash) ? supabase.auth.getSession().catch(() => {}) : Promise.resolve();
void vorher.then(() => {
  if (/access_token=/.test(location.hash)) history.replaceState(null, '', location.pathname);
  createRoot(document.getElementById('root')!).render(<StrictMode><App /></StrictMode>);
});
