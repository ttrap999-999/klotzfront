import type { SVGProps } from 'react'

/** Eigene Symbole: runde Enden, kräftige Linie, leicht schräg wie das rennende Wusel. */
const strich = {
  feed: <><rect x="6" y="3" width="12" height="18" rx="4" /><path d="M10.5 9.2v5.6l4.6-2.8z" fill="currentColor" /></>,
  suche: <><circle cx="10.5" cy="10.5" r="6.5" /><path d="m15.5 15.5 5 5" /></>,
  post: <><path d="M4 7.5A3.5 3.5 0 0 1 7.5 4h9A3.5 3.5 0 0 1 20 7.5v5a3.5 3.5 0 0 1-3.500 3.500H11l-4.500 4v-4.200A3.500 3.500 0 0 1 4 12.500z" /><path d="M8.500 9h7M8.500 12h4" /></>,
  person: <><circle cx="12" cy="8" r="4.200" /><path d="M4 20.500c.8-4 4-6 8-6s7.200 2 8 6" /></>,
  plus: <path d="M12 4.500v15M4.500 12h15" />,
  herz: <path d="M12 20.300C6.500 16.600 3 13.200 3 9.200 3 6.300 5.200 4.200 7.800 4.200c1.800 0 3.300.9 4.200 2.500.9-1.600 2.400-2.500 4.200-2.500 2.600 0 4.800 2.100 4.800 5 0 4-3.500 7.400-9 11.100z" />,
  kommentar: <><path d="M12 4c5 0 9 3.200 9 7.300s-4 7.300-9 7.300c-1 0-2-.1-2.900-.4L4.500 20.500l1-4C3.900 15.200 3 13.400 3 11.300 3 7.200 7 4 12 4z" /></>,
  merken: <path d="M6 5.500A2.500 2.500 0 0 1 8.500 3h7A2.500 2.500 0 0 1 18 5.500V21l-6-4.500L6 21z" />,
  teilen: <><path d="M13 5.500 20.500 12 13 18.500V14.700c-4.500-.2-7.500 1-9.500 4 .3-5.500 3.700-9 9.500-9.400z" /></>,
  mehr: <><circle cx="5" cy="12" r="1.300" fill="currentColor" /><circle cx="12" cy="12" r="1.300" fill="currentColor" /><circle cx="19" cy="12" r="1.300" fill="currentColor" /></>,
  zurueck: <path d="M14.500 5 7.500 12l7 7" />,
  weiter: <path d="m9.500 5 7 7-7 7" />,
  zu: <path d="m6 6 12 12M18 6 6 18" />,
  ton: <><path d="M4 9.500v5h3.500L12 18.500v-13L7.500 9.500z" /><path d="M15.500 9a4.200 4.200 0 0 1 0 6M18 6.500a7.800 7.800 0 0 1 0 11" /></>,
  stumm: <><path d="M4 9.500v5h3.500L12 18.500v-13L7.500 9.500z" /><path d="m16 9.500 5 5M21 9.500l-5 5" /></>,
  note: <><circle cx="7.500" cy="17.500" r="3" /><path d="M10.500 17.500V5.500l8.500-2v11" /><circle cx="16" cy="14.500" r="3" /></>,
  kamera: <><rect x="3" y="7" width="13" height="11" rx="3.500" /><path d="m16 11 5-2.500v8L16 14" /></>,
  drehen: <><path d="M4.500 11a7.600 7.600 0 0 1 13.300-3.800L20 9.500M20 4.500v5h-5" /><path d="M19.500 13a7.600 7.600 0 0 1-13.300 3.800L4 14.500M4 19.500v-5h5" /></>,
  hochladen: <><path d="M12 16V4.500M7 9l5-5 5 5" /><path d="M4 15.500V18a2.500 2.500 0 0 0 2.500 2.500h11A2.500 2.500 0 0 0 20 18v-2.500" /></>,
  laden: <><path d="M12 4v11.500M7 11l5 5 5-5" /><path d="M4 16.500V18a2.500 2.500 0 0 0 2.500 2.500h11A2.500 2.500 0 0 0 20 18v-1.500" /></>,
  schere: <><circle cx="6" cy="6.500" r="2.700" /><circle cx="6" cy="17.500" r="2.700" /><path d="M8.300 8 20 17M8.300 16 20 7" /></>,
  text: <path d="M5 7V5h14v2M12 5v14M9 19h6" />,
  filter: <><circle cx="9" cy="9" r="5.500" /><circle cx="15" cy="9" r="5.500" /><circle cx="12" cy="14.500" r="5.500" /></>,
  bild: <><rect x="3.500" y="4.500" width="17" height="15" rx="3.500" /><circle cx="9" cy="10" r="1.700" /><path d="m4.500 17.500 5-4 3 2.200 3.500-3.500 4 4" /></>,
  zahnrad: <><circle cx="12" cy="12" r="3" /><path d="M12 3v2.500M12 18.500V21M3 12h2.500M18.500 12H21M5.600 5.600l1.800 1.800M16.600 16.600l1.800 1.800M18.400 5.600l-1.800 1.800M7.400 16.600l-1.800 1.800" /></>,
  schild: <><path d="M12 3.200 19.500 6v5.500c0 4.500-3 7.700-7.500 9.300-4.500-1.600-7.500-4.800-7.500-9.300V6z" /><path d="m8.800 11.800 2.400 2.400 4.200-4.400" /></>,
  flagge: <path d="M5.500 21V4c4-2 8 2 13 0v9.500c-5 2-9-2-13 0" />,
  sperren: <><circle cx="12" cy="12" r="8.500" /><path d="m6 6 12 12" /></>,
  schloss: <><rect x="5" y="10.500" width="14" height="10" rx="3" /><path d="M8 10.500V8a4 4 0 0 1 8 0v2.500" /></>,
  muell: <path d="M4.500 7h15M9.500 7V4.500h5V7M6.500 7l1 13h9l1-13M10.500 11v5M13.500 11v5" />,
  stift: <path d="M4.500 19.500 5.500 15 16 4.500l3.500 3.500L9 18.500z" />,
  senden: <path d="M4 11.500 20 4.500l-5 15.500-4-6.500zM11 13.500l4-4" />,
  haken: <path d="m5 12.500 4.500 4.500L19 7.500" />,
  play: <path d="M8 5v14l11-7z" fill="currentColor" />,
  pause: <path d="M8.500 5.500v13M15.500 5.500v13" strokeWidth="3.500" />,
  glocke: <><path d="M6 10.500a6 6 0 0 1 12 0c0 5 2 6 2 6H4s2-1 2-6zM10 19.500a2.200 2.200 0 0 0 4 0" /></>,
  link: <path d="M10 14a4 4 0 0 0 5.700 0l3-3A4 4 0 0 0 13 5.300l-1 1M14 10a4 4 0 0 0-5.700 0l-3 3A4 4 0 0 0 11 18.700l1-1" />,
  handy: <><rect x="6.500" y="2.500" width="11" height="19" rx="3" /><path d="M11 18.500h2" /></>,
}
export type IconName = keyof typeof strich

export function Icon({ name, voll, ...p }: { name: IconName; voll?: boolean } & SVGProps<SVGSVGElement>) {
  return (
    <svg viewBox="0 0 24 24" width="24" height="24" fill={voll ? 'currentColor' : 'none'} stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" {...p}>
      {strich[name]}
    </svg>
  )
}

/** Das Wusel: ein zotteliger Ball mit vielen Füßen, die Nase ist ein Abspielzeichen. */
export const FELL = (() => {
  const n = 15
  const p = Array.from({ length: n }, (_, i) => {
    const a = (i / n) * Math.PI * 2 - 1.2
    return [50 + Math.cos(a) * 33, 45 + Math.sin(a) * 31]
  })
  return `M${p[0].map((x) => x.toFixed(1))}` + p.map((_, i) => `A8.500 8.500 0 0 1 ${p[(i + 1) % n].map((x) => x.toFixed(1))}`).join('') + 'Z'
})()
export function Wusel({ rennt, ...p }: { rennt?: boolean } & SVGProps<SVGSVGElement>) {
  return (
    <svg viewBox="0 0 100 100" width="48" height="48" className={rennt ? 'wusel-rennt' : undefined} aria-hidden="true" {...p}>
      <g stroke="#7a2a07" strokeWidth="6" strokeLinecap="round" strokeLinejoin="round" fill="none">
        {[[28, 74, -7], [40, 79, 4], [52, 80, -5], [64, 78, 5], [74, 72, 8]].map(([x, y, d]) => (
          <path key={x} className="fuss" d={`M${x} ${y}l${d} 11h7`} />
        ))}
      </g>
      <g className="leib">
        <path d={FELL} fill="#ff6b2c" stroke="#ff6b2c" strokeWidth="3" strokeLinejoin="round" />
        <circle cx="43" cy="37" r="9.500" fill="#fff" /><circle cx="68" cy="37" r="9.500" fill="#fff" />
        <circle cx="46" cy="38" r="4.500" fill="#12211d" /><circle cx="71" cy="38" r="4.500" fill="#12211d" />
        <path d="M51 51v14l13-7z" fill="#12211d" stroke="#12211d" strokeWidth="3" strokeLinejoin="round" />
      </g>
    </svg>
  )
}
