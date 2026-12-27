// Hält die App-Oberfläche und die Demo-Clips offline bereit. Inhalte von Supabase werden nie zwischengespeichert.
const CACHE = 'wuselo-v1'
const SEITEN = ['/', '/suche', '/neu', '/postfach', '/chat', '/profil', '/bearbeiten', '/video', '/tag', '/einstellungen', '/admin', '/impressum', '/datenschutz', '/regeln']

self.addEventListener('install', (e) => {
  self.skipWaiting()
  e.waitUntil((async () => {
    const c = await caches.open(CACHE)
    const teile = new Set(['/manifest.webmanifest', '/icons/icon-192.png'])
    await Promise.all(SEITEN.map(async (s) => {
      const r = await fetch(s, { cache: 'reload' })
      if (!r.ok) return
      for (const [, pfad] of (await r.clone().text()).matchAll(/"(\/_next\/static\/[^"\\]+)/g)) teile.add(pfad)
      await c.put(s, sauber(r))
    }))
    await Promise.all([...teile].map((t) => c.add(t).catch(() => {})))
  })())
})
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('wuselo-') && k !== CACHE) await caches.delete(k)
  await self.clients.claim()
})()))

// Weitergeleitete Antworten darf ein Service Worker nicht für Seitenaufrufe verwenden.
const sauber = (r) => (r.redirected ? new Response(r.body, { status: r.status, headers: r.headers }) : r)

self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url)
  if (e.request.method !== 'GET' || u.origin !== location.origin) return
  if (e.request.mode === 'navigate') return e.respondWith(seite(e.request, u))
  if (u.pathname.startsWith('/_next/static/') || u.pathname.startsWith('/icons/') || u.pathname.startsWith('/demo/')) e.respondWith(datei(e, u))
})
async function seite(req, u) {
  const c = await caches.open(CACHE)
  const key = u.pathname.replace(/(.)\/$/, '$1').replace(/\.html$/, '')
  try {
    const r = await fetch(req)
    if (r.ok) await c.put(key, sauber(r.clone()))
    return r
  } catch {
    return (await c.match(key)) ?? (await c.match('/')) ?? Response.error()
  }
}
async function datei(e, u) {
  const req = e.request
  const c = await caches.open(CACHE)
  const r = await c.match(u.pathname)
  if (!r) {
    // Sofort aus dem Netz antworten und für später im Hintergrund ganz ablegen.
    e.waitUntil(c.add(u.pathname).catch(() => {}))
    return fetch(req)
  }
  // Safari und Chrome laden Videos stückweise.
  const range = /^bytes=(\d+)-(\d*)$/.exec(req.headers.get('range') ?? '')
  if (!range) return r
  const b = await r.blob()
  const von = Number(range[1])
  const bis = range[2] ? Math.min(Number(range[2]), b.size - 1) : b.size - 1
  if (von >= b.size) return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${b.size}` } })
  return new Response(b.slice(von, bis + 1), { status: 206, headers: { 'Content-Type': r.headers.get('content-type') ?? '', 'Content-Range': `bytes ${von}-${bis}/${b.size}`, 'Content-Length': String(bis - von + 1), 'Accept-Ranges': 'bytes' } })
}
