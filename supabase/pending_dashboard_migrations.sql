
-- ===== BEGIN 202611110002_like_comment_count_triggers.sql =====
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

-- ===== END 202611110002_like_comment_count_triggers.sql =====

-- ===== BEGIN 202611110003_subscription_tiers.sql =====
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

-- ===== END 202611110003_subscription_tiers.sql =====

-- ===== BEGIN 202611110004_follow_graph.sql =====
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

-- ===== END 202611110004_follow_graph.sql =====

-- ===== BEGIN 202611110005_push_notifications.sql =====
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

-- ===== END 202611110005_push_notifications.sql =====

-- ===== BEGIN 202611110006_daily_checkins.sql =====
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

-- ===== END 202611110006_daily_checkins.sql =====

