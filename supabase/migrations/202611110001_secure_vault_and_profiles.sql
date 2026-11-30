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
