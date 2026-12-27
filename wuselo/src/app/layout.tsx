import type { Metadata, Viewport } from 'next'
import '@fontsource-variable/baloo-2/wght.css'
import '@fontsource-variable/figtree/wght.css'
import './globals.css'
import { AppRahmen } from '@/components/app'
import { ServiceWorker } from '@/components/pwa'

export const metadata: Metadata = {
  title: 'Wuselo', description: 'Kurze Videos, kein Stillstand. Ohne E-Mail und ohne Passwort.', manifest: '/manifest.webmanifest',
  icons: { icon: '/icons/icon-192.png', apple: '/icons/apple-touch-icon.png' },
  appleWebApp: { capable: true, title: 'Wuselo', statusBarStyle: 'black-translucent' },
  formatDetection: { telephone: false },
}
export const viewport: Viewport = { width: 'device-width', initialScale: 1, viewportFit: 'cover', themeColor: '#0f1917', interactiveWidget: 'resizes-content' }

// Farbschema setzen, bevor etwas gezeichnet wird
const schema = `(()=>{const m=matchMedia('(prefers-color-scheme: light)');const f=()=>{let w;try{w=localStorage.getItem('wuselo.schema')}catch{}const h=w==='hell'||(w!=='dunkel'&&m.matches);document.documentElement.dataset.theme=h?'light':'dark';const t=document.querySelector('meta[name=theme-color]');if(t)t.content=h?'#f0f5f2':'#0f1917'};f();m.addEventListener('change',f);addEventListener('wuselo.schema',f);addEventListener('DOMContentLoaded',f)})()`

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="de" data-theme="dark" suppressHydrationWarning>
      <head><script dangerouslySetInnerHTML={{ __html: schema }} /></head>
      <body><AppRahmen>{children}</AppRahmen><ServiceWorker /></body>
    </html>
  )
}
