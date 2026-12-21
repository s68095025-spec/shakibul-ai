-- Shakibul AI: Phase 1 schema (Supabase / PostgreSQL)
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Large video files are NOT stored in the database, only in Storage.

create extension if not exists pgcrypto;

-- ============ TABLES ============
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (username ~ '^[a-z0-9_]{3,30}$'),
  display_name text not null default '' check (char_length(display_name) <= 60),
  bio text not null default '' check (char_length(bio) <= 500),
  avatar_url text,
  cover_url text,
  role text not null default 'user' check (role in ('user','moderator','owner')),
  suspended boolean not null default false,
  storage_bytes bigint not null default 0,
  created_at timestamptz not null default now()
);

create table public.media_assets (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  bucket text not null,
  path text not null,
  kind text not null check (kind in ('video','image','thumbnail','avatar','cover')),
  mime_type text,
  size_bytes bigint not null check (size_bytes >= 0),
  status text not null default 'uploaded' check (status in ('uploaded','processing','ready','failed')),
  created_at timestamptz not null default now(),
  unique (bucket, path)
);

create table public.videos (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  description text not null default '' check (char_length(description) <= 2000),
  hashtags text[] not null default '{}',
  category text not null default 'entertainment'
    check (category in ('ai_creations','educational','entertainment','technology','photography','video_editing')),
  visibility text not null default 'public' check (visibility in ('public','private','unlisted')),
  status text not null default 'processing' check (status in ('processing','ready','failed','removed')),
  media_asset_id uuid references public.media_assets(id) on delete set null,
  thumbnail_url text,
  view_count bigint not null default 0,
  featured boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.video_likes (
  video_id uuid references public.videos(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  reaction text not null default 'like' check (reaction in ('like','love','wow','fire')),
  created_at timestamptz not null default now(),
  primary key (video_id, user_id)
);

create table public.comments (
  id uuid primary key default gen_random_uuid(),
  video_id uuid not null references public.videos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  is_removed boolean not null default false,
  edited_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.comment_likes (
  comment_id uuid references public.comments(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

create table public.follows (
  follower_id uuid references public.profiles(id) on delete cascade,
  following_id uuid references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  check (follower_id <> following_id)
);

create table public.saved_videos (
  user_id uuid references public.profiles(id) on delete cascade,
  video_id uuid references public.videos(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, video_id)
);

create table public.playlists (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 100),
  visibility text not null default 'public' check (visibility in ('public','private')),
  created_at timestamptz not null default now()
);

create table public.playlist_items (
  playlist_id uuid references public.playlists(id) on delete cascade,
  video_id uuid references public.videos(id) on delete cascade,
  position int not null default 0,
  added_at timestamptz not null default now(),
  primary key (playlist_id, video_id)
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  type text not null check (type in ('follow','like','comment','reply','mention','creator_update','announcement')),
  video_id uuid references public.videos(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.creator_analytics (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  video_id uuid references public.videos(id) on delete cascade,
  day date not null default current_date,
  views bigint not null default 0,
  likes bigint not null default 0,
  comments bigint not null default 0,
  shares bigint not null default 0,
  followers_gained bigint not null default 0,
  unique (owner_id, video_id, day)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check (target_type in ('video','comment','profile')),
  target_id uuid not null,
  reason text not null check (reason in ('spam','abuse','nudity','violence','copyright','other')),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'open' check (status in ('open','reviewed','dismissed','actioned')),
  created_at timestamptz not null default now()
);

create table public.moderation_actions (
  id uuid primary key default gen_random_uuid(),
  moderator_id uuid not null references public.profiles(id),
  action text not null check (action in ('remove_video','restore_video','remove_comment','restore_comment','suspend_user','unsuspend_user','feature_video','unfeature_video')),
  target_type text not null,
  target_id uuid not null,
  note text not null default '',
  created_at timestamptz not null default now()
);

-- ============ INDEXES ============
create index on public.videos (owner_id, created_at desc);
create index on public.videos (visibility, status, created_at desc);
create index on public.videos (category, created_at desc);
create index on public.videos using gin (hashtags);
create index on public.comments (video_id, created_at);
create index on public.comments (parent_id);
create index on public.follows (following_id);
create index on public.video_likes (user_id);
create index on public.notifications (user_id, is_read, created_at desc);
create index on public.reports (status, created_at desc);
create index on public.media_assets (owner_id);

-- ============ HELPERS ============
create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles
    where id = auth.uid() and role in ('moderator','owner') and not suspended);
$$;

create or replace function public.is_active_user() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and not suspended);
$$;

-- Auto-create profile on signup
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, username, display_name)
  values (new.id, 'user_' || substr(replace(new.id::text,'-',''),1,10),
          coalesce(new.raw_user_meta_data->>'display_name',''));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============ ROW LEVEL SECURITY ============
alter table public.profiles enable row level security;
alter table public.media_assets enable row level security;
alter table public.videos enable row level security;
alter table public.video_likes enable row level security;
alter table public.comments enable row level security;
alter table public.comment_likes enable row level security;
alter table public.follows enable row level security;
alter table public.saved_videos enable row level security;
alter table public.playlists enable row level security;
alter table public.playlist_items enable row level security;
alter table public.notifications enable row level security;
alter table public.creator_analytics enable row level security;
alter table public.reports enable row level security;
alter table public.moderation_actions enable row level security;

-- Column-level limits: users cannot edit role, suspended, counters
revoke update on public.profiles from authenticated, anon;
grant update (username, display_name, bio, avatar_url, cover_url) on public.profiles to authenticated;
revoke insert, update on public.videos from authenticated, anon;
grant insert (owner_id, title, description, hashtags, category, visibility, thumbnail_url, media_asset_id)
  on public.videos to authenticated;
grant update (title, description, hashtags, category, visibility, thumbnail_url) on public.videos to authenticated;

-- profiles: public read, own update
create policy profiles_read on public.profiles for select using (true);
create policy profiles_update_own on public.profiles for update
  using (id = auth.uid()) with check (id = auth.uid());

-- media_assets: owner only
create policy assets_owner on public.media_assets for all
  using (owner_id = auth.uid()) with check (owner_id = auth.uid() and public.is_active_user());

-- videos: public+ready readable by all; owner sees own; staff sees all
create policy videos_read on public.videos for select using (
  (visibility = 'public' and status = 'ready') or owner_id = auth.uid() or public.is_staff());
create policy videos_insert on public.videos for insert
  with check (owner_id = auth.uid() and public.is_active_user());
create policy videos_update_own on public.videos for update
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy videos_delete_own on public.videos for delete using (owner_id = auth.uid());

-- likes
create policy vlikes_read on public.video_likes for select using (true);
create policy vlikes_insert on public.video_likes for insert
  with check (user_id = auth.uid() and public.is_active_user());
create policy vlikes_delete on public.video_likes for delete using (user_id = auth.uid());

-- comments: visible if parent video is visible to the viewer
create policy comments_read on public.comments for select using (
  (not is_removed or public.is_staff() or user_id = auth.uid())
  and exists (select 1 from public.videos v where v.id = video_id));
create policy comments_insert on public.comments for insert
  with check (user_id = auth.uid() and public.is_active_user());
create policy comments_update_own on public.comments for update
  using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy comments_delete_own on public.comments for delete using (user_id = auth.uid());
revoke update on public.comments from authenticated;
grant update (body) on public.comments to authenticated;

create policy clikes_read on public.comment_likes for select using (true);
create policy clikes_insert on public.comment_likes for insert
  with check (user_id = auth.uid() and public.is_active_user());
create policy clikes_delete on public.comment_likes for delete using (user_id = auth.uid());

-- follows
create policy follows_read on public.follows for select using (true);
create policy follows_insert on public.follows for insert
  with check (follower_id = auth.uid() and public.is_active_user());
create policy follows_delete on public.follows for delete using (follower_id = auth.uid());

-- saved videos: private to user
create policy saved_own on public.saved_videos for all
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- playlists
create policy playlists_read on public.playlists for select using (visibility = 'public' or owner_id = auth.uid());
create policy playlists_write on public.playlists for all
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy pitems_read on public.playlist_items for select using (
  exists (select 1 from public.playlists p where p.id = playlist_id));
create policy pitems_write on public.playlist_items for all
  using (exists (select 1 from public.playlists p where p.id = playlist_id and p.owner_id = auth.uid()))
  with check (exists (select 1 from public.playlists p where p.id = playlist_id and p.owner_id = auth.uid()));

-- notifications: own only (rows are created by triggers below)
create policy notif_read on public.notifications for select using (user_id = auth.uid());
create policy notif_update on public.notifications for update using (user_id = auth.uid());
revoke update on public.notifications from authenticated;
grant update (is_read) on public.notifications to authenticated;
create policy notif_delete on public.notifications for delete using (user_id = auth.uid());

-- analytics: creator sees own data only; written only by server functions
create policy analytics_own on public.creator_analytics for select using (owner_id = auth.uid());

-- reports: anyone signed in can file; reporter sees own; staff sees all
create policy reports_insert on public.reports for insert
  with check (reporter_id = auth.uid() and public.is_active_user());
create policy reports_read on public.reports for select using (reporter_id = auth.uid() or public.is_staff());
create policy reports_staff_update on public.reports for update using (public.is_staff());

-- moderation log: staff read only; written only by functions
create policy modlog_read on public.moderation_actions for select using (public.is_staff());

-- ============ SERVER FUNCTIONS ============
-- Real view counting (no fake views). Call from the player after real playback starts.
create or replace function public.record_view(p_video uuid) returns void
language plpgsql security definer set search_path = public as $$
declare v public.videos;
begin
  select * into v from public.videos where id = p_video and visibility in ('public','unlisted') and status = 'ready';
  if not found then return; end if;
  update public.videos set view_count = view_count + 1 where id = p_video;
  insert into public.creator_analytics (owner_id, video_id, day, views)
  values (v.owner_id, p_video, current_date, 1)
  on conflict (owner_id, video_id, day) do update set views = creator_analytics.views + 1;
end $$;

-- Unlisted videos: viewable only by someone who has the link (id)
create or replace function public.get_unlisted_video(p_id uuid) returns setof public.videos
language sql stable security definer set search_path = public as $$
  select * from public.videos where id = p_id and visibility in ('public','unlisted') and status = 'ready';
$$;

-- Staff moderation with audit log
create or replace function public.moderate(p_action text, p_type text, p_id uuid, p_note text default '')
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'not allowed'; end if;
  if p_action = 'remove_video' then update public.videos set status = 'removed' where id = p_id;
  elsif p_action = 'restore_video' then update public.videos set status = 'ready' where id = p_id;
  elsif p_action = 'remove_comment' then update public.comments set is_removed = true where id = p_id;
  elsif p_action = 'restore_comment' then update public.comments set is_removed = false where id = p_id;
  elsif p_action = 'suspend_user' then update public.profiles set suspended = true where id = p_id;
  elsif p_action = 'unsuspend_user' then update public.profiles set suspended = false where id = p_id;
  elsif p_action = 'feature_video' then update public.videos set featured = true where id = p_id;
  elsif p_action = 'unfeature_video' then update public.videos set featured = false where id = p_id;
  else raise exception 'unknown action'; end if;
  insert into public.moderation_actions (moderator_id, action, target_type, target_id, note)
  values (auth.uid(), p_action, p_type, p_id, p_note);
end $$;

-- Spam protection: max 10 comments per minute per user
create or replace function public.limit_comments() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from public.comments where user_id = new.user_id
      and created_at > now() - interval '1 minute') >= 10 then
    raise exception 'too many comments, slow down';
  end if;
  return new;
end $$;
create trigger comments_rate before insert on public.comments
  for each row execute function public.limit_comments();

-- Notifications via triggers
create or replace function public.notify_comment() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid; parent_user uuid;
begin
  select owner_id into owner from public.videos where id = new.video_id;
  if new.parent_id is not null then
    select user_id into parent_user from public.comments where id = new.parent_id;
    if parent_user <> new.user_id then
      insert into public.notifications (user_id, actor_id, type, video_id, comment_id)
      values (parent_user, new.user_id, 'reply', new.video_id, new.id);
    end if;
  end if;
  if owner <> new.user_id and owner is distinct from parent_user then
    insert into public.notifications (user_id, actor_id, type, video_id, comment_id)
    values (owner, new.user_id, 'comment', new.video_id, new.id);
  end if;
  insert into public.creator_analytics (owner_id, video_id, day, comments)
  values (owner, new.video_id, current_date, 1)
  on conflict (owner_id, video_id, day) do update set comments = creator_analytics.comments + 1;
  return new;
end $$;
create trigger comments_notify after insert on public.comments
  for each row execute function public.notify_comment();

create or replace function public.notify_like() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid;
begin
  select owner_id into owner from public.videos where id = new.video_id;
  if owner <> new.user_id then
    insert into public.notifications (user_id, actor_id, type, video_id)
    values (owner, new.user_id, 'like', new.video_id);
  end if;
  insert into public.creator_analytics (owner_id, video_id, day, likes)
  values (owner, new.video_id, current_date, 1)
  on conflict (owner_id, video_id, day) do update set likes = creator_analytics.likes + 1;
  return new;
end $$;
create trigger likes_notify after insert on public.video_likes
  for each row execute function public.notify_like();

create or replace function public.notify_follow() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.notifications (user_id, actor_id, type) values (new.following_id, new.follower_id, 'follow');
  insert into public.creator_analytics (owner_id, video_id, day, followers_gained)
  values (new.following_id, null, current_date, 1)
  on conflict (owner_id, video_id, day) do update set followers_gained = creator_analytics.followers_gained + 1;
  return new;
end $$;
create trigger follows_notify after insert on public.follows
  for each row execute function public.notify_follow();

-- ============ STORAGE BUCKETS ============
insert into storage.buckets (id, name, public) values
  ('avatars','avatars',true), ('thumbnails','thumbnails',true), ('videos','videos',false)
  on conflict (id) do nothing;

-- Files must live under a folder named with the user's id: <user_id>/filename
create policy "public read avatars" on storage.objects for select using (bucket_id in ('avatars','thumbnails'));
create policy "owner write public buckets" on storage.objects for insert to authenticated
  with check (bucket_id in ('avatars','thumbnails') and (storage.foldername(name))[1] = auth.uid()::text);
create policy "owner write videos" on storage.objects for insert to authenticated
  with check (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "owner read videos" on storage.objects for select to authenticated
  using (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "owner delete own files" on storage.objects for delete to authenticated
  using ((storage.foldername(name))[1] = auth.uid()::text);

-- ============ MAKE YOURSELF THE OWNER (run AFTER you sign up on the site) ============
-- update public.profiles set role = 'owner' where username = 'YOUR_USERNAME';
