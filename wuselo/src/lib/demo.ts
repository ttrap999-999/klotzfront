import type { CommentRow, Profile, ProfileDetails, VideoRow } from './types'

/** Beispielinhalte für den Gerätemodus. Alle Clips und Klänge sind für Wuselo selbst erzeugt (scripts/demo-videos.mjs). */
const uid = (n: number) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`
const PERSONEN: [number, string, string, string][] = [
  [1, 'wusel', 'Wusel', 'Das Maskottchen. Rennt immer, kommt selten an.'],
  [2, 'formfreude', 'Formfreude', 'Kreise, Kugeln, Klänge.'],
  [3, 'nachtlinie', 'Nachtlinie', 'Unterwegs, wenn die Lichter angehen.'],
  [4, 'tiefblau', 'Tiefblau', 'Ruhiges aus dem Wasser.'],
]
const CLIPS: [number, number, string, string, string[], string][] = [
  [11, 1, 'wusel-lauf', 'Wohin so eilig? Weiß ich selbst nicht.', ['wusel', 'unterwegs'], 'Wuselschritt'],
  [12, 2, 'huepfball', 'Jeder Ball trifft genau den Takt.', ['formen', 'takt', 'musik'], 'Hüpfkasten'],
  [13, 3, 'nachtzug', 'Letzter Zug nach Hause.', ['nacht', 'unterwegs', 'regen'], 'Laternenlicht'],
  [14, 4, 'aquarium', 'Zehn Sekunden Pause mit Fischen.', ['meer', 'entspannen'], 'Tiefsee'],
  [15, 2, 'lavalampe', 'Einfach mal zuschauen.', ['formen', 'entspannen'], 'Tiefsee'],
  [16, 1, 'weltraum', 'Bin kurz weg. Mond sagt hallo.', ['wusel', 'weltraum'], 'Sternenstaub'],
]
const KOMMENTARE: [number, number, number, string, number?][] = [
  [31, 11, 2, 'Diese kleinen Füße!'],
  [32, 11, 1, 'Acht Stück, alle im Einsatz.', 31],
  [33, 12, 3, 'Der orange Ball ist mein Favorit.'],
  [34, 14, 1, 'Der Kleine unten rechts wuselt auch.'],
  [35, 16, 4, 'Bring Mondstaub mit!'],
]

export function demoDaten() {
  const vor = (min: number) => new Date(Date.now() - min * 60000).toISOString()
  const profiles: Profile[] = PERSONEN.map(([n, username, display_name, bio]) => ({
    id: uid(n), username, display_name, bio, avatar_path: null, is_private: false, is_admin: false, banned_at: null, ban_reason: null,
    followers_count: 0, following_count: 0, created_at: vor(9000), demo: true,
  }))
  const profile_details: ProfileDetails[] = PERSONEN.map(([n]) => ({
    user_id: uid(n), birthdate: '1990-01-01', parental_consent: false, rules_accepted_at: vor(9000),
  }))
  const videos: VideoRow[] = CLIPS.map(([n, wer, datei, description, hashtags, music_title], i) => ({
    id: uid(n), user_id: uid(wer), video_path: `/demo/${datei}.mp4`, cover_path: `/demo/${datei}.jpg`, description, hashtags,
    visibility: 'public', music_title, duration: 8, likes_count: 0, saves_count: 0, views_count: 0, watch_seconds: 0,
    comments_count: KOMMENTARE.filter((k) => k[1] === n).length, created_at: vor(600 + i * 400),
  }))
  const comments: CommentRow[] = KOMMENTARE.map(([n, video, wer, body, parent], i) => ({
    id: uid(n), video_id: uid(video), user_id: uid(wer), parent_id: parent ? uid(parent) : null, body, created_at: vor(500 - i * 20),
  }))
  return { profiles, profile_details, videos, comments }
}
