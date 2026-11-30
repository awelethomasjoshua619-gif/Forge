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
