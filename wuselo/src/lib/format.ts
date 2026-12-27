export function vorWann(iso: string) {
  const s = Math.max(0, (Date.now() - Date.parse(iso)) / 1000)
  if (s < 60) return 'gerade eben'
  if (s < 3600) return `vor ${Math.floor(s / 60)} Min.`
  if (s < 86400) return `vor ${Math.floor(s / 3600)} Std.`
  const t = Math.floor(s / 86400)
  if (t < 7) return t === 1 ? 'gestern' : `vor ${t} Tagen`
  return new Date(iso).toLocaleDateString('de-DE', { day: 'numeric', month: 'short', year: 'numeric' })
}
export const zahl = (n: number) =>
  n < 1000 ? String(n) : n < 1e6 ? `${(n / 1000).toLocaleString('de-DE', { maximumFractionDigits: n < 1e4 ? 1 : 0 })} Tsd.` : `${(n / 1e6).toLocaleString('de-DE', { maximumFractionDigits: 1 })} Mio.`
export const zeit = (s: number) => `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`
