import { bereiteSpeichernVor } from './speichern';

/** Start der Vorschau: ersetzt gesperrte Browser-Speicher durch Arbeitsspeicher und lädt erst dann die App. */
void bereiteSpeichernVor();
const setze = (o: object, name: string, value: unknown) => Object.defineProperty(o, name, { value, configurable: true, writable: true });

let dauerhaft = true;
try {
  localStorage.setItem('lf-test', '1');
  localStorage.removeItem('lf-test');
} catch {
  dauerhaft = false;
  const m = new Map<string, string>();
  setze(window, 'localStorage', { getItem: (k: string) => m.get(k) ?? null, setItem: (k: string, v: string) => m.set(k, String(v)), removeItem: (k: string) => m.delete(k) });
}
// In abgeschotteten Rahmen verweigert der Browser diese Sperren; die Vorschau braucht sie nicht.
setze(navigator, 'locks', undefined);

const geht = await new Promise<boolean>((ok) => {
  if (!dauerhaft) { ok(false); return; }
  setTimeout(() => ok(false), 2000);
  try {
    const r = indexedDB.open('lf-test');
    r.onsuccess = () => { r.result.close(); indexedDB.deleteDatabase('lf-test'); ok(true); };
    r.onerror = () => ok(false);
  } catch { ok(false); }
});
if (!geht) {
  const f = await import('fake-indexeddb');
  setze(window, 'indexedDB', f.indexedDB);
  setze(window, 'IDBKeyRange', f.IDBKeyRange);
}
const { ICH, neuBegonnen } = await import('./server');
if (geht && neuBegonnen) await new Promise<void>((ok) => { const r = indexedDB.deleteDatabase(`lagerfuchs-${ICH}`); r.onsuccess = r.onerror = r.onblocked = () => ok(); });
await import('../main');
