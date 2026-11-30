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
