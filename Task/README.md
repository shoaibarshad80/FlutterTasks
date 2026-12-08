# Task — Offline-first WhatsApp-style app with Supabase sign-in & sync

A WhatsApp-style Flutter demo, **offline-first** with **Supabase authentication**:

- The app **launches on a sign-in page** (email + password, sign in or create an account).
- After signing in, the local SQLite database is the source of truth: the app works
  fully without internet and every change automatically syncs to **Supabase** when
  the network is available.
- All the old hardcoded mock data (contacts, chats, calls, statuses, personal
  email) was removed — the app starts empty and everything you create is real,
  persisted data.
- **Sign out wipes all local data** and returns to the sign-in page.

## App flow

```
launch ──► SignInPage (email + password)
              │  sign in / create account (Supabase Auth)
              ▼
         HomeScreen (chats / status / calls)          ← starts EMPTY, no demo data
              │  writes
              ▼
         AppState ──► LocalDatabase (SQLite)          ← source of truth
                          │   pending rows (sync_status ≠ 0)
                          ▼
                    SyncService ──► Supabase (Postgres)
                          ▲
                          └── pull rows with updated_at > last_sync, merge LWW
```

- **Local first:** every contact, message, call and status is written to the
  on-device SQLite database immediately, flagged as *pending*.
- **Sync triggers:** sign-in, connectivity restored, 2 s after any local change
  (debounced), and once a minute as a safety net.
- **Push:** pending rows are upserted to Supabase (idempotent by UUID primary
  key); soft-deletes propagate as tombstones (`deleted_at`).
- **Pull:** rows changed remotely since the last sync are merged into SQLite
  with **last-write-wins** on `updated_at`; rows with pending local changes
  always win, so nothing you typed offline is ever overwritten.
- **Cloud-sync indicator:** the icon in the app bar shows the current state
  (offline / syncing / synced / error) — tap it to sync now.
- **Settings** shows the signed-in account, connection, last sync time and the
  number of pending changes, plus **Sign out** (wipes local data).

## Project layout

```
lib/
  main.dart                  entry: init DB + Supabase, auth gate (sign-in first)
  config/app_config.dart     ← PASTE YOUR SUPABASE KEYS HERE
  models/chat_models.dart    Contact / ChatMessage / CallEntry / StatusEntry
  data/local_database.dart   SQLite helper (schema, CRUD, pending queue, LWW merge, clearAll)
  data/supabase_service.dart Supabase REST wrapper (fetch / upsert / soft-delete)
  services/sync_service.dart the offline-first sync engine (start / stop)
  state/app_state.dart       app-wide state + actions (local first, then sync)
  ui/sign_in_page.dart       LAUNCH SCREEN — Supabase email/password sign-in
  ui/                        home, chats, chat detail, calls, status, settings
supabase/schema.sql          SQL to run once in the Supabase SQL editor
```

## Setup (one time)

1. **Create a Supabase project** at <https://supabase.com> (free tier is fine).
2. **Create the tables:** Supabase dashboard → *SQL Editor* → new query →
   paste the whole contents of `supabase/schema.sql` → **Run**. The policies
   cover both the `anon` and `authenticated` roles, so sync works while
   signed in.
3. **Enable email auth:** dashboard → *Authentication* → *Providers* → Email
   is enabled by default. Disable "Confirm email" if you want to test without
   clicking confirmation links.
4. **Copy your keys:** dashboard → *Project Settings* → *API* → **Project URL**
   and **anon public** key.
5. **Paste them** into `lib/config/app_config.dart`:
   ```dart
   static const String supabaseUrl = 'https://xxxxx.supabase.co';
   static const String supabaseAnonKey = 'eyJhbGciOi...';
   ```
6. Install dependencies and run:
   ```bash
   flutter pub get
   flutter run
   ```

### Testing without Supabase keys

Until step 5 is done the app still launches on the sign-in page, which shows a
"not configured" banner and a **Continue offline (test mode)** button — tap it
to use the full app with local-only storage (no account, no sync).

## Testing the flow by hand

1. Launch → sign-in page appears first. Create an account (or sign in).
2. Add a contact and send a few messages while online → Supabase *Table
   Editor* shows the rows in `contacts` / `messages`.
3. Turn **off** the network, send more messages → the app works normally and
   the app bar shows *offline*; rows are queued locally.
4. Turn the network **back on** → within seconds the queued rows are pushed
   and everything appears in Supabase.
5. Tap **Sign out** (drawer or Settings) → local data is wiped and the
   sign-in page returns. Sign in again → your synced data is pulled back.

## Platforms

| Platform | Local DB | Sync |
| --- | --- | --- |
| Android / iOS | SQLite (sqflite) | ✅ |
| Windows / Linux | SQLite (sqflite_common_ffi) | ✅ |
| Web (Chrome) | SQLite wasm (sqflite_common_ffi_web), browser storage | test mode — full app runs, sync activates once keys are configured |
| macOS | SQLite (sqflite) | ✅ |

Quick test in a browser without an emulator: `flutter run -d chrome`.

Android: `INTERNET` and `ACCESS_NETWORK_STATE` permissions are already added
to `AndroidManifest.xml`; `minSdk` is set to 24.

## Tests

```bash
flutter test
```

Run against an in-memory SQLite database with Supabase disabled. They verify:
the app starts with empty lists (no mock data), contact/message/call/status
creation persists locally with pending sync flags, deleting tombstones,
sign-out wipes all local data, and the sign-in page renders correctly as the
launch screen (with and without Supabase configured).
