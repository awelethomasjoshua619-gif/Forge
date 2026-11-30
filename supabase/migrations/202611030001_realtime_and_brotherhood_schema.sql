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
