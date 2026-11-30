-- ==============================================================================
-- FORGE BROTHERHOOD — MIGRATION 09: SUBSCRIPTIONS & SECURE RPCs
-- ==============================================================================

-- 1. Track trial usage on profiles so free trial cannot be activated repeatedly
alter table public.profiles
  add column if not exists trial_used boolean not null default false;

-- 2. Secure RPC to activate 7-day Pro free trial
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
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  select trial_used into v_trial_used from public.profiles where id = v_uid;
  if v_trial_used then
    return jsonb_build_object('success', false, 'message', 'Free trial has already been used on this account.');
  end if;

  update public.profiles
  set
    subscription_tier = 'pro',
    subscription_expires_at = now() + interval '7 days',
    trial_used = true
  where id = v_uid;

  return jsonb_build_object('success', true, 'message', '7-Day Pro Trial activated!');
end;
$$;

-- 3. Secure RPC to grant/extend subscription tier from store or billing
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
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  if p_tier not in ('pro', 'leader') then
    raise exception 'Invalid subscription tier';
  end if;

  select subscription_expires_at into v_current_expiry from public.profiles where id = v_uid;

  if v_current_expiry is not null and v_current_expiry > now() then
    v_new_expiry := v_current_expiry + (p_days || ' days')::interval;
  else
    v_new_expiry := now() + (p_days || ' days')::interval;
  end if;

  update public.profiles
  set
    subscription_tier = p_tier,
    subscription_expires_at = v_new_expiry
  where id = v_uid;

  return jsonb_build_object(
    'success', true,
    'tier', p_tier,
    'expires_at', v_new_expiry
  );
end;
$$;

grant execute on function public.activate_pro_trial() to authenticated;
grant execute on function public.grant_store_subscription(text, int) to authenticated;
