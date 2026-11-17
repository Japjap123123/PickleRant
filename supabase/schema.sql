-- =============================================================================
-- PICKLERANT - PHASE M1: SUPABASE DATABASE SCHEMA
-- =============================================================================
-- Run this entire script in the Supabase SQL Editor.
-- Note: Row Level Security (RLS) is intentionally NOT enabled in Phase M1.
-- =============================================================================

-- Enable pgcrypto if not already enabled (for gen_random_uuid)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =============================================================================
-- 1. TABLES & CONSTRAINTS
-- =============================================================================

-- 1.1 PROFILES (replaces local `users` table; linked to auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username text UNIQUE NOT NULL,
  role text NOT NULL DEFAULT 'user'
    CHECK (role IN ('user', 'moderator', 'admin')),
  avatar_url text,
  bio text,
  skill_level text NOT NULL DEFAULT 'Intermediate'
    CHECK (skill_level IN ('Beginner', 'Intermediate', 'Advanced', 'Pro')),
  favorite_paddle text,
  home_court text,
  strikes integer NOT NULL DEFAULT 0
    CHECK (strikes >= 0),
  status text NOT NULL DEFAULT 'active'
    CHECK (status IN ('active', 'suspended', 'banned')),
  suspended_until timestamptz,
  approved_rant_count integer NOT NULL DEFAULT 0
    CHECK (approved_rant_count >= 0),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 1.2 RANTS
CREATE TABLE IF NOT EXISTS public.rants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  title text NOT NULL,
  body text NOT NULL,
  mood_tag text NOT NULL
    CHECK (mood_tag IN ('Victory', 'Salty', 'Funny', 'Drama', 'Gear', 'Question')),
  category text NOT NULL
    CHECK (category IN (
      'Bad Calls',
      'Line Disputes',
      'Kitchen Violations',
      'Paddle Drama',
      'Partner Problems',
      'Court Conditions',
      'Tournament Stories',
      'Good Vibes'
    )),
  intensity integer NOT NULL DEFAULT 3
    CHECK (intensity BETWEEN 1 AND 5),
  court_name text,
  image_url text,
  is_anonymous boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'approved', 'removed')),
  flagged_off_topic boolean NOT NULL DEFAULT false,
  removal_reason text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

-- 1.3 COMMENTS
CREATE TABLE IF NOT EXISTS public.comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rant_id uuid NOT NULL REFERENCES public.rants(id) ON DELETE CASCADE,
  author_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  parent_comment_id uuid REFERENCES public.comments(id) ON DELETE CASCADE,
  body text NOT NULL,
  status text NOT NULL DEFAULT 'visible'
    CHECK (status IN ('visible', 'removed')),
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 1.4 REACTIONS
CREATE TABLE IF NOT EXISTS public.reactions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  rant_id uuid NOT NULL REFERENCES public.rants(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  type text NOT NULL
    CHECK (type IN ('pickle_power', 'same', 'haha', 'paddle_down')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_reactions_rant_user UNIQUE (rant_id, user_id)
);

-- 1.5 BOOKMARKS
CREATE TABLE IF NOT EXISTS public.bookmarks (
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  rant_id uuid NOT NULL REFERENCES public.rants(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, rant_id),
  CONSTRAINT uq_bookmarks_user_rant UNIQUE (user_id, rant_id)
);

-- 1.6 REPORTS
CREATE TABLE IF NOT EXISTS public.reports (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  target_type text NOT NULL
    CHECK (target_type IN ('rant', 'comment')),
  target_id uuid NOT NULL,
  reason text NOT NULL
    CHECK (reason IN ('off_topic', 'offensive', 'spam', 'other')),
  note text,
  status text NOT NULL DEFAULT 'open'
    CHECK (status IN ('open', 'resolved', 'dismissed')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT uq_reports_reporter_target UNIQUE (reporter_id, target_type, target_id)
);

-- 1.7 MODERATION LOGS
CREATE TABLE IF NOT EXISTS public.moderation_logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  moderator_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  action text NOT NULL
    CHECK (action IN (
      'approve',
      'remove',
      'remove_comment',
      'warn',
      'strike',
      'suspend',
      'unsuspend',
      'ban',
      'change_role',
      'role_change',
      'dismiss_reports'
    )),
  target_user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  target_type text
    CHECK (target_type IS NULL OR target_type IN ('rant', 'comment', 'user')),
  target_id uuid,
  reason text,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 1.8 NOTIFICATIONS
CREATE TABLE IF NOT EXISTS public.notifications (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  type text NOT NULL
    CHECK (type IN (
      'strike',
      'warning',
      'suspension',
      'rantApproved',
      'rant_approved',
      'rantRemoved',
      'rant_removed',
      'reaction',
      'comment',
      'reply',
      'system'
    )),
  message text NOT NULL,
  related_rant_id uuid REFERENCES public.rants(id) ON DELETE SET NULL,
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- 1.9 GLOSSARY TERMS
CREATE TABLE IF NOT EXISTS public.glossary_terms (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  term text UNIQUE NOT NULL,
  definition text NOT NULL
);

-- =============================================================================
-- 2. INDEXES
-- =============================================================================

-- Required primary indexes
CREATE INDEX IF NOT EXISTS idx_rants_status_created_at ON public.rants(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_rants_author_id ON public.rants(author_id);
CREATE INDEX IF NOT EXISTS idx_comments_rant_id ON public.comments(rant_id);
CREATE INDEX IF NOT EXISTS idx_notifications_user_is_read ON public.notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_reports_status ON public.reports(status);

-- Additional performance indexes for filtering and joins
CREATE INDEX IF NOT EXISTS idx_rants_mood_tag ON public.rants(mood_tag);
CREATE INDEX IF NOT EXISTS idx_rants_category ON public.rants(category);
CREATE INDEX IF NOT EXISTS idx_rants_court_name ON public.rants(court_name);
CREATE INDEX IF NOT EXISTS idx_reactions_rant_id ON public.reactions(rant_id);
CREATE INDEX IF NOT EXISTS idx_bookmarks_user_id ON public.bookmarks(user_id);
CREATE INDEX IF NOT EXISTS idx_reports_target ON public.reports(target_type, target_id);
CREATE INDEX IF NOT EXISTS idx_moderation_logs_created_at ON public.moderation_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_moderation_logs_target_user ON public.moderation_logs(target_user_id);

-- Auto-update `updated_at` on rants
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_rants_updated_at ON public.rants;
CREATE TRIGGER trg_rants_updated_at
  BEFORE UPDATE ON public.rants
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- =============================================================================
-- 3. AUTH.USERS -> PROFILES TRIGGER
-- =============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_username text;
  v_skill_level text;
  v_favorite_paddle text;
  v_home_court text;
  v_bio text;
  v_avatar_url text;
BEGIN
  -- Extract username from raw_user_meta_data, fallback to email prefix + short id
  v_username := NULLIF(TRIM(NEW.raw_user_meta_data->>'username'), '');
  IF v_username IS NULL THEN
    v_username := split_part(COALESCE(NEW.email, 'player'), '@', 1) || '_' || substr(NEW.id::text, 1, 6);
  END IF;

  -- Extract and validate skill_level
  v_skill_level := NULLIF(TRIM(NEW.raw_user_meta_data->>'skill_level'), '');
  IF v_skill_level IS NULL OR v_skill_level NOT IN ('Beginner', 'Intermediate', 'Advanced', 'Pro') THEN
    v_skill_level := 'Intermediate';
  END IF;

  v_favorite_paddle := NULLIF(TRIM(NEW.raw_user_meta_data->>'favorite_paddle'), '');
  v_home_court := NULLIF(TRIM(NEW.raw_user_meta_data->>'home_court'), '');
  v_bio := NULLIF(TRIM(NEW.raw_user_meta_data->>'bio'), '');
  v_avatar_url := NULLIF(TRIM(NEW.raw_user_meta_data->>'avatar_url'), '');

  INSERT INTO public.profiles (
    id,
    username,
    role,
    avatar_url,
    bio,
    skill_level,
    favorite_paddle,
    home_court,
    strikes,
    status,
    approved_rant_count,
    created_at
  ) VALUES (
    NEW.id,
    v_username,
    'user',
    v_avatar_url,
    v_bio,
    v_skill_level,
    v_favorite_paddle,
    v_home_court,
    0,
    'active',
    0,
    now()
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- =============================================================================
-- 4. ROLE CHECK HELPER & RANTS_PUBLIC VIEW (ANONYMITY PROTECTION)
-- =============================================================================

-- Helper: returns true if the current authenticated user is a moderator or admin
CREATE OR REPLACE FUNCTION public.is_mod_or_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('moderator', 'admin')
  );
$$;

-- View `rants_public`:
-- Returns approved rants with author metadata, reaction counts, and comment counts.
-- Masks author fields when `is_anonymous` is true UNLESS the caller is a moderator or admin.
CREATE OR REPLACE VIEW public.rants_public AS
SELECT
  r.id,
  CASE
    WHEN r.is_anonymous AND NOT public.is_mod_or_admin() THEN NULL
    ELSE r.author_id
  END AS author_id,
  r.title,
  r.body,
  r.mood_tag,
  r.category,
  r.intensity,
  r.court_name,
  r.image_url,
  r.is_anonymous,
  r.status,
  r.flagged_off_topic,
  r.removal_reason,
  r.created_at,
  r.updated_at,
  CASE
    WHEN r.is_anonymous AND NOT public.is_mod_or_admin() THEN 'Anonymous Dinker'
    ELSE p.username
  END AS author_username,
  CASE
    WHEN r.is_anonymous AND NOT public.is_mod_or_admin() THEN NULL
    ELSE p.avatar_url
  END AS author_avatar_url,
  CASE
    WHEN r.is_anonymous AND NOT public.is_mod_or_admin() THEN NULL
    ELSE p.skill_level
  END AS author_skill_level,
  CASE
    WHEN r.is_anonymous AND NOT public.is_mod_or_admin() THEN NULL
    ELSE p.role
  END AS author_role,
  COALESCE(rx.reaction_count, 0)::int AS reaction_count,
  COALESCE(rx.pickle_power_count, 0)::int AS pickle_power_count,
  COALESCE(rx.same_count, 0)::int AS same_count,
  COALESCE(rx.haha_count, 0)::int AS haha_count,
  COALESCE(rx.paddle_down_count, 0)::int AS paddle_down_count,
  COALESCE(cm.comment_count, 0)::int AS comment_count,
  urx.type AS user_reaction,
  (bm.user_id IS NOT NULL) AS is_bookmarked,
  (r.author_id = auth.uid()) AS is_own_rant
FROM public.rants r
JOIN public.profiles p ON p.id = r.author_id
LEFT JOIN LATERAL (
  SELECT
    COUNT(*) AS reaction_count,
    COUNT(*) FILTER (WHERE type = 'pickle_power') AS pickle_power_count,
    COUNT(*) FILTER (WHERE type = 'same') AS same_count,
    COUNT(*) FILTER (WHERE type = 'haha') AS haha_count,
    COUNT(*) FILTER (WHERE type = 'paddle_down') AS paddle_down_count
  FROM public.reactions
  WHERE rant_id = r.id
) rx ON true
LEFT JOIN LATERAL (
  SELECT COUNT(*) AS comment_count
  FROM public.comments
  WHERE rant_id = r.id
    AND status = 'visible'
) cm ON true
LEFT JOIN public.reactions urx
  ON urx.rant_id = r.id AND urx.user_id = auth.uid()
LEFT JOIN public.bookmarks bm
  ON bm.rant_id = r.id AND bm.user_id = auth.uid()
WHERE r.status = 'approved';

-- =============================================================================
-- 5. SQL FUNCTIONS & VIEWS FOR FEED, RANT OF THE WEEK, LEADERBOARD & STATS
-- =============================================================================

-- 5.1 Feed function with optional mood/category filter and sorting
CREATE OR REPLACE FUNCTION public.get_rants_feed(
  p_mood text DEFAULT NULL,
  p_category text DEFAULT NULL,
  p_sort text DEFAULT 'newest',
  p_limit int DEFAULT 10,
  p_offset int DEFAULT 0
)
RETURNS SETOF public.rants_public
LANGUAGE sql
STABLE
AS $$
  SELECT *
  FROM public.rants_public rp
  WHERE (p_mood IS NULL OR rp.mood_tag = p_mood)
    AND (p_category IS NULL OR rp.category = p_category)
  ORDER BY
    CASE WHEN p_sort = 'mostReacted' THEN rp.reaction_count END DESC NULLS LAST,
    CASE WHEN p_sort = 'mostCommented' THEN rp.comment_count END DESC NULLS LAST,
    rp.created_at DESC
  LIMIT p_limit
  OFFSET p_offset;
$$;

-- 5.2 Rant of the Week (most reacted approved rant in the last 7 days;
-- falls back to most reacted overall if no approved rants exist in the last 7 days)
CREATE OR REPLACE FUNCTION public.get_rant_of_the_week()
RETURNS SETOF public.rants_public
LANGUAGE sql
STABLE
AS $$
  SELECT *
  FROM public.rants_public rp
  ORDER BY
    (rp.created_at >= now() - interval '7 days') DESC,
    rp.reaction_count DESC,
    rp.comment_count DESC,
    rp.created_at DESC
  LIMIT 1;
$$;

-- 5.3 Court Leaderboard (rants per court split by Salty and Victory)
CREATE OR REPLACE VIEW public.court_leaderboard_view AS
SELECT
  court_name,
  COUNT(*)::int AS rant_count,
  ROUND(AVG(intensity)::numeric, 2)::float8 AS avg_intensity,
  COUNT(*) FILTER (WHERE mood_tag = 'Salty')::int AS salty_count,
  COUNT(*) FILTER (WHERE mood_tag = 'Victory')::int AS victory_count
FROM public.rants
WHERE status = 'approved'
  AND court_name IS NOT NULL
  AND TRIM(court_name) <> ''
GROUP BY court_name
ORDER BY rant_count DESC, avg_intensity DESC;

CREATE OR REPLACE FUNCTION public.get_court_leaderboard(p_limit int DEFAULT 10)
RETURNS TABLE (
  court_name text,
  rant_count int,
  avg_intensity float8,
  salty_count int,
  victory_count int
)
LANGUAGE sql
STABLE
AS $$
  SELECT
    court_name,
    rant_count,
    avg_intensity,
    salty_count,
    victory_count
  FROM public.court_leaderboard_view
  LIMIT p_limit;
$$;

-- 5.4 Moderation Stats: Rants per Mood
CREATE OR REPLACE FUNCTION public.get_rants_per_mood()
RETURNS TABLE (
  mood_tag text,
  count int
)
LANGUAGE sql
STABLE
AS $$
  SELECT
    mood_tag,
    COUNT(*)::int AS count
  FROM public.rants
  GROUP BY mood_tag
  ORDER BY count DESC;
$$;

-- 5.5 Moderation Stats: Rants per Category
CREATE OR REPLACE FUNCTION public.get_rants_per_category()
RETURNS TABLE (
  category text,
  count int
)
LANGUAGE sql
STABLE
AS $$
  SELECT
    category,
    COUNT(*)::int AS count
  FROM public.rants
  GROUP BY category
  ORDER BY count DESC;
$$;

-- 5.6 Moderation Stats: Reports per Day (last N days)
CREATE OR REPLACE FUNCTION public.get_reports_per_day(p_days int DEFAULT 7)
RETURNS TABLE (
  report_date text,
  count int
)
LANGUAGE sql
STABLE
AS $$
  SELECT
    to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD') AS report_date,
    COUNT(*)::int AS count
  FROM public.reports
  WHERE created_at >= now() - make_interval(days => p_days)
  GROUP BY to_char(created_at AT TIME ZONE 'UTC', 'YYYY-MM-DD')
  ORDER BY report_date DESC
  LIMIT p_days;
$$;

-- 5.7 Moderation Stats: Top Reported Users
CREATE OR REPLACE FUNCTION public.get_top_reported_users(p_limit int DEFAULT 5)
RETURNS TABLE (
  user_id uuid,
  username text,
  role text,
  strikes int,
  status text,
  total_reports int
)
LANGUAGE sql
STABLE
AS $$
  WITH reported_targets AS (
    SELECT
      CASE
        WHEN rep.target_type = 'rant' THEN (SELECT rn.author_id FROM public.rants rn WHERE rn.id = rep.target_id)
        ELSE (SELECT cm.author_id FROM public.comments cm WHERE cm.id = rep.target_id)
      END AS target_author_id
    FROM public.reports rep
  )
  SELECT
    p.id AS user_id,
    p.username,
    p.role,
    p.strikes,
    p.status,
    COUNT(*)::int AS total_reports
  FROM reported_targets rt
  JOIN public.profiles p ON p.id = rt.target_author_id
  GROUP BY p.id, p.username, p.role, p.strikes, p.status
  ORDER BY total_reports DESC
  LIMIT p_limit;
$$;

-- 5.8 Combined Moderation Stats RPC (returns all 4 chart datasets as JSONB)
CREATE OR REPLACE FUNCTION public.get_moderation_stats(
  p_days int DEFAULT 7,
  p_top_limit int DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
  v_by_mood jsonb;
  v_by_category jsonb;
  v_reports_per_day jsonb;
  v_top_users jsonb;
BEGIN
  SELECT COALESCE(jsonb_object_agg(mood_tag, count), '{}'::jsonb)
    INTO v_by_mood
    FROM public.get_rants_per_mood();

  SELECT COALESCE(jsonb_object_agg(category, count), '{}'::jsonb)
    INTO v_by_category
    FROM public.get_rants_per_category();

  SELECT COALESCE(jsonb_agg(row_to_json(r)), '[]'::jsonb)
    INTO v_reports_per_day
    FROM public.get_reports_per_day(p_days) r;

  SELECT COALESCE(jsonb_agg(row_to_json(u)), '[]'::jsonb)
    INTO v_top_users
    FROM public.get_top_reported_users(p_top_limit) u;

  RETURN jsonb_build_object(
    'rants_by_mood', v_by_mood,
    'rants_by_category', v_by_category,
    'reports_per_day', v_reports_per_day,
    'top_reported_users', v_top_users
  );
END;
$$;

-- =============================================================================
-- 6. SEED GLOSSARY TERMS (25 PICKLEBALL TERMS)
-- =============================================================================

INSERT INTO public.glossary_terms (term, definition) VALUES
  ('Dink', 'A soft shot hit from near the non-volley zone line that arcs gently over the net into the opponents kitchen.'),
  ('Kitchen (NVZ)', 'The 7-foot Non-Volley Zone extending from both sides of the net where volleying the ball out of the air is illegal.'),
  ('Erne', 'An advanced shot where a player jumps outside or around the kitchen boundary to volley the ball out of the air legally.'),
  ('ATP (Around the Post)', 'A shot hit from wide outside the sideline that travels around the outside of the net post rather than over the net.'),
  ('Third Shot Drop', 'A soft arc shot hit from near the baseline on the third shot of a rally designed to land in the kitchen so the serving team can approach the net.'),
  ('Banger', 'A player who relies almost entirely on hard, high-velocity drives and fast pace rather than soft dinking.'),
  ('Stacking', 'A doubles strategy where partners arrange themselves so each player stays on their preferred side (forehand/backhand) regardless of score.'),
  ('Volley', 'Hitting the ball in the air before it bounces on the court surface.'),
  ('Lob', 'A high, deep shot aimed over the heads of opponents at the kitchen line to force them back to the baseline.'),
  ('Baseline', 'The boundary line at the very back of each side of the court, 22 feet from the net.'),
  ('Line Call', 'Determining whether a ball landed in or out; in pickleball, players call their own side, and any ball touching the line is IN (except NVZ on serve).'),
  ('Pickle', 'A humorous phrase yelled to warn other players that a game is about to begin or when a server is ready.'),
  ('Golden Pickle', 'Winning an entire game 11-0 on the very first server rotation without giving up a side out or single point.'),
  ('Paddle Tap', 'The universal pickleball courtesy gesture tapping paddles together at the net after a game.'),
  ('Body Bag', 'Colloquial term for hitting an opponent directly with a hard speedup shot in the torso during a rapid firefight.'),
  ('Bert', 'An Erne executed on your partners side of the court, jumping across their boundary line to smash an angle.'),
  ('Poach', 'In doubles, stepping across into your partners court territory to strike a ball meant for them.'),
  ('Freeze', 'A tournament scoring rule where a trailing or leading team must win points exclusively on their serve.'),
  ('Side Out', 'When the serving team loses their serve rotation, awarding service over to the opposing team.'),
  ('Let', 'A replay of a point triggered by court interference, a stray ball rolling into play, or equipment malfunction.'),
  ('Dead Ball', 'The state of the ball when a point has concluded and no further play or challenge can occur.'),
  ('Falafel', 'A dead-hit shot with zero power that flops short into the net due to poor contact.'),
  ('Scorpion', 'A defensive crouch reflex volley where a player drops low with paddle overhead to counter a body banger.'),
  ('Nasty Nelson', 'An intentional serve aimed directly at the non-receiving partner standing at the kitchen to win a point off their body.'),
  ('Reset', 'Absorbing pace from an opponents smash or drive by soft-blocking it gently into the kitchen to neutralize the point.')
ON CONFLICT (term) DO UPDATE
  SET definition = EXCLUDED.definition;
