export type Profile = {
  id: string; username: string; display_name: string; bio: string; avatar_path: string | null
  is_private: boolean; is_admin: boolean; banned_at: string | null; ban_reason: string | null
  followers_count: number; following_count: number; created_at: string; demo?: boolean
}
export type ProfileDetails = { user_id: string; birthdate: string; parental_consent: boolean; rules_accepted_at: string }
export type Visibility = 'public' | 'private'
export type VideoRow = {
  id: string; user_id: string; video_path: string; cover_path: string; description: string; hashtags: string[]
  visibility: Visibility; music_title: string | null; duration: number
  likes_count: number; comments_count: number; saves_count: number; views_count: number; watch_seconds: number
  created_at: string
}
export type Video = VideoRow & { author: Profile; liked: boolean; saved: boolean; videoUrl: string; coverUrl: string }
export type MarkRow = { user_id: string; video_id: string; created_at: string }
export type ViewRow = { id: string; user_id: string; video_id: string; seconds: number; created_at: string }
export type CommentRow = { id: string; video_id: string; user_id: string; parent_id: string | null; body: string; created_at: string }
export type Comment = CommentRow & { author: Profile }
export type FollowRow = { follower_id: string; followee_id: string; status: 'pending' | 'accepted'; created_at: string }
export type BlockRow = { user_id: string; blocked_id: string; created_at: string }
export type MessageRow = {
  id: string; sender_id: string; recipient_id: string; body: string; video_id: string | null
  read_at: string | null; created_at: string
}
export type NotificationRow = {
  id: string; user_id: string; actor_id: string | null; type: string; video_id: string | null
  comment_id: string | null; text: string | null; read_at: string | null; created_at: string
}
export type TargetType = 'video' | 'comment' | 'profile'
export type ReportRow = {
  id: string; reporter_id: string | null; target_type: TargetType; target_id: string; reason: string
  details: string; status: 'open' | 'closed'; created_at: string
}

export type Tables = {
  profiles: Profile; profile_details: ProfileDetails; videos: VideoRow; likes: MarkRow; saves: MarkRow
  views: ViewRow; comments: CommentRow; follows: FollowRow; blocks: BlockRow; messages: MessageRow
  notifications: NotificationRow; reports: ReportRow
}
export type TableName = keyof Tables
export type Bucket = 'videos' | 'avatars'

export type Query = {
  eq?: Record<string, unknown>
  /** Mindestens eine dieser Spalten hat den Wert. */
  anyEq?: Record<string, string>
  in?: Record<string, string[]>
  contains?: Record<string, string[]>
  search?: { columns: string[]; text: string }
  order?: string
  ascending?: boolean
  limit?: number
}

export type NewProfile = { username: string; display_name: string; birthdate: string; parental_consent: boolean }

/** Gemeinsame Schnittstelle: einmal auf dem Gerät (IndexedDB), einmal mit Supabase. */
export interface Store {
  mode: 'geraet' | 'online'
  /** Liefert die eigene ID, falls schon ein Profil besteht. */
  init(): Promise<string | null>
  createProfile(p: NewProfile): Promise<string>
  deleteAccount(): Promise<void>
  select<T extends TableName>(table: T, q?: Query): Promise<Tables[T][]>
  insert<T extends TableName>(table: T, row: Partial<Tables[T]>): Promise<void>
  update<T extends TableName>(table: T, eq: Record<string, unknown>, patch: Partial<Tables[T]>): Promise<void>
  remove(table: TableName, eq: Record<string, unknown>): Promise<void>
  upload(bucket: Bucket, path: string, blob: Blob): Promise<void>
  removeFiles(bucket: Bucket, paths: string[]): Promise<void>
  urls(bucket: Bucket, paths: string[]): Promise<Record<string, string>>
  setBan(user: string, banned: boolean, reason: string): Promise<void>
  canMessage(user: string): Promise<boolean>
  searchHashtags(q: string): Promise<{ tag: string; videos: number }[]>
  subscribe(table: 'messages' | 'notifications' | 'comments', cb: () => void): () => void
}
