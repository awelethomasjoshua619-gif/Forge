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
