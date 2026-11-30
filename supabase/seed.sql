-- FORGE Seed Data for Development and Testing
-- Starter challenges and brotherhood events

-- 1. Initial Challenges
insert into public.challenges (id, title, description, starts_at, ends_at)
values
  (
    '00000000-0000-0000-0000-000000000001',
    'Daily Pressups',
    '100 pressups throughout the day to forge physical discipline.',
    now(),
    now() + interval '30 days'
  ),
  (
    '00000000-0000-0000-0000-000000000002',
    'Weekly 10-Mile Run',
    'Build endurance and cardiovascular strength together.',
    now(),
    now() + interval '7 days'
  ),
  (
    '00000000-0000-0000-0000-000000000003',
    'Cold Plunge',
    '3 minutes at 8°C minimum. Master mental resilience.',
    now(),
    now() + interval '30 days'
  )
on conflict (id) do nothing;

-- 2. Initial Community Events
insert into public.events (id, title, description, starts_at, ends_at, location_label)
values
  (
    '00000000-0000-0000-0000-000000000011',
    'Career & Leadership Masterclass',
    'Direct mentorship on scaling your career and developing leadership presence.',
    now() + interval '2 days' + interval '9 hours',
    now() + interval '2 days' + interval '11 hours',
    'Direct Mentorship'
  ),
  (
    '00000000-0000-0000-0000-000000000012',
    'Saturday Morning 10K & Coffee',
    'In-person running session followed by open discussion on discipline and goals.',
    now() + interval '5 days' + interval '8 hours',
    now() + interval '5 days' + interval '10 hours',
    'London / Meetup'
  ),
  (
    '00000000-0000-0000-0000-000000000013',
    'Financial Independence AMA',
    'Open Q&A on investing, equity, and asset management for brothers.',
    now() + interval '8 days' + interval '18 hours',
    now() + interval '8 days' + interval '19 hours 30 minutes',
    'Live Audio Stage'
  )
on conflict (id) do nothing;
