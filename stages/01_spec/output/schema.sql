-- Shared Eat & Trip Board — Supabase PostgreSQL Schema
-- Idempotent DDL for Stage 01_spec
--
-- Security model (NO personal login / NO Supabase Auth session):
--   - RLS is enabled on every table with ZERO anon SELECT/INSERT/UPDATE/DELETE policies.
--   - All reads and writes are server-mediated through Next.js Route Handlers using
--     SUPABASE_SERVICE_ROLE_KEY, which validate `share_code` and `member_id`
--     membership before querying or mutating Postgres.
--   - Live updates use Supabase Realtime Broadcast (channel `workspace:<share_code>`),
--     emitted by Next.js Route Handlers after each write, so Postgres stays locked down.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- 1. workspaces
-- ---------------------------------------------------------------------------
create table if not exists public.workspaces (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (char_length(trim(name)) between 1 and 80),
  share_code  text not null unique check (char_length(trim(share_code)) between 8 and 32),
  created_at  timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- 2. members
-- ---------------------------------------------------------------------------
create table if not exists public.members (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null references public.workspaces(id) on delete cascade,
  display_name  text not null check (char_length(trim(display_name)) between 1 and 40),
  avatar_color  text,
  created_at    timestamptz not null default now()
);

create unique index if not exists idx_members_workspace_name_lower
  on public.members (workspace_id, lower(trim(display_name)));

create index if not exists idx_members_workspace_id
  on public.members (workspace_id);

-- ---------------------------------------------------------------------------
-- 3. places (unified Eat & Trip card)
-- ---------------------------------------------------------------------------
create table if not exists public.places (
  id            uuid primary key default gen_random_uuid(),
  workspace_id  uuid not null references public.workspaces(id) on delete cascade,
  board_mode    text not null check (board_mode in ('eat', 'trip')),
  name          text not null check (char_length(trim(name)) between 1 and 120),
  address       text,
  lat           double precision check (lat is null or (lat >= -90 and lat <= 90)),
  lng           double precision check (lng is null or (lng >= -180 and lng <= 180)),
  maps_url      text,
  source_url    text,
  image_url     text,
  budget_tier   smallint not null check (budget_tier between 1 and 4),
  est_cost_php  integer check (est_cost_php is null or est_cost_php >= 0),
  tags          text[] not null default '{}',
  notes         text,
  added_by      uuid references public.members(id) on delete set null,
  created_at    timestamptz not null default now()
);

create index if not exists idx_places_workspace_mode
  on public.places (workspace_id, board_mode);

create index if not exists idx_places_workspace_budget
  on public.places (workspace_id, budget_tier);

create index if not exists idx_places_tags_gin
  on public.places using gin (tags);

create index if not exists idx_places_lat_lng
  on public.places (workspace_id, lat, lng)
  where lat is not null and lng is not null;

-- ---------------------------------------------------------------------------
-- 4. place_visits (per-member visit log)
-- ---------------------------------------------------------------------------
create table if not exists public.place_visits (
  place_id    uuid not null references public.places(id) on delete cascade,
  member_id   uuid not null references public.members(id) on delete cascade,
  visited_at  date not null default current_date,
  rating      smallint check (rating is null or (rating between 1 and 5)),
  review_note text,
  dishes      jsonb not null default '[]'::jsonb,
  photo_url   text,
  primary key (place_id, member_id)
);

create index if not exists idx_place_visits_member_id
  on public.place_visits (member_id);

-- ---------------------------------------------------------------------------
-- 5. outings (decision sessions)
-- ---------------------------------------------------------------------------
create table if not exists public.outings (
  id                    uuid primary key default gen_random_uuid(),
  workspace_id          uuid not null references public.workspaces(id) on delete cascade,
  board_mode            text not null check (board_mode in ('eat', 'trip')),
  title                 text not null check (char_length(trim(title)) between 1 and 100),
  status                text not null default 'open' check (status in ('open', 'locked', 'done')),
  anchor_label          text,
  anchor_lat            double precision check (anchor_lat is null or (anchor_lat >= -90 and anchor_lat <= 90)),
  anchor_lng            double precision check (anchor_lng is null or (anchor_lng >= -180 and anchor_lng <= 180)),
  max_votes_per_member  smallint not null default 3 check (max_votes_per_member between 1 and 20),
  winner_place_id       uuid references public.places(id) on delete set null,
  planned_date          date,
  created_at            timestamptz not null default now()
);

create index if not exists idx_outings_workspace_status
  on public.outings (workspace_id, status);

-- ---------------------------------------------------------------------------
-- 6. rsvps (who is coming to an outing)
-- ---------------------------------------------------------------------------
create table if not exists public.rsvps (
  outing_id        uuid not null references public.outings(id) on delete cascade,
  member_id        uuid not null references public.members(id) on delete cascade,
  status           text not null check (status in ('going', 'maybe', 'out')),
  max_budget_tier  smallint check (max_budget_tier is null or (max_budget_tier between 1 and 4)),
  dietary_note     text,
  primary key (outing_id, member_id)
);

create index if not exists idx_rsvps_member_id
  on public.rsvps (member_id);

-- ---------------------------------------------------------------------------
-- 7. votes (live upvotes / vetoes per outing)
-- ---------------------------------------------------------------------------
create table if not exists public.votes (
  outing_id   uuid not null references public.outings(id) on delete cascade,
  place_id    uuid not null references public.places(id) on delete cascade,
  member_id   uuid not null references public.members(id) on delete cascade,
  vote_type   text not null default 'up' check (vote_type in ('up', 'veto')),
  created_at  timestamptz not null default now(),
  primary key (outing_id, place_id, member_id)
);

create index if not exists idx_votes_outing_place
  on public.votes (outing_id, place_id);

-- ---------------------------------------------------------------------------
-- Row Level Security (safe defaults — server-mediated writes only)
-- ---------------------------------------------------------------------------
alter table public.workspaces   enable row level security;
alter table public.members      enable row level security;
alter table public.places       enable row level security;
alter table public.place_visits enable row level security;
alter table public.outings      enable row level security;
alter table public.rsvps        enable row level security;
alter table public.votes        enable row level security;

-- No anon INSERT/UPDATE/DELETE policies are created intentionally.
-- Next.js Route Handlers use SUPABASE_SERVICE_ROLE_KEY (bypasses RLS) after
-- validating share_code and workspace/member ownership on every request.

-- ---------------------------------------------------------------------------
-- Live updates (Supabase Realtime Broadcast)
-- ---------------------------------------------------------------------------
-- No `supabase_realtime` table publication is used. After each mutation,
-- Next.js Route Handlers broadcast events on channel `workspace:<share_code>`
-- so clients receive live updates while Postgres RLS stays 100% locked down.

grant usage on schema public to service_role;
grant select, insert, update, delete on all tables in schema public to service_role;
grant usage, select on all sequences in schema public to service_role;
