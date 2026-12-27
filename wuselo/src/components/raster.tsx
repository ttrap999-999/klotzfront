'use client'
import Link from 'next/link'
import { useEffect, useState } from 'react'
import { store } from '@/lib/api'
import { zahl } from '@/lib/format'
import type { VideoRow } from '@/lib/types'
import { Icon } from './icons'

export function Raster({ rows, von }: { rows: VideoRow[]; von: string }) {
  const [urls, setUrls] = useState<Record<string, string>>({})
  useEffect(() => { void store().urls('videos', rows.map((r) => r.cover_path)).then(setUrls, () => {}) }, [rows])
  return (
    <div className="grid grid-cols-3 gap-1 p-1">
      {rows.map((r) => (
        <Link key={r.id} href={`/video?id=${r.id}&${von}`} aria-label={`Video: ${r.description || 'ohne Beschreibung'}`} className="anim-ein relative aspect-[9/14] overflow-hidden rounded-xl bg-flaeche2">
          {urls[r.cover_path] && <img src={urls[r.cover_path]} alt="" loading="lazy" className="h-full w-full object-cover" />}
          <span className="schatten-schrift absolute bottom-1 left-1.5 flex items-center gap-1 text-sm font-bold text-white"><Icon name="play" width={14} height={14} />{zahl(r.views_count)}</span>
          {r.visibility === 'private' && <Icon name="schloss" width={18} height={18} className="absolute top-1.5 right-1.5 text-white drop-shadow" />}
        </Link>
      ))}
    </div>
  )
}
