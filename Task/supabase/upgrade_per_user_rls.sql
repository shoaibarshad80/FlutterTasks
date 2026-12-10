-- ============================================================================
-- Upgrade: per-user row level security for an EXISTING project
--
-- If you already ran the old supabase/schema.sql (permissive "demo full
-- access" policies, no user_id column), run THIS file once in
-- SQL Editor -> New query -> Run. New projects can skip it: the current
-- schema.sql already includes all of this.
--
-- What it does:
--   1. Adds a user_id column to each table (defaults to the inserting
--      user, foreign-keyed to auth.users).
--   2. Replaces the permissive demo policies with per-user policies: a
--      signed-in user can only ever read/write their own rows, and
--      anonymous requests (publishable key without a session) get nothing.
-- ============================================================================

-- 1. user_id column on each table (no NOT NULL so the ALTER cannot fail on
--    pre-existing rows; such rows simply become invisible until re-saved).
alter table public.contacts add column if not exists user_id uuid default auth.uid() references auth.users (id) on delete cascade;
alter table public.messages add column if not exists user_id uuid default auth.uid() references auth.users (id) on delete cascade;
alter table public.calls    add column if not exists user_id uuid default auth.uid() references auth.users (id) on delete cascade;
alter table public.statuses add column if not exists user_id uuid default auth.uid() references auth.users (id) on delete cascade;

-- 2. Filter indexes.
create index if not exists idx_contacts_user on public.contacts (user_id);
create index if not exists idx_messages_user on public.messages (user_id);
create index if not exists idx_calls_user    on public.calls    (user_id);
create index if not exists idx_statuses_user on public.statuses (user_id);

-- 3. Swap the policies: remove the demo full access, add per-user rules.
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
