import { createClient, type SupabaseClient } from '@supabase/supabase-js'
import type { Bucket, NewProfile, Query, Store, TableName, Tables } from './types'

const GUELTIG = 6 * 3600 // Sekunden, die ein Video-Link gilt

export class OnlineStore implements Store {
  mode = 'online' as const
  private db: SupabaseClient
  private links = new Map<string, { url: string; until: number }>()
  private channelNr = 0

  constructor(url: string, key: string) {
    this.db = createClient(url, key)
  }

  async init() {
    const { data } = await this.db.auth.getSession()
    if (!data.session) return null
    const { data: user, error } = await this.db.auth.getUser()
    if (error) {
      // Nur wenn das Konto wirklich nicht mehr existiert; bei Netzfehlern bleibt die Sitzung erhalten.
      if (error.status === 401 || error.status === 403) {
        await this.db.auth.signOut({ scope: 'local' })
        return null
      }
      throw error
    }
    const rows = await this.select('profiles', { eq: { id: user.user.id } })
    return rows.length ? user.user.id : null
  }

  async createProfile(p: NewProfile) {
    let { data } = await this.db.auth.getSession()
    if (!data.session) {
      const res = await this.db.auth.signInAnonymously()
      if (res.error) throw res.error
      data = { session: res.data.session! }
    }
    const { error } = await this.db.rpc('create_profile', {
      p_username: p.username, p_display_name: p.display_name, p_birthdate: p.birthdate, p_parental_consent: p.parental_consent,
    })
    if (error) throw error
    return data.session!.user.id
  }

  async deleteAccount() {
    const { data } = await this.db.auth.getSession()
    const id = data.session!.user.id
    for (const bucket of ['videos', 'avatars'] as Bucket[]) {
      for (;;) {
        const { data: files, error } = await this.db.storage.from(bucket).list(id, { limit: 100 })
        if (error) throw error
        if (!files.length) break
        await this.removeFiles(bucket, files.map((f) => `${id}/${f.name}`))
      }
    }
    const { error } = await this.db.rpc('delete_my_account')
    if (error) throw error
    await this.db.auth.signOut({ scope: 'local' })
  }

  async select<T extends TableName>(table: T, q: Query = {}): Promise<Tables[T][]> {
    let r = this.db.from(table as string).select('*')
    for (const [k, v] of Object.entries(q.eq ?? {})) r = v === null ? r.is(k, null) : r.eq(k, v as string)
    for (const [k, v] of Object.entries(q.in ?? {})) {
      if (!v.length) return []
      r = r.in(k, v)
    }
    for (const [k, v] of Object.entries(q.contains ?? {})) r = r.contains(k, v)
    if (q.anyEq) r = r.or(Object.entries(q.anyEq).map(([k, v]) => `${k}.eq.${v}`).join(','))
    if (q.search) {
      // Sonderzeichen der Filtersprache entfernen, damit die Eingabe die Abfrage nicht verändert.
      const text = q.search.text.replace(/[^\p{L}\p{N} ._-]/gu, ' ').trim()
      if (!text) return []
      r = r.or(q.search.columns.map((c) => `${c}.ilike."%${text}%"`).join(','))
    }
    if (q.order) r = r.order(q.order, { ascending: q.ascending ?? false })
    if (q.limit) r = r.limit(q.limit)
    const { data, error } = await r
    if (error) throw error
    return data as Tables[T][]
  }

  async insert<T extends TableName>(table: T, row: Partial<Tables[T]>) {
    const { error } = await this.db.from(table as string).insert(row as never)
    if (error) throw error
  }

  async update<T extends TableName>(table: T, eq: Record<string, unknown>, patch: Partial<Tables[T]>) {
    let r = this.db.from(table as string).update(patch as never)
    for (const [k, v] of Object.entries(eq)) r = v === null ? r.is(k, null) : r.eq(k, v as string)
    const { error } = await r
    if (error) throw error
  }

  async remove(table: TableName, eq: Record<string, unknown>) {
    let r = this.db.from(table).delete()
    for (const [k, v] of Object.entries(eq)) r = r.eq(k, v as string)
    const { error } = await r
    if (error) throw error
  }

  async upload(bucket: Bucket, path: string, blob: Blob) {
    const { error } = await this.db.storage.from(bucket).upload(path, blob, {
      contentType: blob.type.split(';')[0], cacheControl: '31536000',
    })
    if (error) throw error
  }

  async removeFiles(bucket: Bucket, paths: string[]) {
    if (!paths.length) return
    const { error } = await this.db.storage.from(bucket).remove(paths)
    if (error) throw error
  }

  async urls(bucket: Bucket, paths: string[]) {
    const out: Record<string, string> = {}
    if (bucket === 'avatars') {
      for (const p of paths) out[p] = this.db.storage.from(bucket).getPublicUrl(p).data.publicUrl
      return out
    }
    const now = Date.now()
    const missing = paths.filter((p) => (this.links.get(p)?.until ?? 0) < now)
    if (missing.length) {
      const { data, error } = await this.db.storage.from(bucket).createSignedUrls(missing, GUELTIG)
      if (error) throw error
      for (const d of data) if (d.path && d.signedUrl) this.links.set(d.path, { url: d.signedUrl, until: now + (GUELTIG - 1800) * 1000 })
    }
    for (const p of paths) out[p] = this.links.get(p)?.url ?? ''
    return out
  }

  async setBan(user: string, banned: boolean, reason: string) {
    const { error } = await this.db.rpc('admin_set_ban', { p_user: user, p_banned: banned, p_reason: reason })
    if (error) throw error
  }

  async canMessage(user: string) {
    const { data, error } = await this.db.rpc('can_message', { p_user: user })
    if (error) throw error
    return data === true
  }

  async searchHashtags(q: string) {
    const { data, error } = await this.db.rpc('search_hashtags', { p_query: q })
    if (error) throw error
    return data as { tag: string; videos: number }[]
  }

  subscribe(table: 'messages' | 'notifications' | 'comments', cb: () => void) {
    const ch = this.db.channel(`${table}-${++this.channelNr}`)
      .on('postgres_changes', { event: '*', schema: 'public', table }, cb)
      .subscribe()
    return () => void this.db.removeChannel(ch)
  }
}
