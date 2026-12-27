import { Meldung } from '@/lib/meldung'
import { demoDaten } from './demo'
import type {
  BlockRow, Bucket, CommentRow, FollowRow, MessageRow, NewProfile, NotificationRow, Profile, Query, Store, TableName, Tables, VideoRow,
} from './types'

/**
 * Gerätemodus: alles liegt in IndexedDB auf dem Handy. Die Regeln (wer darf was sehen und ändern)
 * entsprechen den RLS-Regeln in supabase/migrations.
 */
type Row = Record<string, unknown>
const KEYS: Record<TableName, string[]> = {
  profiles: ['id'], profile_details: ['user_id'], videos: ['id'], likes: ['user_id', 'video_id'], saves: ['user_id', 'video_id'],
  views: ['id'], comments: ['id'], follows: ['follower_id', 'followee_id'], blocks: ['user_id', 'blocked_id'],
  messages: ['id'], notifications: ['id'], reports: ['id'],
}
const ICH = 'wuselo.ich'
const jahreHer = (geburt: string, jahre: number) => {
  const d = new Date()
  d.setFullYear(d.getFullYear() - jahre)
  return geburt <= d.toISOString().slice(0, 10)
}

export class LocalStore implements Store {
  mode = 'geraet' as const
  private idb!: IDBDatabase
  private t = {} as { [K in TableName]: Map<string, Tables[K]> }
  private me: string | null = null
  private objectUrls = new Map<string, string>()
  private listeners = new Set<{ table: string; cb: () => void }>()
  private channel = typeof BroadcastChannel === 'undefined' ? null : new BroadcastChannel('wuselo')

  async init() {
    this.idb = await new Promise<IDBDatabase>((ok, fail) => {
      const r = indexedDB.open('wuselo', 1)
      r.onupgradeneeded = () => {
        r.result.createObjectStore('rows')
        r.result.createObjectStore('files')
      }
      r.onsuccess = () => ok(r.result)
      r.onerror = () => fail(r.error)
    })
    await this.load()
    if (!this.t.profiles.size) {
      for (const [table, rows] of Object.entries(demoDaten())) for (const row of rows) this.put(table as TableName, row as never)
      await this.flush()
    }
    if (this.channel) this.channel.onmessage = async () => {
      await this.load()
      this.listeners.forEach((l) => l.cb())
    }
    const id = localStorage.getItem(ICH)
    this.me = id && this.t.profiles.has(id) ? id : null
    void navigator.storage?.persist?.()
    return this.me
  }

  // ── Speicher ──
  private async load() {
    for (const k of Object.keys(KEYS) as TableName[]) this.t[k] = new Map() as never
    const store = this.idb.transaction('rows').objectStore('rows')
    const [keys, values] = await Promise.all([wait(store.getAllKeys()), wait(store.getAll())])
    keys.forEach((key, i) => {
      const [table, id] = String(key).split('|')
      ;(this.t[table as TableName] as Map<string, unknown>)?.set(id, values[i])
    })
  }
  private pending: ((s: IDBObjectStore) => void)[] = []
  private changed = new Set<string>()
  private put<T extends TableName>(table: T, row: Tables[T]) {
    const id = KEYS[table].map((k) => (row as Row)[k]).join('+')
    this.t[table].set(id, row)
    this.changed.add(table)
    this.pending.push((s) => s.put(row, `${table}|${id}`))
  }
  private del<T extends TableName>(table: T, row: Tables[T]) {
    const id = KEYS[table].map((k) => (row as Row)[k]).join('+')
    this.t[table].delete(id)
    this.changed.add(table)
    this.pending.push((s) => s.delete(`${table}|${id}`))
  }
  private patch<T extends TableName>(table: T, row: Tables[T] | undefined, p: Partial<Tables[T]>) {
    if (row) this.put(table, { ...row, ...p })
  }
  private async flush() {
    const ops = this.pending
    const changed = this.changed
    this.pending = []
    this.changed = new Set()
    if (!ops.length) return
    const tx = this.idb.transaction('rows', 'readwrite')
    ops.forEach((op) => op(tx.objectStore('rows')))
    await done(tx)
    this.channel?.postMessage(1)
    this.listeners.forEach((l) => changed.has(l.table) && l.cb())
  }
  private all<T extends TableName>(table: T): Tables[T][] {
    return [...this.t[table].values()]
  }

  // ── Regeln ──
  private get ich(): Profile | undefined { return this.me ? this.t.profiles.get(this.me) : undefined }
  private get admin() { return !!this.ich?.is_admin && !this.ich.banned_at }
  private get active() { return !!this.ich && !this.ich.banned_at }
  private blocks(a: string, b: string) { return this.t.blocks.has(`${a}+${b}`) }
  private blocked(other: string) { return this.blocks(this.me!, other) || this.blocks(other, this.me!) }
  private follows(a: string, b: string) { return this.t.follows.get(`${a}+${b}`)?.status === 'accepted' }
  private viewOwner(owner: string) {
    if (owner === this.me || this.admin) return true
    const p = this.t.profiles.get(owner)
    return this.active && !!p && !p.banned_at && !this.blocked(owner) && (!p.is_private || this.follows(this.me!, owner))
  }
  private viewVideo(id: string) {
    const v = this.t.videos.get(id)
    return !!v && (v.user_id === this.me || (v.visibility === 'public' && this.viewOwner(v.user_id)))
  }
  private visible(table: TableName, row: Row): boolean {
    const me = this.me
    if (!me) return false
    switch (table) {
      case 'profiles': return row.id === me || this.admin || (!row.banned_at && !this.blocks(row.id as string, me))
      case 'videos': return this.viewVideo(row.id as string)
      case 'comments': return row.user_id === me || this.admin || (this.viewVideo(row.video_id as string) && !this.blocked(row.user_id as string))
      case 'follows': return row.follower_id === me || row.followee_id === me
      case 'messages': return row.sender_id === me || row.recipient_id === me
      case 'reports': return row.reporter_id === me || this.admin
      default: return row.user_id === me
    }
  }
  private mayDelete(table: TableName, row: Row): boolean {
    const me = this.me
    switch (table) {
      case 'videos': return row.user_id === me || this.admin
      case 'comments': return row.user_id === me || this.admin || this.t.videos.get(row.video_id as string)?.user_id === me
      case 'follows': return row.follower_id === me || row.followee_id === me
      case 'likes': case 'saves': case 'blocks': case 'notifications': return row.user_id === me
      default: return false
    }
  }

  private notify(user: string | undefined, actor: string | null, type: string, extra: Partial<NotificationRow> = {}) {
    if (!user || user === actor || (actor && this.blocks(user, actor)) || !this.t.profiles.has(user)) return
    this.put('notifications', {
      id: crypto.randomUUID(), user_id: user, actor_id: actor, type, video_id: null, comment_id: null, read_at: null,
      created_at: new Date().toISOString(), ...extra, text: extra.text?.slice(0, 140) ?? null,
    })
  }
  private count(id: string, field: 'likes_count' | 'saves_count' | 'comments_count', by: number) {
    const v = this.t.videos.get(id)
    this.patch('videos', v, { [field]: Math.max(0, (v?.[field] ?? 0) + by) })
  }
  private followCount(f: FollowRow, by: number) {
    const a = this.t.profiles.get(f.follower_id)
    this.patch('profiles', a, { following_count: Math.max(0, (a?.following_count ?? 0) + by) })
    const b = this.t.profiles.get(f.followee_id)
    this.patch('profiles', b, { followers_count: Math.max(0, (b?.followers_count ?? 0) + by) })
  }

  /** Löscht eine Zeile samt allem, was daran hängt. */
  private cascade<T extends TableName>(table: T, row: Tables[T]) {
    this.del(table, row)
    const each = <U extends TableName>(t: U, test: (r: Tables[U]) => boolean) => this.all(t).filter(test).forEach((r) => this.cascade(t, r))
    if (table === 'videos') {
      const v = row as VideoRow
      for (const t of ['likes', 'saves', 'views', 'comments', 'notifications'] as const) each(t, (r) => (r as { video_id: unknown }).video_id === v.id)
      this.all('messages').filter((m) => m.video_id === v.id).forEach((m) => this.patch('messages', m, { video_id: null }))
      if (v.user_id !== this.me && this.admin) this.notify(v.user_id, null, 'video_removed', { text: v.description })
    } else if (table === 'comments') {
      const c = row as CommentRow
      each('comments', (r) => r.parent_id === c.id)
      each('notifications', (r) => r.comment_id === c.id)
      this.count(c.video_id, 'comments_count', -1)
      const owner = this.t.videos.get(c.video_id)?.user_id
      if (owner && owner !== this.me && c.user_id !== this.me && this.admin) this.notify(c.user_id, null, 'comment_removed', { text: c.body })
    } else if (table === 'likes') {
      const l = row as Tables['likes']
      this.count(l.video_id, 'likes_count', -1)
      each('notifications', (n) => n.type === 'like' && n.actor_id === l.user_id && n.video_id === l.video_id)
    } else if (table === 'saves') this.count((row as Tables['saves']).video_id, 'saves_count', -1)
    else if (table === 'follows') {
      const f = row as FollowRow
      if (f.status === 'accepted') this.followCount(f, -1)
      each('notifications', (n) => n.user_id === f.followee_id && n.actor_id === f.follower_id && n.type.startsWith('follow') && n.type !== 'follow_accepted')
    } else if (table === 'profiles') {
      const id = (row as Profile).id
      each('videos', (r) => r.user_id === id)
      for (const t of ['likes', 'saves', 'views', 'comments', 'profile_details'] as const) each(t, (r) => r.user_id === id)
      each('follows', (r) => r.follower_id === id || r.followee_id === id)
      each('blocks', (r) => r.user_id === id || r.blocked_id === id)
      each('messages', (r) => r.sender_id === id || r.recipient_id === id)
      each('notifications', (r) => r.user_id === id || r.actor_id === id)
      this.all('reports').filter((r) => r.reporter_id === id).forEach((r) => this.patch('reports', r, { reporter_id: null }))
    }
  }

  // ── Schnittstelle ──
  async createProfile(p: NewProfile) {
    if (!jahreHer(p.birthdate, 13)) throw new Meldung('Wuselo ist erst ab 13 Jahren erlaubt.')
    if (!jahreHer(p.birthdate, 16) && !p.parental_consent) throw new Meldung('Unter 16 Jahren brauchst du die Erlaubnis deiner Eltern.')
    this.checkName(p.username)
    const id = crypto.randomUUID()
    const now = new Date().toISOString()
    const eigene = this.all('profiles').filter((x) => !x.demo)
    this.put('profiles', {
      id, username: p.username, display_name: p.display_name, bio: '', avatar_path: null, is_private: !jahreHer(p.birthdate, 18),
      is_admin: !eigene.some((x) => x.is_admin), // Wer das Gerät einrichtet, darf hier auch moderieren.
      banned_at: null, ban_reason: null, followers_count: 0, following_count: 0, created_at: now,
    })
    this.put('profile_details', { user_id: id, birthdate: p.birthdate, parental_consent: p.parental_consent, rules_accepted_at: now })
    await this.flush()
    this.switchTo(id)
    return id
  }
  private checkName(name: string) {
    if (!/^[a-z0-9._]{3,24}$/.test(name)) throw new Meldung('Der Nutzername braucht 3 bis 24 Zeichen: Kleinbuchstaben, Zahlen, Punkt, Unterstrich.')
    if (this.all('profiles').some((x) => x.username === name && x.id !== this.me)) throw new Meldung('Dieser Nutzername ist schon vergeben.')
  }

  switchTo(id: string | null) {
    this.me = id
    if (id) localStorage.setItem(ICH, id)
    else localStorage.removeItem(ICH)
  }
  localProfiles() { return this.all('profiles').sort((a, b) => Number(!!a.demo) - Number(!!b.demo)) }

  async deleteAccount() {
    const me = this.me!
    const files = (await wait(this.idb.transaction('files').objectStore('files').getAllKeys())).map(String)
    const tx = this.idb.transaction('files', 'readwrite')
    files.filter((f) => f.split('/')[1] === me).forEach((f) => tx.objectStore('files').delete(f))
    await done(tx)
    const row = this.t.profiles.get(me)!
    this.cascade('profiles', row)
    // Verliert das Gerät seinen Admin, übernimmt das nächste eigene Profil.
    const next = this.all('profiles').find((p) => !p.demo)
    if (row.is_admin && next && !this.all('profiles').some((p) => p.is_admin)) this.patch('profiles', next, { is_admin: true })
    await this.flush()
    this.switchTo(null)
  }

  async select<T extends TableName>(table: T, q: Query = {}): Promise<Tables[T][]> {
    let rows = this.all(table).filter((r) => {
      const row = r as unknown as Row
      if (!this.visible(table, row)) return false
      for (const [k, v] of Object.entries(q.eq ?? {})) if (row[k] !== v) return false
      for (const [k, v] of Object.entries(q.in ?? {})) if (!v.includes(row[k] as string)) return false
      for (const [k, v] of Object.entries(q.contains ?? {})) if (!v.every((x) => (row[k] as string[]).includes(x))) return false
      if (q.anyEq && !Object.entries(q.anyEq).some(([k, v]) => row[k] === v)) return false
      if (q.search) {
        const text = q.search.text.trim().toLowerCase()
        if (!text || !q.search.columns.some((c) => String(row[c]).toLowerCase().includes(text))) return false
      }
      return true
    })
    if (q.order) {
      const k = q.order
      const dir = q.ascending ? 1 : -1
      rows = rows.sort((a, b) => {
        const x = (a as unknown as Row)[k] as string | number, y = (b as unknown as Row)[k] as string | number
        return (x < y ? -1 : x > y ? 1 : 0) * dir
      })
    }
    return structuredClone(q.limit ? rows.slice(0, q.limit) : rows)
  }

  async insert<T extends TableName>(table: T, input: Partial<Tables[T]>) {
    const me = this.me
    const created_at = new Date().toISOString()
    const id = crypto.randomUUID()
    const denied = () => new Meldung('Das ist nicht erlaubt.')
    if (!me || (!this.active && table !== 'blocks')) throw denied()
    const row = { id, created_at, ...input } as never as Row
    const key = KEYS[table].map((k) => row[k]).join('+')
    if (this.t[table].has(key)) return
    switch (table) {
      case 'videos': {
        if (row.user_id !== me) throw denied()
        this.put('videos', {
          description: '', hashtags: [], visibility: 'public', music_title: null,
          likes_count: 0, comments_count: 0, saves_count: 0, views_count: 0, watch_seconds: 0, ...row,
        } as unknown as VideoRow)
        break
      }
      case 'likes': case 'saves': {
        if (row.user_id !== me || !this.viewVideo(row.video_id as string)) throw denied()
        delete row.id
        this.put(table, row as never)
        this.count(row.video_id as string, table === 'likes' ? 'likes_count' : 'saves_count', 1)
        if (table === 'likes') this.notify(this.t.videos.get(row.video_id as string)?.user_id, me, 'like', { video_id: row.video_id as string })
        break
      }
      case 'views': {
        if (!this.viewVideo(row.video_id as string)) throw denied()
        this.put('views', row as never)
        const v = this.t.videos.get(row.video_id as string)!
        if (v.user_id !== me) this.patch('videos', v, { views_count: v.views_count + 1, watch_seconds: v.watch_seconds + (row.seconds as number) })
        break
      }
      case 'comments': {
        const c = { parent_id: null, ...row } as unknown as CommentRow
        const parent = c.parent_id ? this.t.comments.get(c.parent_id) : undefined
        if (!this.viewVideo(c.video_id) || !c.body.trim() || c.body.length > 500 || (c.parent_id && parent?.video_id !== c.video_id)) throw denied()
        this.put('comments', c)
        this.count(c.video_id, 'comments_count', 1)
        const owner = this.t.videos.get(c.video_id)!.user_id
        const extra = { video_id: c.video_id, comment_id: c.id, text: c.body }
        if (parent) this.notify(parent.user_id, me, 'reply', extra)
        if (owner !== parent?.user_id) this.notify(owner, me, 'comment', extra)
        break
      }
      case 'follows': {
        const ziel = this.t.profiles.get(row.followee_id as string)
        if (!ziel || ziel.id === me || this.blocked(ziel.id)) throw denied()
        const f: FollowRow = { follower_id: me, followee_id: ziel.id, created_at, status: ziel.is_private ? 'pending' : 'accepted' }
        this.put('follows', f)
        if (f.status === 'accepted') this.followCount(f, 1)
        this.notify(ziel.id, me, f.status === 'accepted' ? 'follow' : 'follow_request')
        break
      }
      case 'blocks': {
        const b: BlockRow = { user_id: me, blocked_id: row.blocked_id as string, created_at }
        if (b.blocked_id === me) throw denied()
        this.put('blocks', b)
        this.all('follows')
          .filter((f) => (f.follower_id === me && f.followee_id === b.blocked_id) || (f.follower_id === b.blocked_id && f.followee_id === me))
          .forEach((f) => this.cascade('follows', f))
        this.all('notifications').filter((n) => n.user_id === me && n.actor_id === b.blocked_id).forEach((n) => this.del('notifications', n))
        break
      }
      case 'messages': {
        const m = { body: '', video_id: null, read_at: null, ...row } as unknown as MessageRow
        if (!(await this.canMessage(m.recipient_id)) || (!m.body.trim() && !m.video_id) || (m.video_id && !this.viewVideo(m.video_id))) throw denied()
        this.put('messages', m)
        break
      }
      case 'reports': {
        const dup = this.all('reports').some((r) => r.status === 'open' && r.reporter_id === me && r.target_type === row.target_type && r.target_id === row.target_id)
        if (!dup) this.put('reports', { details: '', status: 'open', ...row } as never)
        break
      }
      default: throw denied()
    }
    await this.flush()
  }

  async update<T extends TableName>(table: T, eq: Record<string, unknown>, patch: Partial<Tables[T]>) {
    const rows = this.all(table).filter((r) => Object.entries(eq).every(([k, v]) => (r as unknown as Row)[k] === v))
    for (const r of rows) {
      const row = r as unknown as Row
      const own = {
        profiles: row.id === this.me && this.active, videos: row.user_id === this.me && this.active, follows: row.followee_id === this.me,
        messages: row.recipient_id === this.me, notifications: row.user_id === this.me, reports: this.admin,
      }[table as string]
      if (!own) continue
      if (table === 'profiles') {
        const p = patch as Partial<Profile>
        if (p.username) this.checkName(p.username)
        this.patch(table, r, patch)
        if (p.is_private === false) for (const f of this.all('follows').filter((f) => f.followee_id === this.me && f.status === 'pending')) this.accept(f)
      } else if (table === 'follows') this.accept(r as unknown as FollowRow)
      else this.patch(table, r, patch)
    }
    await this.flush()
  }
  private accept(f: FollowRow) {
    if (f.status === 'accepted') return
    this.patch('follows', f, { status: 'accepted' })
    this.followCount(f, 1)
    this.all('notifications').filter((n) => n.type === 'follow_request' && n.user_id === f.followee_id && n.actor_id === f.follower_id)
      .forEach((n) => this.patch('notifications', n, { type: 'follow' }))
    this.notify(f.follower_id, f.followee_id, 'follow_accepted')
  }

  async remove(table: TableName, eq: Record<string, unknown>) {
    for (const r of this.all(table)) {
      const row = r as unknown as Row
      if (Object.entries(eq).every(([k, v]) => row[k] === v) && this.mayDelete(table, row)) this.cascade(table, r as never)
    }
    await this.flush()
  }

  async upload(bucket: Bucket, path: string, blob: Blob) {
    // Safari verliert Blobs aus MediaRecorder gelegentlich; eine Kopie der Bytes ist sicher.
    const copy = { type: blob.type, data: await blob.arrayBuffer() }
    const tx = this.idb.transaction('files', 'readwrite')
    tx.objectStore('files').put(copy, `${bucket}/${path}`)
    await done(tx)
  }
  async removeFiles(bucket: Bucket, paths: string[]) {
    const tx = this.idb.transaction('files', 'readwrite')
    for (const p of paths) {
      tx.objectStore('files').delete(`${bucket}/${p}`)
      const url = this.objectUrls.get(`${bucket}/${p}`)
      if (url) URL.revokeObjectURL(url)
      this.objectUrls.delete(`${bucket}/${p}`)
    }
    await done(tx)
  }
  async urls(bucket: Bucket, paths: string[]) {
    const out: Record<string, string> = {}
    await Promise.all(paths.map(async (p) => {
      if (p.startsWith('/')) return void (out[p] = p.endsWith('.mp4') && !spieltMp4() ? p.replace('.mp4', '.webm') : p)
      const key = `${bucket}/${p}`
      if (!this.objectUrls.has(key)) {
        const f = await wait(this.idb.transaction('files').objectStore('files').get(key)) as { type: string; data: ArrayBuffer } | undefined
        if (f && !this.objectUrls.has(key)) this.objectUrls.set(key, URL.createObjectURL(new Blob([f.data], { type: f.type })))
      }
      out[p] = this.objectUrls.get(key) ?? ''
    }))
    return out
  }

  async setBan(user: string, banned: boolean, reason: string) {
    if (!this.admin || user === this.me) throw new Meldung('Das ist nicht erlaubt.')
    this.patch('profiles', this.t.profiles.get(user), {
      banned_at: banned ? new Date().toISOString() : null, ban_reason: banned ? reason : null,
    })
    await this.flush()
  }

  async canMessage(user: string) {
    const p = this.t.profiles.get(user)
    const d = this.t.profile_details.get(user)
    if (!this.active || !p || p.banned_at || user === this.me || this.blocked(user)) return false
    return (!p.is_private && !!d && jahreHer(d.birthdate, 18)) || this.follows(user, this.me!) ||
      this.all('messages').some((m) => m.sender_id === user && m.recipient_id === this.me)
  }

  async searchHashtags(q: string) {
    const n = new Map<string, number>()
    for (const v of await this.select('videos', { eq: { visibility: 'public' } }))
      for (const t of v.hashtags) if (t.startsWith(q.toLowerCase())) n.set(t, (n.get(t) ?? 0) + 1)
    return [...n].map(([tag, videos]) => ({ tag, videos })).sort((a, b) => b.videos - a.videos || a.tag.localeCompare(b.tag)).slice(0, 20)
  }

  subscribe(table: string, cb: () => void) {
    const l = { table, cb }
    this.listeners.add(l)
    return () => void this.listeners.delete(l)
  }
}

let mp4: boolean | undefined
const spieltMp4 = () => (mp4 ??= document.createElement('video').canPlayType('video/mp4; codecs="avc1.4d401f, mp4a.40.2"') !== '')
const wait = <T,>(r: IDBRequest<T>) => new Promise<T>((ok, fail) => {
  r.onsuccess = () => ok(r.result)
  r.onerror = () => fail(r.error)
})
const done = (tx: IDBTransaction) => new Promise<void>((ok, fail) => {
  tx.oncomplete = () => ok()
  tx.onabort = tx.onerror = () => fail(tx.error?.name === 'QuotaExceededError' ? new Meldung('Der Speicher auf deinem Gerät ist voll.') : tx.error)
})
