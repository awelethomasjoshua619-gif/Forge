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
