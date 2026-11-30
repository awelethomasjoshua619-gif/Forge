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
