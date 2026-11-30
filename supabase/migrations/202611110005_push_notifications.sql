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
