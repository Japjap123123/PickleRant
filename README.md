# Picklerant 🏓🔥

**The Court Is Your Soapbox.**  
Picklerant is a full-featured pickleball community rant, discovery, moderation, and role-based governance app built with **Flutter** and **Supabase** (PostgreSQL, Auth, Storage, and Realtime).

---

## ✨ Key Features

- **Role-Based Community Governance**: Supports **User**, **Moderator**, and **Admin** roles enforced both in the UI and on the server via PostgreSQL Row-Level Security (RLS) and `SECURITY DEFINER` RPCs.
- **Trust & Keyword Auto-Moderation**:
  - New players (`approved_rant_count < 3`) have their rants held in the **Pending Queue** for moderator review.
  - Trusted players (`approved_rant_count >= 3`) whose rants contain valid pickleball terms and no banned words go live immediately.
- **Database-Enforced Anonymity**: Anonymous rants mask `author_id` (`NULL`), `author_username` (`'Anonymous Dink'`), and `author_avatar_url` (`NULL`) at the PostgreSQL view (`rants_public`) and RLS layer so normal users never receive the real author over the network, while moderators and admins see the real author during review.
- **3-Strike Auto-Suspension System**: Removing a rant or comment with a strike increments the author's strike count; reaching **3 strikes** automatically suspends the user for **7 days** and resets their strikes to `0`.
- **Supabase Storage Integration**: Compressed image uploads for user avatars (`avatars` bucket) and rant photos (`rant-images` bucket) with folder-scoped RLS policies (`<user_id>/<filename>`).
- **Supabase Realtime**:
  - Live unread notification badge and list updates (`public.notifications`).
  - Non-intrusive **"New Rants • Tap to refresh"** floating pill when new approved rants arrive (`public.rants`).
- **Offline & Error Resilience**: Friendly error states, `"No connection. Try again."` snackbars, shimmer loading skeletons, and retry buttons across all list screens.

---

## 🚀 Complete Supabase Setup Guide

### 1. Create a Supabase Project
1. Go to [https://supabase.com/dashboard](https://supabase.com/dashboard) and click **New project**.
2. Choose an organization, enter **Picklerant** as the project name, set a strong database password, and select a region close to you.
3. Once the project finishes provisioning:
   - Navigate to **Authentication → Providers → Email**.
   - Turn **OFF** **"Confirm email"** and click **Save** so newly registered accounts can sign in immediately without email verification links.

---

### 2. Run the SQL Scripts in Order
Open **SQL Editor → New query** in your Supabase Dashboard and execute the following SQL files from the `supabase/` folder **in this exact order**:

1. **`supabase/schema.sql`**  
   Creates all 9 tables (`profiles`, `rants`, `comments`, `reactions`, `bookmarks`, `reports`, `moderation_logs`, `notifications`, `glossary_terms`), foreign keys, constraints, indexes, the `on_auth_user_created` profile creation trigger, the `rants_public` anonymity view, feed/search/leaderboard RPCs, and seeds the 25 pickleball glossary terms.
2. **`supabase/security.sql`**  
   Enables Row-Level Security (RLS) on all 9 tables, creates role helper functions (`is_moderator()`, `is_admin()`, `is_active_user()`), installs the `trg_protect_profile_sensitive_columns` trigger, configures all table policies, creates notification triggers on reactions/comments, and defines all `SECURITY DEFINER` moderation & admin RPCs (`create_rant`, `approve_rant`, `remove_rant`, `remove_comment`, `warn_user`, `dismiss_reports`, `admin_*`).
3. **`supabase/storage.sql`**  
   Creates the public `avatars` (2 MB limit) and `rant-images` (5 MB limit) Storage buckets and configures RLS policies on `storage.objects` so active signed-in users can only upload/update/delete image files inside their own `<user_id>/` folder.
4. **`supabase/realtime.sql`**  
   Configures `REPLICA IDENTITY FULL` and adds `public.notifications` and `public.rants` to the `supabase_realtime` publication.
5. *(Optional)* **`supabase/security_audit.sql`**  
   Runs a non-destructive transactional security audit (`BEGIN ... ROLLBACK`) verifying RLS policies and RPC permissions (a)–(f).

---

### 3. Configure Environment Variables (`.env`)

1. Copy `.env.example` to `.env` in the project root:
   ```bash
   cp .env.example .env
   ```
2. In your Supabase Dashboard, go to **Project Settings → API** and copy your **Project URL** and **`anon` / `publishable` key** into `.env`:
   ```env
   SUPABASE_URL=https://your-project-ref.supabase.co
   SUPABASE_ANON_KEY=your-anon-or-publishable-key
   ```

> ⚠️ **SECURITY WARNING — KEEP KEYS OUT OF GIT**
> - **Never commit `.env` or `.env.seed` to version control.** Both files are listed in `.gitignore`.
> - **Never place your `service_role` / `sb_secret_...` key inside `.env` or anywhere in the Flutter app (`lib/`).** The Flutter client must **only** use the public `anon` (`sb_publishable_...`) key so all requests are governed by Row-Level Security (RLS).
> - The `service_role` key bypasses RLS completely and must **only** be stored in `.env.seed` on a developer machine for running `tools/seed.js`.

---

### 4. Seed Demo Accounts & Rants (`tools/seed.js`)

Picklerant includes an idempotent Node.js seeding script (`tools/seed.js`) that creates 8 demo accounts across all roles, 28 rants (23 approved, 3 pending, 2 removed), comments, reactions, bookmarks, reports, moderation logs, and notifications.

1. Copy `.env.seed.example` to `.env.seed`:
   ```bash
   cp .env.seed.example .env.seed
   ```
2. Fill in `.env.seed` with your **Project URL** and **`service_role` (`sb_secret_...`) key** from **Project Settings → API**:
   ```env
   SUPABASE_URL=https://your-project-ref.supabase.co
   SUPABASE_SERVICE_ROLE_KEY=your-service-role-secret-key
   ```
3. Run the seed script (requires Node.js 18+):
   ```bash
   node tools/seed.js
   ```
   *(Running `node tools/seed.js` multiple times is safe and will not duplicate users or rants.)*

---

### 5. Run the Flutter App

1. Install Dart/Flutter dependencies:
   ```bash
   flutter pub get
   ```
2. Run the app on your connected device, emulator, or desktop target:
   ```bash
   flutter run
   ```
3. Run static analysis and unit/integration tests:
   ```bash
   flutter analyze
   flutter test
   ```

---

## 🔑 Demo Accounts (Created by `tools/seed.js`)

All demo accounts use the password: **`Pickle123!`**

| Role | Username | Email | Notes |
| :--- | :--- | :--- | :--- |
| **Admin** | `pickle_czar` | `czar@picklerant.app` | Full access to Moderation Dashboard + User Management |
| **Moderator** | `court_judge` | `judge@picklerant.app` | Access to Pending Queue, Reported Content, Mod Log, Stats |
| **Moderator** | `kitchen_police` | `kp@picklerant.app` | Moderator account |
| **User (Trusted)** | `dink_master` | `dink@picklerant.app` | 5 approved rants — new rants go live immediately |
| **User (Trusted)** | `banger_bill` | `bill@picklerant.app` | 4 approved rants, 1 strike |
| **User (Suspended)** | `salty_sam` | `sam@picklerant.app` | Actively suspended for 5 days (read-only mode) |
| **User (New)** | `rookie_reese` | `reese@picklerant.app` | 1 approved rant (`< 3` trust threshold — rants go to Pending) |
| **User (Trusted)** | `volley_val` | `val@picklerant.app` | 3 approved rants |
