-- ============================================================================
-- Supabase schema for the offline-first WhatsApp demo (Task app)
--
-- HOW TO USE
--   1. Open your Supabase project dashboard.
--   2. Go to "SQL Editor" -> "New query".
--   3. Paste this whole file and click "Run".
--
-- The app uses the anon/public key with Supabase Auth (email + password).
-- The permissive RLS policies below allow both the anon and authenticated
-- roles full access to these four tables. This is fine for a university
-- demo — for a production app you would scope rows per user (user_id
-- column + auth.uid() policies).
-- ============================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- contacts
-- ---------------------------------------------------------------------------
create table if not exists public.contacts (
  id          uuid primary key,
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
  name        text        not null,
  body        text        not null,
  color       text        not null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz
);
create index if not exists idx_statuses_updated on public.statuses (updated_at);

-- Pull query index on contacts as well
create index if not exists idx_contacts_updated on public.contacts (updated_at);

-- ---------------------------------------------------------------------------
-- Row level security: allow the anon AND authenticated roles full access
-- (demo project). The signed-in user works through the authenticated role,
-- so policies restricted to anon only would break sync after sign-in.
-- ---------------------------------------------------------------------------
alter table public.contacts enable row level security;
alter table public.messages enable row level security;
alter table public.calls    enable row level security;
alter table public.statuses enable row level security;

drop policy if exists "demo full access contacts" on public.contacts;
create policy "demo full access contacts" on public.contacts
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo full access messages" on public.messages;
create policy "demo full access messages" on public.messages
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo full access calls" on public.calls;
create policy "demo full access calls" on public.calls
  for all to anon, authenticated using (true) with check (true);

drop policy if exists "demo full access statuses" on public.statuses;
create policy "demo full access statuses" on public.statuses
  for all to anon, authenticated using (true) with check (true);
