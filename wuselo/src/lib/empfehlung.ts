import type { VideoRow } from './types'

export type Signale = {
  ich: string
  /** Hashtags und Personen der gelikten oder gemerkten Videos */
  gemocht: Pick<VideoRow, 'id' | 'user_id' | 'hashtags'>[]
  /** Eigene Wiedergaben: gesehene Sekunden je Video */
  gesehen: { video: Pick<VideoRow, 'id' | 'user_id' | 'hashtags' | 'duration'>; seconds: number }[]
  folge: Set<string>
}

/**
 * Sortiert Videos für "Für dich". Es zählen: eigene Likes, eigene Wiedergabezeit, passende Hashtags,
 * gefolgte Personen, Beliebtheit bei allen und Aktualität. Schon Gesehenes rutscht nach hinten.
 */
export function empfehle(videos: VideoRow[], s: Signale, jetzt = Date.now(), zufall: () => number = Math.random): VideoRow[] {
  const tags = new Map<string, number>()
  const leute = new Map<string, number>()
  const plus = (v: { user_id: string; hashtags: string[] }, n: number) => {
    for (const t of v.hashtags) tags.set(t, (tags.get(t) ?? 0) + n)
    leute.set(v.user_id, (leute.get(v.user_id) ?? 0) + n)
  }
  for (const v of s.gemocht) plus(v, 3)
  const oft = new Map<string, number>()
  for (const { video, seconds } of s.gesehen) {
    oft.set(video.id, (oft.get(video.id) ?? 0) + 1)
    const anteil = Math.min(seconds / video.duration, 2)
    plus(video, anteil < 0.2 ? -0.7 : anteil) // Schnell weggewischt zählt leicht negativ.
  }
  const punkte = (v: VideoRow) => {
    const tagWert = v.hashtags.reduce((sum, t) => sum + (tags.get(t) ?? 0), 0) / Math.sqrt(v.hashtags.length || 1)
    const interesse = 4 * Math.tanh(tagWert / 5) + 2 * Math.tanh((leute.get(v.user_id) ?? 0) / 5) + (s.folge.has(v.user_id) ? 1.5 : 0)
    const n = v.views_count
    const beliebt = 2 * ((v.likes_count + 1) / (n + 8)) * Math.log2(n + 2) + (n ? Math.min(v.watch_seconds / n / v.duration, 1.5) : 0.6)
    const tage = (jetzt - Date.parse(v.created_at)) / 86400000
    const frisch = 2 / (1 + tage / 3)
    return interesse + beliebt + frisch - 3 * Math.log2(1 + (oft.get(v.id) ?? 0)) - (v.user_id === s.ich ? 6 : 0) + zufall()
  }
  const rest = videos.map((v) => ({ v, p: punkte(v) })).sort((a, b) => b.p - a.p)
  // Nicht zweimal hintereinander dieselbe Person, wenn es anders geht.
  const out: VideoRow[] = []
  while (rest.length) {
    const letzte = out.at(-1)?.user_id
    const i = rest.findIndex((x) => x.v.user_id !== letzte)
    out.push(rest.splice(i < 0 || i > 4 ? 0 : i, 1)[0].v)
  }
  return out
}
