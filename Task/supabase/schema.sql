-- ============================================================================
-- Supabase schema for the offline-first WhatsApp demo (Task app)
-- SECURE VERSION: per-user row level security.
--
-- HOW TO USE (fresh project)
--   1. Open your Supabase project dashboard.
--   2. Go to "SQL Editor" -> "New query".
--   3. Paste this whole file and click "Run".
--
-- Already created the tables with the older, permissive schema? Run
-- supabase/upgrade_per_user_rls.sql instead — it migrates in place.
--
-- SECURITY MODEL
--   - The publishable key (sb_publishable_..., formerly "anon public") is
--     embedded in the app. It is public by design and grants nothing on its
--     own: anonymous (anon role) requests get NO access to these tables.
--   - Every row belongs to the account that created it (user_id defaults to
--     auth.uid()) and each signed-in user can only see and modify their own
--     rows — enforced by RLS on the server, mirrored by user_id filters in
--     the app's RemoteService.
-- ============================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- contacts
-- ---------------------------------------------------------------------------
create table if not exists public.contacts (
  id          uuid primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name        text        not null,
  color       text        not null,           -- ARGB integer stored as text
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz                     -- soft-delete tombstone (offline sync)
);

-- ---------------------------------------------------------------------------
-- messages
-- ---------------------------------------------------------------------------
create table if not exists public.messages (
  id          uuid primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  contact_id  uuid        not null,           -- no hard FK: rows may arrive offline, out of order
  body        text        not null,
  is_me       boolean     not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists idx_messages_contact   on public.messages (contact_id, created_at);
create index if not exists idx_messages_updated   on public.messages (updated_at);

-- ---------------------------------------------------------------------------
-- calls
-- ---------------------------------------------------------------------------
create table if not exists public.calls (
  id          uuid primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  contact_id  uuid        not null,
  is_incoming boolean     not null default true,
  is_missed   boolean     not null default false,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists idx_calls_updated on public.calls (updated_at);

-- ---------------------------------------------------------------------------
-- statuses
-- ---------------------------------------------------------------------------
create table if not exists public.statuses (
  id          uuid primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name        text        not null,
  body        text        not null,
  color       text        not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists idx_statuses_updated on public.statuses (updated_at);

-- Pull-query indexes (updated_at) and per-user filter indexes.
create index if not exists idx_contacts_updated on public.contacts (updated_at);
create index if not exists idx_contacts_user    on public.contacts (user_id);
create index if not exists idx_messages_user    on public.messages (user_id);
create index if not exists idx_calls_user       on public.calls    (user_id);
create index if not exists idx_statuses_user    on public.statuses (user_id);

-- ---------------------------------------------------------------------------
-- Row level security: a signed-in user touches ONLY their own rows.
-- The anon role gets no policy at all, so requests without a valid
-- session (or with just the publishable key) see nothing.
-- ---------------------------------------------------------------------------
alter table public.contacts enable row level security;
alter table public.messages enable row level security;
alter table public.calls    enable row level security;
alter table public.statuses enable row level security;

-- Start clean (also removes the old permissive demo policies if present).
drop policy if exists "demo full access contacts" on public.contacts;
drop policy if exists "demo full access messages" on public.messages;
drop policy if exists "demo full access calls"    on public.calls;
drop policy if exists "demo full access statuses" on public.statuses;
drop policy if exists "own rows contacts" on public.contacts;
drop policy if exists "own rows messages" on public.messages;
drop policy if exists "own rows calls"    on public.calls;
drop policy if exists "own rows statuses" on public.statuses;

create policy "own rows contacts" on public.contacts
  for all to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "own rows messages" on public.messages
  for all to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "own rows calls" on public.calls
  for all to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "own rows statuses" on public.statuses
  for all to authenticated using (user_id = auth.uid())
  with check (user_id = auth.uid());
