-- FORGE initial production-oriented schema. Apply through Supabase CLI/migrations.
-- All client-facing tables have RLS enabled. Never put service_role keys in Flutter.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[A-Za-z0-9_]{3,24}$'),
  display_name text not null default '',
  bio text not null default '' check (char_length(bio) <= 500),
  avatar_url text,
  tier text not null default 'brother' check (tier in ('brother','mentor','admin')),
  is_verified boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare uname text;
begin
  uname := coalesce(new.raw_user_meta_data ->> 'username', split_part(new.email, '@', 1));
  insert into public.profiles(id, username, display_name)
  values(new.id, uname, uname)
  on conflict (id) do nothing;
  return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

-- The project may already have Auth users when the database migrations are
-- first applied. Backfill their profiles so existing accounts can use the app.
do $$
declare
  existing_user record;
  candidate text;
begin
  for existing_user in
    select id, email, raw_user_meta_data from auth.users order by created_at
  loop
    candidate := coalesce(
      nullif(existing_user.raw_user_meta_data ->> 'username', ''),
      split_part(coalesce(existing_user.email, ''), '@', 1),
      'brother'
    );
    candidate := left(regexp_replace(candidate, '[^A-Za-z0-9_]', '_', 'g'), 24);
    if candidate !~ '^[A-Za-z0-9_]{3,24}$' then
      candidate := 'brother_' || left(replace(existing_user.id::text, '-', ''), 12);
    end if;
    if exists (
      select 1 from public.profiles p
      where p.username = candidate and p.id <> existing_user.id
    ) then
      candidate := 'brother_' || left(replace(existing_user.id::text, '-', ''), 12);
    end if;

    insert into public.profiles(id, username, display_name)
      values (
        existing_user.id,
        candidate,
        coalesce(nullif(existing_user.raw_user_meta_data ->> 'display_name', ''), candidate)
      )
      on conflict (id) do nothing;
  end loop;
end;
$$;

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null default '' check (char_length(body) <= 5000),
  media_path text,
  visibility text not null default 'community' check (visibility in ('community','followers','private')),
  is_anonymous boolean not null default false,
  status text not null default 'published' check (status in ('published','hidden','removed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint post_has_content check (char_length(trim(body)) > 0 or media_path is not null)
);
create index if not exists posts_created_idx on public.posts(created_at desc) where status = 'published';
create index if not exists posts_author_idx on public.posts(author_id, created_at desc);

create table if not exists public.post_comments (
  id uuid primary key default gen_random_uuid(), post_id uuid not null references public.posts(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);
create table if not exists public.post_likes (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key(post_id,user_id)
);

create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key(blocker_id,blocked_id),
  check(blocker_id <> blocked_id)
);
create table if not exists public.content_reports (
  id uuid primary key default gen_random_uuid(), reporter_id uuid not null references public.profiles(id) on delete cascade,
  target_type text not null check(target_type in ('user','post','comment','message')),
  target_id uuid not null, reason text not null check(char_length(reason) between 3 and 1000),
  status text not null default 'open' check(status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(), title text,
  is_group boolean not null default false,
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now()
);
create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(), last_read_at timestamptz,
  primary key(conversation_id,user_id)
);
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(), conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null default '' check(char_length(body) <= 5000), media_path text,
  created_at timestamptz not null default now(), edited_at timestamptz,
  deleted_at timestamptz,
  check(char_length(trim(body)) > 0 or media_path is not null)
);
create index if not exists messages_conversation_idx on public.messages(conversation_id,created_at desc);

create or replace function public.is_conversation_member(cid uuid, uid uuid default auth.uid())
returns boolean language sql stable security definer set search_path = public as $$
  select exists(select 1 from public.conversation_members cm where cm.conversation_id=cid and cm.user_id=uid);
$$;

create table if not exists public.communities (
  id uuid primary key default gen_random_uuid(), name text not null check(char_length(name) between 2 and 80),
  description text not null default '' check(char_length(description)<=1000),
  created_by uuid not null references public.profiles(id), is_private boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.community_members (
  community_id uuid not null references public.communities(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check(role in ('member','moderator','owner')),
  joined_at timestamptz not null default now(), primary key(community_id,user_id)
);

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(), title text not null check(char_length(title) between 3 and 120),
  description text not null default '', starts_at timestamptz not null, ends_at timestamptz,
  location_label text, created_by uuid not null references public.profiles(id), created_at timestamptz not null default now()
);
create table if not exists public.event_attendees (
  event_id uuid not null references public.events(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key(event_id,user_id)
);
create table if not exists public.challenges (
  id uuid primary key default gen_random_uuid(), title text not null, description text not null default '',
  starts_at timestamptz not null, ends_at timestamptz not null, created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);
create table if not exists public.challenge_participants (
  challenge_id uuid not null references public.challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  progress integer not null default 0 check(progress between 0 and 100), joined_at timestamptz not null default now(),
  primary key(challenge_id,user_id)
);
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null, kind text not null,
  title text not null, body text not null default '', data jsonb not null default '{}',
  read_at timestamptz, created_at timestamptz not null default now()
);
create index if not exists notifications_user_idx on public.notifications(user_id,created_at desc);

-- RLS: default deny unless a policy below grants access.
do $$ declare t text; begin
 foreach t in array array['profiles','posts','post_comments','post_likes','user_blocks','content_reports','conversations','conversation_members','messages','communities','community_members','events','event_attendees','challenges','challenge_participants','notifications'] loop
  execute format('alter table public.%I enable row level security',t);
 end loop;
end $$;

create policy "profiles readable by authenticated" on public.profiles for select to authenticated using (true);
create policy "profile owner updates own profile" on public.profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid() and tier='brother' and is_verified=false);
create policy "published community posts readable" on public.posts for select to authenticated using(status='published' and (visibility='community' or author_id=auth.uid()));
create policy "users create own posts" on public.posts for insert to authenticated with check(author_id=auth.uid());
create policy "users update own posts" on public.posts for update to authenticated using(author_id=auth.uid()) with check(author_id=auth.uid());
create policy "users delete own posts" on public.posts for delete to authenticated using(author_id=auth.uid());
create policy "comments visible to signed in" on public.post_comments for select to authenticated using(exists(select 1 from public.posts p where p.id=post_id and p.status='published'));
create policy "comments created by author" on public.post_comments for insert to authenticated with check(author_id=auth.uid());
create policy "comment author can delete" on public.post_comments for delete to authenticated using(author_id=auth.uid());
create policy "likes visible to signed in" on public.post_likes for select to authenticated using(true);
create policy "users like as self" on public.post_likes for insert to authenticated with check(user_id=auth.uid());
create policy "users unlike as self" on public.post_likes for delete to authenticated using(user_id=auth.uid());
create policy "block list owner access" on public.user_blocks for all to authenticated using(blocker_id=auth.uid()) with check(blocker_id=auth.uid());
create policy "reporters create reports" on public.content_reports for insert to authenticated with check(reporter_id=auth.uid());
create policy "reporters view own reports" on public.content_reports for select to authenticated using(reporter_id=auth.uid());
create policy "conversation members can view conversations" on public.conversations for select to authenticated using(public.is_conversation_member(id));
create policy "authenticated users create conversations" on public.conversations for insert to authenticated with check(created_by=auth.uid());
create policy "members view membership" on public.conversation_members for select to authenticated using(public.is_conversation_member(conversation_id));
-- Membership creation is intentionally not exposed to clients. Add an invitation/
-- acceptance RPC before enabling conversation membership writes.
create policy "members view messages" on public.messages for select to authenticated using(public.is_conversation_member(conversation_id));
create policy "members send own messages" on public.messages for insert to authenticated with check(sender_id=auth.uid() and public.is_conversation_member(conversation_id));
create policy "sender edits own messages" on public.messages for update to authenticated using(sender_id=auth.uid() and public.is_conversation_member(conversation_id)) with check(sender_id=auth.uid());
create policy "community public or member read" on public.communities for select to authenticated using(not is_private or exists(select 1 from public.community_members cm where cm.community_id=id and cm.user_id=auth.uid()));
create policy "authenticated create community" on public.communities for insert to authenticated with check(created_by=auth.uid());
create policy "users view own community memberships" on public.community_members for select to authenticated using(user_id=auth.uid());
create policy "join public community as self" on public.community_members for insert to authenticated
with check(user_id=auth.uid() and exists(select 1 from public.communities c where c.id=community_id and c.is_private=false));
create policy "events visible to authenticated" on public.events for select to authenticated using(true);
create policy "event creator creates" on public.events for insert to authenticated with check(created_by=auth.uid());
create policy "attendees visible to authenticated" on public.event_attendees for select to authenticated using(true);
create policy "attend as self" on public.event_attendees for insert to authenticated with check(user_id=auth.uid());
create policy "challenges visible to authenticated" on public.challenges for select to authenticated using(true);
create policy "challenge creator creates" on public.challenges for insert to authenticated with check(created_by=auth.uid());
create policy "participants visible to authenticated" on public.challenge_participants for select to authenticated using(true);
create policy "join challenge as self" on public.challenge_participants for insert to authenticated with check(user_id=auth.uid());
-- Progress is intentionally read-only to clients until server-verified check-ins exist.
create policy "users view own notifications" on public.notifications for select to authenticated using(user_id=auth.uid());
create policy "users update own notifications" on public.notifications for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());

-- Storage buckets are private by default. Upload media under a first path segment
-- equal to the authenticated user's UUID (e.g. <uid>/posts/<uuid>.jpg).
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('forge-avatars','forge-avatars',false,5242880,array['image/jpeg','image/png','image/webp']),
       ('forge-post-media','forge-post-media',false,15728640,array['image/jpeg','image/png','image/webp','video/mp4'])
on conflict(id) do nothing;
create policy "owner uploads avatar" on storage.objects for insert to authenticated
with check(bucket_id='forge-avatars' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "authenticated reads avatars" on storage.objects for select to authenticated using(bucket_id='forge-avatars');
create policy "owner updates avatar" on storage.objects for update to authenticated
using(bucket_id='forge-avatars' and (storage.foldername(name))[1]=auth.uid()::text)
with check(bucket_id='forge-avatars' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "owner deletes avatar" on storage.objects for delete to authenticated
using(bucket_id='forge-avatars' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "owner uploads post media" on storage.objects for insert to authenticated
with check(bucket_id='forge-post-media' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "authenticated reads post media" on storage.objects for select to authenticated using(bucket_id='forge-post-media');
create policy "owner deletes post media" on storage.objects for delete to authenticated
using(bucket_id='forge-post-media' and (storage.foldername(name))[1]=auth.uid()::text);
-- FORGE Realtime and Brotherhood Schema Enhancement
-- Enhances profiles, posts, challenges, conversations, and enables Supabase Realtime

-- 1. Profiles enhancements
alter table public.profiles
  add column if not exists xp integer not null default 0,
  add column if not exists streak integer not null default 0,
  add column if not exists reputation_score integer not null default 0,
  add column if not exists cover_url text,
  add column if not exists is_online boolean not null default false,
  add column if not exists rating numeric(3,2) not null default 5.00,
  add column if not exists reviews_count integer not null default 0,
  add column if not exists tags text[] default array[]::text[];

-- Allow profile owners to update their own profile fields
drop policy if exists "profile owner updates own profile" on public.profiles;
create policy "profile owner updates own profile" on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

-- 2. Posts enhancements
alter table public.posts
  add column if not exists category text not null default 'general';

-- 3. Conversation members enhancements
-- Allow conversation creators to add initial members
drop policy if exists "creator adds conversation members" on public.conversation_members;
create policy "creator adds conversation members" on public.conversation_members
  for insert to authenticated
  with check (
    user_id = auth.uid()
    or exists (
      select 1 from public.conversations c
      where c.id = conversation_id and c.created_by = auth.uid()
    )
  );

drop policy if exists "members update own membership" on public.conversation_members;
create policy "members update own membership" on public.conversation_members
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- 4. Challenges & Participants progress update
drop policy if exists "participants update own progress" on public.challenge_participants;
create policy "participants update own progress" on public.challenge_participants
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Allow participants to leave/delete participation
drop policy if exists "leave challenge as self" on public.challenge_participants;
create policy "leave challenge as self" on public.challenge_participants
  for delete to authenticated
  using (user_id = auth.uid());

-- 5. Event attendees leave/delete & optional system events
alter table public.events alter column created_by drop not null;

drop policy if exists "leave event as self" on public.event_attendees;
create policy "leave event as self" on public.event_attendees
  for delete to authenticated
  using (user_id = auth.uid());

-- 6. Enable Realtime on tables
do $$
declare
  tbl text;
begin
  for tbl in select unnest(array[
    'profiles',
    'posts',
    'post_comments',
    'post_likes',
    'conversations',
    'conversation_members',
    'messages',
    'events',
    'event_attendees',
    'challenges',
    'challenge_participants'
  ]) loop
    begin
      execute format('alter publication supabase_realtime add table public.%I', tbl);
    exception when duplicate_object then
      null;
    end;
  end loop;
end $$;
-- Close client-side privilege escalation and move anonymous posts out of the
-- author-bearing public feed. Apply with the Supabase CLI before deploying app.

-- Profile owners may edit presentation fields only. Sensitive and server-owned
-- values (tier, verification, XP, reputation, online state) remain read-only.
drop policy if exists "profile owner updates own profile" on public.profiles;
create policy "profile owner updates own profile" on public.profiles
  for update to authenticated
  using (id = auth.uid())
  with check (id = auth.uid());

revoke update on public.profiles from public, anon, authenticated;
grant update (username, display_name, bio, avatar_url, cover_url, tags, updated_at)
  on public.profiles to authenticated;

-- Anonymous content has its own schema and never joins the public profile table.
create table if not exists public.vault_threads (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique check (slug ~ '^[a-z0-9_-]{2,32}$'),
  title text not null check (char_length(title) between 2 and 80),
  created_at timestamptz not null default now()
);

insert into public.vault_threads (slug, title) values
  ('general', 'General'),
  ('career', 'Career'),
  ('finance', 'Finance'),
  ('mental', 'Mental wellbeing'),
  ('fitness', 'Fitness')
on conflict (slug) do nothing;

create table if not exists public.vault_posts (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.vault_threads(id),
  author_alias uuid not null,
  body text not null check (char_length(trim(body)) between 1 and 5000),
  created_at timestamptz not null default now()
);
create index if not exists vault_posts_thread_created_idx
  on public.vault_posts(thread_id, created_at desc);

-- This mapping is deliberately inaccessible to anon/authenticated roles. A
-- trusted moderation service using the service role can resolve it when needed.
create table if not exists public.vault_author_map (
  post_id uuid primary key references public.vault_posts(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  thread_id uuid not null references public.vault_threads(id),
  author_alias uuid not null,
  created_at timestamptz not null default now()
);
create index if not exists vault_author_map_user_thread_idx
  on public.vault_author_map(user_id, thread_id);

create table if not exists public.vault_thread_aliases (
  user_id uuid not null references auth.users(id) on delete cascade,
  thread_id uuid not null references public.vault_threads(id),
  author_alias uuid not null default gen_random_uuid(),
  created_at timestamptz not null default now(),
  primary key(user_id, thread_id),
  unique(thread_id, author_alias)
);

alter table public.vault_threads enable row level security;
alter table public.vault_posts enable row level security;
alter table public.vault_author_map enable row level security;
alter table public.vault_thread_aliases enable row level security;

create policy "authenticated users read vault threads" on public.vault_threads
  for select to authenticated using (true);
create policy "authenticated users read vault posts" on public.vault_posts
  for select to authenticated using (true);

revoke all on public.vault_author_map, public.vault_thread_aliases from public, anon, authenticated;
revoke all on public.vault_posts, public.vault_threads from public, anon, authenticated;
grant select on public.vault_threads, public.vault_posts to authenticated;

-- One alias per user per thread, generated server-side and unrelated across
-- threads. The author mapping is written atomically with the anonymous post.
create or replace function public.create_vault_post(p_body text, p_thread_slug text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_thread_id uuid;
  v_alias uuid;
  v_post_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_body is null or char_length(trim(p_body)) not between 1 and 5000 then
    raise exception 'Post must contain between 1 and 5000 characters' using errcode = '22023';
  end if;

  select id into v_thread_id from public.vault_threads where slug = p_thread_slug;
  if v_thread_id is null then
    raise exception 'Unknown Vault thread' using errcode = '22023';
  end if;

  insert into public.vault_thread_aliases(user_id, thread_id)
    values(v_user_id, v_thread_id)
    on conflict (user_id, thread_id) do nothing;
  select a.author_alias into v_alias
    from public.vault_thread_aliases a
    where a.user_id = v_user_id and a.thread_id = v_thread_id;

  insert into public.vault_posts(thread_id, author_alias, body)
    values(v_thread_id, v_alias, trim(p_body)) returning id into v_post_id;
  insert into public.vault_author_map(post_id, user_id, thread_id, author_alias)
    values(v_post_id, v_user_id, v_thread_id, v_alias);
  return v_post_id;
end;
$$;

revoke all on function public.create_vault_post(text, text) from public, anon;
grant execute on function public.create_vault_post(text, text) to authenticated;

-- Stop before moving rows if legacy anonymous media exists. Storage objects
-- must be removed through the Storage API, which revokes signed URLs; SQL
-- deletion from storage.objects is blocked by Supabase.
do $$ begin
  if exists (
    select 1 from public.posts
    where is_anonymous = true and media_path is not null
  ) then
    raise exception 'Vault migration paused: remove legacy anonymous media through the Supabase Storage API, then retry';
  end if;
end $$;

-- Legacy anonymous text posts are moved without their profile join, then
-- removed from the ordinary feed.
insert into public.vault_thread_aliases(user_id, thread_id)
select distinct p.author_id, coalesce(t.id, general.id)
from public.posts p
left join public.vault_threads t on t.slug = p.category
cross join (select id from public.vault_threads where slug = 'general') general
where p.is_anonymous = true
on conflict (user_id, thread_id) do nothing;

with legacy as (
  select p.id, p.author_id, p.created_at, trim(p.body) as body,
         coalesce(t.id, general.id) as thread_id
  from public.posts p
  left join public.vault_threads t on t.slug = p.category
  cross join (select id from public.vault_threads where slug = 'general') general
  where p.is_anonymous = true
)
insert into public.vault_posts(id, thread_id, author_alias, body, created_at)
select legacy.id, legacy.thread_id, a.author_alias, legacy.body, legacy.created_at
from legacy
join public.vault_thread_aliases a
  on a.user_id = legacy.author_id and a.thread_id = legacy.thread_id
where char_length(legacy.body) between 1 and 5000
on conflict (id) do nothing;

insert into public.vault_author_map(post_id, user_id, thread_id, author_alias, created_at)
select vp.id, p.author_id, vp.thread_id, vp.author_alias, vp.created_at
from public.posts p join public.vault_posts vp on vp.id = p.id
where p.is_anonymous = true
on conflict (post_id) do nothing;

-- No author identifiers or media paths remain on the public feed rows.
delete from public.posts where is_anonymous = true;

drop policy if exists "published community posts readable" on public.posts;
create policy "published nonanonymous community posts readable" on public.posts
  for select to authenticated
  using (status = 'published' and is_anonymous = false
    and (visibility = 'community' or author_id = auth.uid()));

drop policy if exists "users create own posts" on public.posts;
create policy "users create own nonanonymous posts" on public.posts
  for insert to authenticated
  with check (author_id = auth.uid() and is_anonymous = false);

drop policy if exists "users update own posts" on public.posts;
create policy "users update own nonanonymous posts" on public.posts
  for update to authenticated
  using (author_id = auth.uid() and is_anonymous = false)
  with check (author_id = auth.uid() and is_anonymous = false);

do $$ begin
  begin
    alter publication supabase_realtime add table public.vault_posts;
  exception when duplicate_object then null;
  end;
end $$;
-- ─────────────────────────────────────────────────────────────────────────────
-- Migration: like_count & comment_count triggers
-- Purpose:   Keep posts.like_count and posts.comment_count accurate via DB
--            triggers so the Flutter app never needs to re-fetch the full feed
--            just to get updated counts. The Realtime UPDATE event on `posts`
--            carries the new count, which the client patches in-place.
-- ─────────────────────────────────────────────────────────────────────────────

-- ── 1. Ensure counter columns exist ──────────────────────────────────────────

alter table public.posts
  add column if not exists like_count    integer not null default 0,
  add column if not exists comment_count integer not null default 0,
  add column if not exists repost_count  integer not null default 0;

-- ── 2. like_count trigger ────────────────────────────────────────────────────

create or replace function public.handle_post_like_count()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (TG_OP = 'INSERT') then
    update public.posts
    set like_count = like_count + 1
    where id = NEW.post_id;

  elsif (TG_OP = 'DELETE') then
    update public.posts
    set like_count = greatest(like_count - 1, 0)
    where id = OLD.post_id;
  end if;
  return null;
end;
$$;

drop trigger if exists on_post_like_change on public.post_likes;
create trigger on_post_like_change
  after insert or delete on public.post_likes
  for each row execute function public.handle_post_like_count();

-- ── 3. comment_count trigger ─────────────────────────────────────────────────

create or replace function public.handle_post_comment_count()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (TG_OP = 'INSERT') then
    update public.posts
    set comment_count = comment_count + 1
    where id = NEW.post_id;

  elsif (TG_OP = 'DELETE') then
    update public.posts
    set comment_count = greatest(comment_count - 1, 0)
    where id = OLD.post_id;
  end if;
  return null;
end;
$$;

drop trigger if exists on_post_comment_change on public.post_comments;
create trigger on_post_comment_change
  after insert or delete on public.post_comments
  for each row execute function public.handle_post_comment_count();

-- ── 4. Back-fill existing counts (safe to run on a live DB) ──────────────────

update public.posts p
set like_count = (
  select count(*) from public.post_likes l where l.post_id = p.id
);

update public.posts p
set comment_count = (
  select count(*) from public.post_comments c where c.post_id = p.id
);

-- ── 5. Ensure is_anonymous column exists on post_comments ────────────────────
-- (addComment now writes this field)

alter table public.post_comments
  add column if not exists is_anonymous boolean not null default false;

-- ── 6. Grant execute on new functions ────────────────────────────────────────

grant execute on function public.handle_post_like_count()    to authenticated;
grant execute on function public.handle_post_comment_count() to authenticated;
-- ─────────────────────────────────────────────────────────────────────────────
-- Migration: Subscription Tiers & Pro Paywall Backend
-- Purpose:   Add subscription_tier and subscription_expires_at to profiles.
--            Enforces server-authoritative tier updates only (service_role).
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. Add subscription columns to profiles
alter table public.profiles
  add column if not exists subscription_tier text not null default 'free'
    check (subscription_tier in ('free', 'pro', 'leader')),
  add column if not exists subscription_expires_at timestamptz,
  add column if not exists stripe_customer_id text;

-- 2. Index for tier lookups
create index if not exists profiles_subscription_tier_idx
  on public.profiles(subscription_tier);

-- 3. Prevent clients from upgrading their own subscription tier.
-- Only service role / Edge Functions can write these columns.
create policy "no_client_subscription_upgrade"
  on public.profiles
  as restrictive
  for update
  to authenticated
  using (auth.uid() = id)
  with check (
    subscription_tier = (
      select subscription_tier from public.profiles where id = auth.uid()
    )
    and subscription_expires_at is not distinct from (
      select subscription_expires_at from public.profiles where id = auth.uid()
    )
  );
-- Follow graph: brothers following brothers
create table if not exists public.follows (
  follower_id  uuid not null references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  created_at   timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint no_self_follow check (follower_id <> following_id)
);

alter publication supabase_realtime add table public.follows;

create index if not exists follows_follower_idx  on public.follows(follower_id);
create index if not exists follows_following_idx on public.follows(following_id);

alter table public.follows enable row level security;

create policy "users can see all follows"
  on public.follows for select to authenticated using (true);

create policy "users can follow others"
  on public.follows for insert to authenticated
  with check (auth.uid() = follower_id);

create policy "users can unfollow"
  on public.follows for delete to authenticated
  using (auth.uid() = follower_id);

-- Follower/following counts cached on profiles
alter table public.profiles
  add column if not exists follower_count  integer not null default 0,
  add column if not exists following_count integer not null default 0;

create or replace function public.handle_follow_count()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (TG_OP = 'INSERT') then
    update public.profiles set following_count = following_count + 1 where id = NEW.follower_id;
    update public.profiles set follower_count  = follower_count  + 1 where id = NEW.following_id;
  elsif (TG_OP = 'DELETE') then
    update public.profiles set following_count = greatest(following_count - 1, 0) where id = OLD.follower_id;
    update public.profiles set follower_count  = greatest(follower_count  - 1, 0) where id = OLD.following_id;
  end if;
  return null;
end;
$$;

drop trigger if exists on_follow_change on public.follows;
create trigger on_follow_change
  after insert or delete on public.follows
  for each row execute function public.handle_follow_count();
-- ─────────────────────────────────────────────────────────────────────────────
-- Migration: Push Notification Device Tokens & Triggers
-- Purpose:   Store device FCM/APNs push tokens on user profiles and allow
--            authenticated clients to update their own token on app start.
-- ─────────────────────────────────────────────────────────────────────────────

-- 1. Add fcm_token column to profiles
alter table public.profiles
  add column if not exists fcm_token text,
  add column if not exists push_enabled boolean not null default true;

-- 2. Index for token lookups
create index if not exists profiles_fcm_token_idx
  on public.profiles(id)
  where fcm_token is not null;

-- 3. Policy allowing users to update their own push token
create policy "users can update own push token"
  on public.profiles
  for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);
-- ─────────────────────────────────────────────────────────────────────────────
-- Migration: Daily Lock-In Checkins & Streak System
-- Purpose:   Allow brothers to log 1-tap daily checkins (Trained, Learned, Disciplined)
--            rewarding 25 XP and automatically advancing the brother's daily streak.
-- ─────────────────────────────────────────────────────────────────────────────

create table if not exists public.daily_checkins (
  user_id     uuid not null references public.profiles(id) on delete cascade,
  checkin_date date not null default current_date,
  trained     boolean not null default false,
  learned     boolean not null default false,
  disciplined boolean not null default false,
  xp_earned   integer not null default 25,
  created_at  timestamptz not null default now(),
  primary key (user_id, checkin_date)
);

alter table public.daily_checkins enable row level security;

create policy "users can read all checkins"
  on public.daily_checkins for select to authenticated using (true);

create policy "users can insert own checkin"
  on public.daily_checkins for insert to authenticated
  with check (auth.uid() = user_id);

-- Function to handle streak & XP progression on check-in
create or replace function public.handle_daily_lock_in()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update public.profiles
  set streak = streak + 1,
      xp     = xp + NEW.xp_earned,
      updated_at = now()
  where id = NEW.user_id;
  return new;
end;
$$;

drop trigger if exists on_daily_checkin on public.daily_checkins;
create trigger on_daily_checkin
  after insert on public.daily_checkins
  for each row execute function public.handle_daily_lock_in();

-- ==============================================================================
-- MIGRATION 09 — Subscriptions, Trial RPCs & Notification Auto-Insert Trigger
-- ==============================================================================

-- 1. Track free trial usage per account
alter table public.profiles
  add column if not exists trial_used boolean not null default false;

-- 2. RPC: Activate 7-day Pro free trial (server-side only)
create or replace function public.activate_pro_trial()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_trial_used boolean;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  select trial_used into v_trial_used from public.profiles where id = v_uid;
  if v_trial_used then
    return jsonb_build_object('success', false, 'message', 'Free trial already used.');
  end if;
  update public.profiles
  set subscription_tier = 'pro',
      subscription_expires_at = now() + interval '7 days',
      trial_used = true
  where id = v_uid;
  return jsonb_build_object('success', true, 'message', '7-Day Pro Trial activated!');
end;
$$;

-- 3. RPC: Grant/extend subscription (call from server-side webhook or Edge Function)
create or replace function public.grant_store_subscription(
  p_tier text default 'pro',
  p_days int default 30
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_new_expiry timestamptz;
  v_current_expiry timestamptz;
begin
  if v_uid is null then raise exception 'Not authenticated'; end if;
  if p_tier not in ('pro', 'leader') then raise exception 'Invalid tier'; end if;
  select subscription_expires_at into v_current_expiry from public.profiles where id = v_uid;
  if v_current_expiry is not null and v_current_expiry > now() then
    v_new_expiry := v_current_expiry + (p_days || ' days')::interval;
  else
    v_new_expiry := now() + (p_days || ' days')::interval;
  end if;
  update public.profiles
  set subscription_tier = p_tier,
      subscription_expires_at = v_new_expiry
  where id = v_uid;
  return jsonb_build_object('success', true, 'tier', p_tier, 'expires_at', v_new_expiry);
end;
$$;

-- 4. Auto-notify on new post likes (insert notification for post author)
create or replace function public.handle_post_like_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_author uuid;
  v_actor_name text;
begin
  select author_id into v_author from public.posts where id = NEW.post_id;
  if v_author is null or v_author = NEW.user_id then return new; end if;
  select display_name into v_actor_name from public.profiles where id = NEW.user_id;
  insert into public.notifications(user_id, title, body, type, actor_id, resource_id)
  values (
    v_author,
    coalesce(nullif(v_actor_name,''), 'A brother') || ' liked your post',
    null,
    'like',
    NEW.user_id,
    NEW.post_id::text
  )
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists on_post_liked_notify on public.post_likes;
create trigger on_post_liked_notify
  after insert on public.post_likes
  for each row execute function public.handle_post_like_notification();

-- 5. Auto-notify on new follow
create or replace function public.handle_follow_notification()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_actor_name text;
begin
  select display_name into v_actor_name from public.profiles where id = NEW.follower_id;
  insert into public.notifications(user_id, title, body, type, actor_id)
  values (
    NEW.following_id,
    coalesce(nullif(v_actor_name,''), 'A brother') || ' is now following you',
    null,
    'follow',
    NEW.follower_id
  )
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists on_new_follow_notify on public.follows;
create trigger on_new_follow_notify
  after insert on public.follows
  for each row execute function public.handle_follow_notification();
