-- Wuselo: komplettes Datenbankschema.
-- Im Supabase-Dashboard unter "SQL Editor" einfügen und einmal ausführen.

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

-- ───────────────────────────── Tabellen ─────────────────────────────

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9._]{3,24}$'),
  display_name text not null check (char_length(display_name) between 1 and 40),
  bio text not null default '' check (char_length(bio) <= 200),
  avatar_path text check (avatar_path is null or avatar_path like id::text || '/%'),
  is_private boolean not null default false,
  is_admin boolean not null default false,
  banned_at timestamptz,
  ban_reason text,
  followers_count integer not null default 0,
  following_count integer not null default 0,
  created_at timestamptz not null default now()
);

-- Geburtsdatum liegt getrennt, damit andere Nutzer es nie lesen können.
create table public.profile_details (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  birthdate date not null,
  parental_consent boolean not null default false,
  rules_accepted_at timestamptz not null default now()
);

create table public.videos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  -- Pfade müssen im eigenen Ordner liegen, sonst ließen sich fremde Dateien freischalten.
  video_path text not null check (video_path like user_id::text || '/%'),
  cover_path text not null check (cover_path like user_id::text || '/%'),
  description text not null default '' check (char_length(description) <= 300),
  hashtags text[] not null default '{}' check (cardinality(hashtags) <= 10),
  visibility text not null default 'public' check (visibility in ('public', 'private')),
  music_title text check (char_length(music_title) <= 80),
  duration numeric not null check (duration > 0 and duration <= 61),
  likes_count integer not null default 0,
  comments_count integer not null default 0,
  saves_count integer not null default 0,
  views_count integer not null default 0,
  watch_seconds numeric not null default 0,
  created_at timestamptz not null default now()
);
create index videos_user_idx on public.videos (user_id, created_at desc);
create index videos_created_idx on public.videos (created_at desc);
create index videos_tags_idx on public.videos using gin (hashtags);
create index videos_path_idx on public.videos (video_path);
create index videos_cover_idx on public.videos (cover_path);

create table public.likes (
  user_id uuid not null references public.profiles (id) on delete cascade,
  video_id uuid not null references public.videos (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, video_id)
);
create index likes_video_idx on public.likes (video_id);

create table public.saves (
  user_id uuid not null references public.profiles (id) on delete cascade,
  video_id uuid not null references public.videos (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, video_id)
);
create index saves_video_idx on public.saves (video_id);

create table public.views (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  video_id uuid not null references public.videos (id) on delete cascade,
  seconds numeric not null check (seconds >= 0 and seconds <= 600),
  created_at timestamptz not null default now()
);
create index views_user_idx on public.views (user_id, created_at desc);
create index views_video_idx on public.views (video_id);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  video_id uuid not null references public.videos (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  parent_id uuid references public.comments (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create index comments_video_idx on public.comments (video_id, created_at);
create index comments_user_idx on public.comments (user_id, created_at desc);
create index comments_parent_idx on public.comments (parent_id);

create table public.follows (
  follower_id uuid not null references public.profiles (id) on delete cascade,
  followee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (follower_id, followee_id),
  check (follower_id <> followee_id)
);
create index follows_followee_idx on public.follows (followee_id);

create table public.blocks (
  user_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, blocked_id),
  check (user_id <> blocked_id)
);
create index blocks_blocked_idx on public.blocks (blocked_id);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles (id) on delete cascade,
  recipient_id uuid not null references public.profiles (id) on delete cascade,
  body text not null default '' check (char_length(body) <= 1000),
  video_id uuid references public.videos (id) on delete set null,
  read_at timestamptz,
  created_at timestamptz not null default now(),
  check (sender_id <> recipient_id)
);
create index messages_sender_idx on public.messages (sender_id, created_at desc);
create index messages_recipient_idx on public.messages (recipient_id, created_at desc);
create index messages_video_idx on public.messages (video_id);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  actor_id uuid references public.profiles (id) on delete cascade,
  type text not null,
  video_id uuid references public.videos (id) on delete cascade,
  comment_id uuid references public.comments (id) on delete cascade,
  text text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);
create index notifications_actor_idx on public.notifications (actor_id);
create index notifications_video_idx on public.notifications (video_id);
create index notifications_comment_idx on public.notifications (comment_id);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles (id) on delete set null,
  target_type text not null check (target_type in ('video', 'comment', 'profile')),
  target_id uuid not null,
  reason text not null check (char_length(reason) between 1 and 80),
  details text not null default '' check (char_length(details) <= 500),
  status text not null default 'open' check (status in ('open', 'closed')),
  created_at timestamptz not null default now()
);
create index reports_status_idx on public.reports (status, created_at);
create unique index reports_once_idx on public.reports (reporter_id, target_type, target_id) where status = 'open';

-- ───────────────────────────── Prüffunktionen für RLS ─────────────────────────────

create function private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles
                 where id = (select auth.uid()) and is_admin and banned_at is null)
$$;

create function private.is_active() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.profiles where id = (select auth.uid()) and banned_at is null)
$$;

create function private.is_blocked(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks
                 where (user_id = (select auth.uid()) and blocked_id = other)
                    or (user_id = other and blocked_id = (select auth.uid())))
$$;

create function private.has_blocked_me(other uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where user_id = other and blocked_id = (select auth.uid()))
$$;

create function private.can_view_owner(owner uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select owner = (select auth.uid())
    or private.is_admin()
    or (private.is_active()
        and not private.is_blocked(owner)
        and exists (
          select 1 from public.profiles p
          where p.id = owner and p.banned_at is null
            and (not p.is_private or exists (
              select 1 from public.follows f
              where f.follower_id = (select auth.uid()) and f.followee_id = owner and f.status = 'accepted'))))
$$;

create function private.can_view_video(vid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.videos v
                 where v.id = vid
                   and (v.user_id = (select auth.uid())
                        or (v.visibility = 'public' and private.can_view_owner(v.user_id))))
$$;

create function private.can_view_file(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.videos v
                 where (v.video_path = path or v.cover_path = path)
                   and (v.user_id = (select auth.uid())
                        or (v.visibility = 'public' and private.can_view_owner(v.user_id))))
$$;

-- Privatkonten und Minderjährige bekommen nur Post von Leuten, denen sie folgen
-- oder denen sie selbst schon geschrieben haben.
create function private.can_message(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.is_active()
    and not private.is_blocked(target)
    and exists (
      select 1 from public.profiles p left join public.profile_details d on d.user_id = p.id
      where p.id = target and p.banned_at is null
        and ((not p.is_private and d.birthdate <= current_date - interval '18 years')
          or exists (select 1 from public.follows f
                     where f.follower_id = target and f.followee_id = (select auth.uid()) and f.status = 'accepted')
          or exists (select 1 from public.messages m
                     where m.sender_id = target and m.recipient_id = (select auth.uid()))))
$$;

-- ───────────────────────────── Trigger ─────────────────────────────

create function private.notify(p_user uuid, p_actor uuid, p_type text, p_video uuid default null,
                               p_comment uuid default null, p_text text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_user is null or p_user = p_actor then return; end if;
  if exists (select 1 from public.blocks where user_id = p_user and blocked_id = p_actor) then return; end if;
  insert into public.notifications (user_id, actor_id, type, video_id, comment_id, text)
  values (p_user, p_actor, p_type, p_video, p_comment, left(p_text, 140));
end $$;

create function private.on_like() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    update public.videos set likes_count = likes_count + 1 where id = new.video_id;
    perform private.notify((select user_id from public.videos where id = new.video_id), new.user_id, 'like', new.video_id);
  else
    update public.videos set likes_count = greatest(likes_count - 1, 0) where id = old.video_id;
    delete from public.notifications where actor_id = old.user_id and video_id = old.video_id and type = 'like';
  end if;
  return null;
end $$;
create trigger likes_changed after insert or delete on public.likes
  for each row execute function private.on_like();

create function private.on_save() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    update public.videos set saves_count = saves_count + 1 where id = new.video_id;
  else
    update public.videos set saves_count = greatest(saves_count - 1, 0) where id = old.video_id;
  end if;
  return null;
end $$;
create trigger saves_changed after insert or delete on public.saves
  for each row execute function private.on_save();

create function private.on_view() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.videos set views_count = views_count + 1, watch_seconds = watch_seconds + new.seconds
  where id = new.video_id and user_id <> new.user_id;
  return null;
end $$;
create trigger views_added after insert on public.views
  for each row execute function private.on_view();

-- Antworten gehören immer zum selben Video wie der Kommentar darüber.
create function private.before_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.comments;
begin
  if new.parent_id is not null then
    select * into p from public.comments where id = new.parent_id;
    if p.id is null or p.video_id <> new.video_id then
      raise exception 'Kommentar nicht gefunden';
    end if;
  end if;
  return new;
end $$;
create trigger comments_check before insert on public.comments
  for each row execute function private.before_comment();

create function private.on_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare owner uuid; parent_owner uuid;
begin
  if tg_op = 'INSERT' then
    update public.videos set comments_count = comments_count + 1 where id = new.video_id returning user_id into owner;
    select user_id into parent_owner from public.comments where id = new.parent_id;
    if parent_owner is not null then
      perform private.notify(parent_owner, new.user_id, 'reply', new.video_id, new.id, new.body);
    end if;
    if owner is distinct from parent_owner then
      perform private.notify(owner, new.user_id, 'comment', new.video_id, new.id, new.body);
    end if;
  else
    update public.videos set comments_count = greatest(comments_count - 1, 0) where id = old.video_id returning user_id into owner;
    if owner is not null and owner <> (select auth.uid()) and old.user_id <> (select auth.uid()) and private.is_admin()
       and exists (select 1 from public.profiles where id = old.user_id) then
      perform private.notify(old.user_id, null, 'comment_removed', null, null, old.body);
    end if;
  end if;
  return null;
end $$;
create trigger comments_changed after insert or delete on public.comments
  for each row execute function private.on_comment();

create function private.on_video_delete() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.user_id <> (select auth.uid()) and private.is_admin()
     and exists (select 1 from public.profiles where id = old.user_id) then
    perform private.notify(old.user_id, null, 'video_removed', null, null, old.description);
  end if;
  return null;
end $$;
create trigger videos_deleted after delete on public.videos
  for each row execute function private.on_video_delete();

create function private.before_video() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.hashtags := coalesce((select array_agg(distinct t) from (
    select lower(regexp_replace(x, '[^[:alnum:]_]', '', 'g')) as t from unnest(new.hashtags) x) s
    where t <> '' and char_length(t) <= 40), '{}');
  return new;
end $$;
create trigger videos_clean before insert or update of hashtags on public.videos
  for each row execute function private.before_video();

create function private.before_follow() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.status := case when (select is_private from public.profiles where id = new.followee_id)
                     then 'pending' else 'accepted' end;
  return new;
end $$;
create trigger follows_status before insert on public.follows
  for each row execute function private.before_follow();

create function private.on_follow() returns trigger
language plpgsql security definer set search_path = '' as $$
declare delta integer := 0; a uuid; b uuid;
begin
  if tg_op = 'INSERT' then
    a := new.follower_id; b := new.followee_id;
    if new.status = 'accepted' then delta := 1; end if;
    perform private.notify(b, a, case when new.status = 'accepted' then 'follow' else 'follow_request' end);
  elsif tg_op = 'UPDATE' then
    a := new.follower_id; b := new.followee_id;
    if old.status = 'pending' and new.status = 'accepted' then
      delta := 1;
      update public.notifications set type = 'follow' where user_id = b and actor_id = a and type = 'follow_request';
      perform private.notify(a, b, 'follow_accepted');
    end if;
  else
    a := old.follower_id; b := old.followee_id;
    if old.status = 'accepted' then delta := -1; end if;
    delete from public.notifications where user_id = b and actor_id = a and type in ('follow', 'follow_request');
  end if;
  if delta <> 0 then
    update public.profiles set following_count = greatest(following_count + delta, 0) where id = a;
    update public.profiles set followers_count = greatest(followers_count + delta, 0) where id = b;
  end if;
  return null;
end $$;
create trigger follows_changed after insert or update or delete on public.follows
  for each row execute function private.on_follow();

-- Wird ein Konto öffentlich, gelten offene Anfragen als angenommen.
create function private.on_profile_public() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.follows set status = 'accepted' where followee_id = new.id and status = 'pending';
  return null;
end $$;
create trigger profiles_public after update of is_private on public.profiles
  for each row when (old.is_private and not new.is_private) execute function private.on_profile_public();

create function private.on_block() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.follows
  where (follower_id = new.user_id and followee_id = new.blocked_id)
     or (follower_id = new.blocked_id and followee_id = new.user_id);
  delete from public.notifications where user_id = new.user_id and actor_id = new.blocked_id;
  return null;
end $$;
create trigger blocks_added after insert on public.blocks
  for each row execute function private.on_block();

-- Bremse gegen Spam: höchstens N Einträge pro Minute und Person.
create function private.rate_limit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  execute format('select count(*) from public.%I where %I = $1 and created_at > now() - interval ''1 minute''',
                 tg_table_name, tg_argv[0]) into n using (select auth.uid());
  if n >= tg_argv[1]::integer then
    raise exception 'Zu schnell. Warte kurz und versuche es noch einmal.';
  end if;
  return new;
end $$;
create trigger comments_rate before insert on public.comments for each row execute function private.rate_limit('user_id', '20');
create trigger messages_rate before insert on public.messages for each row execute function private.rate_limit('sender_id', '40');
create trigger reports_rate before insert on public.reports for each row execute function private.rate_limit('reporter_id', '10');
create trigger videos_rate before insert on public.videos for each row execute function private.rate_limit('user_id', '5');
create trigger follows_rate before insert on public.follows for each row execute function private.rate_limit('follower_id', '40');
create trigger views_rate before insert on public.views for each row execute function private.rate_limit('user_id', '120');

-- ───────────────────────────── Aufrufbare Funktionen ─────────────────────────────

create function public.create_profile(p_username text, p_display_name text, p_birthdate date, p_parental_consent boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'Nicht angemeldet'; end if;
  if p_birthdate is null or p_birthdate < date '1900-01-01' or p_birthdate > current_date - interval '13 years' then
    raise exception 'Wuselo ist erst ab 13 Jahren erlaubt.';
  end if;
  if p_birthdate > current_date - interval '16 years' and not coalesce(p_parental_consent, false) then
    raise exception 'Unter 16 Jahren brauchst du die Erlaubnis deiner Eltern.';
  end if;
  insert into public.profiles (id, username, display_name, is_private)
  values ((select auth.uid()), lower(p_username), btrim(p_display_name), p_birthdate > current_date - interval '18 years');
  insert into public.profile_details (user_id, birthdate, parental_consent)
  values ((select auth.uid()), p_birthdate, coalesce(p_parental_consent, false));
end $$;

create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if (select auth.uid()) is null then raise exception 'Nicht angemeldet'; end if;
  delete from auth.users where id = (select auth.uid());
end $$;

create function public.admin_set_ban(p_user uuid, p_banned boolean, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.is_admin() then raise exception 'Nur für Admins'; end if;
  if p_user = (select auth.uid()) then raise exception 'Du kannst dich nicht selbst sperren.'; end if;
  update public.profiles
  set banned_at = case when p_banned then now() end,
      ban_reason = case when p_banned then left(p_reason, 200) end
  where id = p_user;
end $$;

create function public.can_message(p_user uuid) returns boolean
language sql stable security invoker set search_path = '' as $$ select private.can_message(p_user) $$;

create function public.search_hashtags(p_query text) returns table (tag text, videos bigint)
language sql stable security invoker set search_path = '' as $$
  select t, count(*) from public.videos v, unnest(v.hashtags) t
  where v.visibility = 'public' and starts_with(t, lower(p_query))
  group by t order by count(*) desc, t limit 20
$$;

revoke execute on all functions in schema public from public, anon;
grant execute on function public.create_profile, public.delete_my_account, public.admin_set_ban,
  public.can_message, public.search_hashtags to authenticated;
revoke execute on all functions in schema private from public;
grant execute on function private.is_admin, private.is_active, private.is_blocked, private.has_blocked_me,
  private.can_view_owner, private.can_view_video, private.can_view_file, private.can_message to authenticated;

-- ───────────────────────────── Rechte und RLS ─────────────────────────────

alter table public.profiles enable row level security;
alter table public.profile_details enable row level security;
alter table public.videos enable row level security;
alter table public.likes enable row level security;
alter table public.saves enable row level security;
alter table public.views enable row level security;
alter table public.comments enable row level security;
alter table public.follows enable row level security;
alter table public.blocks enable row level security;
alter table public.messages enable row level security;
alter table public.notifications enable row level security;
alter table public.reports enable row level security;

-- Spaltengenaue Rechte: Zähler, Adminstatus und Sperren sind für niemanden direkt änderbar.
revoke all on public.profiles, public.profile_details, public.videos, public.likes, public.saves, public.views,
  public.comments, public.follows, public.blocks, public.messages, public.notifications, public.reports
  from anon, authenticated;
grant select on public.profiles, public.profile_details, public.videos, public.likes, public.saves, public.views,
  public.comments, public.follows, public.blocks, public.messages, public.notifications, public.reports to authenticated;
grant update (username, display_name, bio, avatar_path, is_private) on public.profiles to authenticated;
grant insert (id, user_id, video_path, cover_path, description, hashtags, visibility, music_title, duration),
  update (description, hashtags, visibility), delete on public.videos to authenticated;
grant insert (user_id, video_id), delete on public.likes, public.saves to authenticated;
grant insert (user_id, video_id, seconds) on public.views to authenticated;
grant insert (video_id, user_id, parent_id, body), delete on public.comments to authenticated;
grant insert (follower_id, followee_id), update (status), delete on public.follows to authenticated;
grant insert (user_id, blocked_id), delete on public.blocks to authenticated;
grant insert (sender_id, recipient_id, body, video_id), update (read_at) on public.messages to authenticated;
grant update (read_at), delete on public.notifications to authenticated;
grant insert (reporter_id, target_type, target_id, reason, details), update (status) on public.reports to authenticated;

create policy "Profile sehen" on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin())
         or (banned_at is null and not private.has_blocked_me(id)));
create policy "Eigenes Profil ändern" on public.profiles for update to authenticated
  using (id = (select auth.uid()) and (select private.is_active())) with check (id = (select auth.uid()));

create policy "Eigene Angaben sehen" on public.profile_details for select to authenticated
  using (user_id = (select auth.uid()));

create policy "Videos sehen" on public.videos for select to authenticated
  using (user_id = (select auth.uid()) or (visibility = 'public' and private.can_view_owner(user_id)));
create policy "Eigene Videos anlegen" on public.videos for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active()));
create policy "Eigene Videos ändern" on public.videos for update to authenticated
  using (user_id = (select auth.uid()) and (select private.is_active())) with check (user_id = (select auth.uid()));
create policy "Eigene Videos löschen, Admin alle" on public.videos for delete to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin()));

create policy "Eigene Likes sehen" on public.likes for select to authenticated using (user_id = (select auth.uid()));
create policy "Liken" on public.likes for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active()) and private.can_view_video(video_id));
create policy "Like entfernen" on public.likes for delete to authenticated using (user_id = (select auth.uid()));

create policy "Eigene Merkliste sehen" on public.saves for select to authenticated using (user_id = (select auth.uid()));
create policy "Merken" on public.saves for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active()) and private.can_view_video(video_id));
create policy "Nicht mehr merken" on public.saves for delete to authenticated using (user_id = (select auth.uid()));

create policy "Eigene Wiedergaben sehen" on public.views for select to authenticated using (user_id = (select auth.uid()));
create policy "Wiedergabe zählen" on public.views for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active()) and private.can_view_video(video_id));

create policy "Kommentare sehen" on public.comments for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin())
         or (private.can_view_video(video_id) and not private.is_blocked(user_id)));
create policy "Kommentieren" on public.comments for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.is_active()) and private.can_view_video(video_id));
create policy "Kommentar löschen" on public.comments for delete to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin())
         or exists (select 1 from public.videos v where v.id = video_id and v.user_id = (select auth.uid())));

create policy "Eigene Folgebeziehungen sehen" on public.follows for select to authenticated
  using ((select auth.uid()) in (follower_id, followee_id));
create policy "Folgen" on public.follows for insert to authenticated
  with check (follower_id = (select auth.uid()) and (select private.is_active()) and not private.is_blocked(followee_id));
create policy "Anfrage annehmen" on public.follows for update to authenticated
  using (followee_id = (select auth.uid())) with check (followee_id = (select auth.uid()) and status = 'accepted');
create policy "Entfolgen oder Follower entfernen" on public.follows for delete to authenticated
  using ((select auth.uid()) in (follower_id, followee_id));

create policy "Eigene Blockierliste sehen" on public.blocks for select to authenticated using (user_id = (select auth.uid()));
create policy "Blockieren" on public.blocks for insert to authenticated with check (user_id = (select auth.uid()));
create policy "Blockierung aufheben" on public.blocks for delete to authenticated using (user_id = (select auth.uid()));

create policy "Eigene Nachrichten sehen" on public.messages for select to authenticated
  using ((select auth.uid()) in (sender_id, recipient_id));
create policy "Nachricht senden" on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and private.can_message(recipient_id)
              and (video_id is null or private.can_view_video(video_id))
              and (video_id is not null or btrim(body) <> ''));
create policy "Als gelesen markieren" on public.messages for update to authenticated
  using (recipient_id = (select auth.uid())) with check (recipient_id = (select auth.uid()));

create policy "Eigene Mitteilungen sehen" on public.notifications for select to authenticated using (user_id = (select auth.uid()));
create policy "Mitteilung als gelesen markieren" on public.notifications for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "Mitteilung löschen" on public.notifications for delete to authenticated using (user_id = (select auth.uid()));

create policy "Eigene Meldungen sehen, Admin alle" on public.reports for select to authenticated
  using (reporter_id = (select auth.uid()) or (select private.is_admin()));
create policy "Melden" on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid()) and (select private.is_active()));
create policy "Meldung bearbeiten" on public.reports for update to authenticated
  using ((select private.is_admin())) with check ((select private.is_admin()));

-- ───────────────────────────── Dateispeicher ─────────────────────────────

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('videos', 'videos', false, 52428800, array['video/mp4', 'video/webm', 'image/jpeg']),
  ('avatars', 'avatars', true, 2097152, array['image/jpeg']);

create policy "Sichtbare Dateien laden" on storage.objects for select to authenticated
  using ((bucket_id = 'videos' and ((storage.foldername(name))[1] = (select auth.uid())::text or private.can_view_file(name)))
      or (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text));
create policy "In eigenen Ordner hochladen" on storage.objects for insert to authenticated
  with check (bucket_id in ('videos', 'avatars') and (storage.foldername(name))[1] = (select auth.uid())::text
              and (select private.is_active()));
create policy "Eigene Dateien löschen, Admin alle Videos" on storage.objects for delete to authenticated
  using ((bucket_id in ('videos', 'avatars') and (storage.foldername(name))[1] = (select auth.uid())::text)
      or (bucket_id = 'videos' and (select private.is_admin()) and private.can_view_file(name)));

-- ───────────────────────────── Echtzeit ─────────────────────────────

alter publication supabase_realtime add table public.messages, public.notifications, public.comments;
