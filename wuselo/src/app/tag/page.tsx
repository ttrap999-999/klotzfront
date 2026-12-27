'use client'
import { useSearchParams } from 'next/navigation'
import { Suspense, useEffect, useState } from 'react'
import { useApp } from '@/components/app'
import { Raster } from '@/components/raster'
import { Kopf, Laedt, Leer } from '@/components/ui'
import { videosMitTag } from '@/lib/api'
import type { VideoRow } from '@/lib/types'

function Inhalt() {
  const { fehler } = useApp()
  const tag = useSearchParams().get('t') ?? ''
  const [rows, setRows] = useState<VideoRow[] | null>(null)
  useEffect(() => { videosMitTag(tag).then(setRows, (e) => { fehler(e); setRows([]) }) }, [tag, fehler])
  return <><Kopf zurueck titel={`#${tag}`}><span className="pr-4 font-semibold text-leise">{rows && `${rows.length} ${rows.length === 1 ? 'Video' : 'Videos'}`}</span></Kopf>
    <main className="rollen flex-1">{!rows ? <Laedt /> : rows.length ? <Raster rows={rows} von={`tag=${encodeURIComponent(tag)}`} /> : <Leer titel="Noch nichts" text="Zu diesem Hashtag gibt es noch keine Videos." />}</main></>
}
export default function Seite() { return <Suspense><Inhalt /></Suspense> }
