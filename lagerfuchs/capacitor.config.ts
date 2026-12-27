import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'de.lagerfuchs.app',
  appName: 'Lagerfuchs',
  webDir: 'dist',
  // Helle Statusleisten-Symbole, weil die Kopfzeile immer dunkel ist
  plugins: { SystemBars: { insetsHandling: 'css', style: 'DARK' } },
};
export default config;
