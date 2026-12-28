/** Baut die Vorschau als eine einzige HTML-Datei ohne Server: `npm run build:demo` → dist-demo/index.html */
import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import { fileURLToPath } from 'node:url';
import { type Plugin, defineConfig } from 'vite';

const pfad = (p: string) => fileURLToPath(new URL(p, import.meta.url));
const eineDatei: Plugin = {
  name: 'eine-datei', enforce: 'post',
  generateBundle(_, b) {
    const seite = b['demo.html'];
    if (seite?.type !== 'asset') throw new Error('demo.html fehlt');
    let js = '', css = '';
    for (const [n, x] of Object.entries(b)) {
      if (x === seite) continue;
      if (x.type === 'chunk') js += x.code;
      else if (n.endsWith('.css')) css += x.source;
      else throw new Error(`Nicht eingebettet: ${n}`);
      delete b[n];
    }
    seite.source = String(seite.source)
      .replace(/\s*<script type="module".*?<\/script>|\s*<link rel="stylesheet".*?>/g, '')
      .replace('</head>', () => `<style>${css}</style></head>`)
      // Vite füllt diese Platzhalter erst später; ohne nachzuladende Dateien ist die Liste immer leer
      .replace('</body>', () => `<script type="module">${js.replace(/__VITE_PRELOAD__\w*/g, '[]').replace(/<\/script/gi, '<\\/script').replace(/<!--/g, '<\\!--')}</script></body>`);
    seite.fileName = 'index.html';
  },
};

export default defineConfig({
  mode: 'demo',
  envDir: pfad('src/demo'),
  publicDir: false,
  define: {
    'import.meta.env.VITE_SUPABASE_URL': '"https://vorschau.example"', 'import.meta.env.VITE_SUPABASE_KEY': '"vorschau"',
    'import.meta.env.VITE_WEB_URL': '"https://deine-seite.example"',
  },
  resolve: {
    alias: {
      '@supabase/supabase-js': pfad('src/demo/server.ts'), 'virtual:pwa-register/react': pfad('src/demo/ohne-pwa.ts'),
      html2canvas: pfad('src/demo/leer.ts'), canvg: pfad('src/demo/leer.ts'), dompurify: pfad('src/demo/leer.ts'),
    },
  },
  build: {
    outDir: 'dist-demo', target: 'es2022', assetsInlineLimit: 9_000_000, cssCodeSplit: false, modulePreload: false, chunkSizeWarningLimit: 9000,
    rolldownOptions: { input: pfad('demo.html'), output: { codeSplitting: false } },
  },
  plugins: [react(), tailwindcss(), eineDatei],
});
