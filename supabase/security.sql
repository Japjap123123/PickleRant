-- =============================================================================
-- PICKLERANT - PHASE M2: ROW LEVEL SECURITY (RLS), TRIGGERS & RPC FUNCTIONS
-- =============================================================================
-- Run this entire script in the Supabase SQL Editor after supabase/schema.sql.
-- =============================================================================

-- =============================================================================
-- 1. SECURITY HELPER FUNCTIONS (SECURITY DEFINER, STABLE)
-- =============================================================================

-- 1.1 is_moderator(): true if caller has role 'moderator' or 'admin'
CREATE OR REPLACE FUNCTION public.is_moderator()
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

-- Keep is_mod_or_admin() in sync as an alias for schema.sql views
CREATE OR REPLACE FUNCTION public.is_mod_or_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT public.is_moderator();
$$;

-- 1.2 is_admin(): true if caller has role 'admin'
CREATE OR REPLACE FUNCTION public.is_admin()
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
      AND role = 'admin'
  );
$$;

-- 1.3 is_active_user(): true if caller is 'active', or 'suspended' with suspended_until in the past
CREATE OR REPLACE FUNCTION public.is_active_user()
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
      AND (
        status = 'active'
        OR (status = 'suspended' AND suspended_until IS NOT NULL AND suspended_until <= now())
      )
  );
$$;

-- =============================================================================
-- 2. PROFILE SENSITIVE COLUMNS PROTECTION TRIGGER
-- =============================================================================
-- Blocks any client from updating role, status, strikes, suspended_until,
-- approved_rant_count, or created_at unless called via our SECURITY DEFINER
-- functions (which set app.bypass_profile_guard = 'true') or database admin.

CREATE OR REPLACE FUNCTION public.protect_profile_sensitive_columns()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  -- Allow trusted server-side RPCs or superuser/service_role in SQL Editor
  IF COALESCE(current_setting('app.bypass_profile_guard', true), '') = 'true'
     OR current_user IN ('postgres', 'service_role', 'supabase_admin', 'supabase_auth_admin') THEN
    RETURN NEW;
  END IF;

  IF NEW.role IS DISTINCT FROM OLD.role THEN
    RAISE EXCEPTION 'Permission denied: cannot modify role.';
  END IF;

  IF NEW.status IS DISTINCT FROM OLD.status THEN
    RAISE EXCEPTION 'Permission denied: cannot modify account status.';
  END IF;

  IF NEW.strikes IS DISTINCT FROM OLD.strikes THEN
    RAISE EXCEPTION 'Permission denied: cannot modify strikes.';
  END IF;

  IF NEW.suspended_until IS DISTINCT FROM OLD.suspended_until THEN
    RAISE EXCEPTION 'Permission denied: cannot modify suspended_until.';
  END IF;

  IF NEW.approved_rant_count IS DISTINCT FROM OLD.approved_rant_count THEN
    RAISE EXCEPTION 'Permission denied: cannot modify approved_rant_count.';
  END IF;

  IF NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'Permission denied: cannot modify created_at.';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_sensitive_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_sensitive_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_profile_sensitive_columns();

-- =============================================================================
-- 3. ENABLE ROW LEVEL SECURITY (RLS) ON ALL TABLES
-- =============================================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rants ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.moderation_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.glossary_terms ENABLE ROW LEVEL SECURITY;

-- =============================================================================
-- 4. RLS POLICIES & TABLE PRIVILEGE HARDENING
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 4.1 PROFILES
-- Any signed-in user can read; user can update only their own non-sensitive fields.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "profiles_select_authenticated" ON public.profiles;
CREATE POLICY "profiles_select_authenticated"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (true);

DROP POLICY IF EXISTS "profiles_update_own" ON public.profiles;
CREATE POLICY "profiles_update_own"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

REVOKE INSERT, DELETE ON public.profiles FROM anon, authenticated;
REVOKE UPDATE ON public.profiles FROM anon, authenticated;
GRANT SELECT ON public.profiles TO authenticated;
GRANT UPDATE (username, bio, avatar_url, skill_level, favorite_paddle, home_court) ON public.profiles TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.2 RANTS
-- Public feed reads through `rants_public` (which masks anonymous authors).
-- Direct reads on `rants` allow:
--   - non-anonymous approved rants (for everyone),
--   - the author's own rants in any status (including their own anonymous rants),
--   - all rants for moderators and admins.
-- This guarantees a normal user can NEVER read `author_id` of someone else's
-- anonymous rant even by querying the `rants` table directly.
-- Inserts, edits, and status changes go strictly through RPC functions.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "rants_select_policy" ON public.rants;
CREATE POLICY "rants_select_policy"
  ON public.rants
  FOR SELECT
  USING (
    (status = 'approved' AND is_anonymous = false)
    OR auth.uid() = author_id
    OR public.is_moderator()
  );

DROP POLICY IF EXISTS "rants_delete_own_or_mod" ON public.rants;
CREATE POLICY "rants_delete_own_or_mod"
  ON public.rants
  FOR DELETE
  TO authenticated
  USING (auth.uid() = author_id OR public.is_moderator());

REVOKE INSERT, UPDATE ON public.rants FROM anon, authenticated;
GRANT SELECT ON public.rants TO anon, authenticated;
GRANT DELETE ON public.rants TO authenticated;
GRANT SELECT ON public.rants_public TO anon, authenticated;
GRANT SELECT ON public.court_leaderboard_view TO anon, authenticated;

-- -----------------------------------------------------------------------------
-- 4.3 COMMENTS
-- Everyone can read visible comments (moderators can read all).
-- Insert & delete only for owner AND only if is_active_user().
-- Updates (hiding/removing) go through remove_comment() RPC only.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "comments_select_policy" ON public.comments;
CREATE POLICY "comments_select_policy"
  ON public.comments
  FOR SELECT
  USING (status = 'visible' OR public.is_moderator());

DROP POLICY IF EXISTS "comments_insert_active_owner" ON public.comments;
CREATE POLICY "comments_insert_active_owner"
  ON public.comments
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = author_id
    AND public.is_active_user()
    AND status = 'visible'
  );

DROP POLICY IF EXISTS "comments_delete_active_owner" ON public.comments;
CREATE POLICY "comments_delete_active_owner"
  ON public.comments
  FOR DELETE
  TO authenticated
  USING (
    auth.uid() = author_id
    AND public.is_active_user()
  );

REVOKE UPDATE ON public.comments FROM anon, authenticated;
GRANT SELECT ON public.comments TO anon, authenticated;
GRANT INSERT, DELETE ON public.comments TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.4 REACTIONS
-- Everyone can read reactions; insert/update/delete only for owner + active user.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "reactions_select_all" ON public.reactions;
CREATE POLICY "reactions_select_all"
  ON public.reactions
  FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "reactions_insert_active_owner" ON public.reactions;
CREATE POLICY "reactions_insert_active_owner"
  ON public.reactions
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND public.is_active_user()
  );

DROP POLICY IF EXISTS "reactions_update_active_owner" ON public.reactions;
CREATE POLICY "reactions_update_active_owner"
  ON public.reactions
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id AND public.is_active_user())
  WITH CHECK (auth.uid() = user_id AND public.is_active_user());

DROP POLICY IF EXISTS "reactions_delete_active_owner" ON public.reactions;
CREATE POLICY "reactions_delete_active_owner"
  ON public.reactions
  FOR DELETE
  TO authenticated
  USING (
    auth.uid() = user_id
    AND public.is_active_user()
  );

GRANT SELECT ON public.reactions TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.reactions TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.5 BOOKMARKS
-- Read, insert, delete only for owner (insert/delete require active user).
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "bookmarks_select_own" ON public.bookmarks;
CREATE POLICY "bookmarks_select_own"
  ON public.bookmarks
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "bookmarks_insert_active_owner" ON public.bookmarks;
CREATE POLICY "bookmarks_insert_active_owner"
  ON public.bookmarks
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = user_id
    AND public.is_active_user()
  );

DROP POLICY IF EXISTS "bookmarks_delete_active_owner" ON public.bookmarks;
CREATE POLICY "bookmarks_delete_active_owner"
  ON public.bookmarks
  FOR DELETE
  TO authenticated
  USING (
    auth.uid() = user_id
    AND public.is_active_user()
  );

REVOKE UPDATE ON public.bookmarks FROM anon, authenticated;
GRANT SELECT, INSERT, DELETE ON public.bookmarks TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.6 REPORTS
-- Any active user can insert one report per item (UNIQUE constraint enforces 1).
-- Only moderators and admins can read or update reports.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "reports_insert_active_user" ON public.reports;
CREATE POLICY "reports_insert_active_user"
  ON public.reports
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = reporter_id
    AND public.is_active_user()
    AND status = 'open'
  );

DROP POLICY IF EXISTS "reports_select_mod_only" ON public.reports;
CREATE POLICY "reports_select_mod_only"
  ON public.reports
  FOR SELECT
  TO authenticated
  USING (public.is_moderator());

DROP POLICY IF EXISTS "reports_update_mod_only" ON public.reports;
CREATE POLICY "reports_update_mod_only"
  ON public.reports
  FOR UPDATE
  TO authenticated
  USING (public.is_moderator())
  WITH CHECK (public.is_moderator());

REVOKE DELETE ON public.reports FROM anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public.reports TO authenticated;

-- Helper so a normal user can check if they already reported an item without reading `reports`
CREATE OR REPLACE FUNCTION public.has_user_reported(
  p_target_type text,
  p_target_id uuid
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.reports
    WHERE reporter_id = auth.uid()
      AND target_type = p_target_type
      AND target_id = p_target_id
  );
$$;

-- -----------------------------------------------------------------------------
-- 4.7 MODERATION LOGS
-- Readable by moderators and admins only; written only by SECURITY DEFINER functions.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "moderation_logs_select_mod_only" ON public.moderation_logs;
CREATE POLICY "moderation_logs_select_mod_only"
  ON public.moderation_logs
  FOR SELECT
  TO authenticated
  USING (public.is_moderator());

REVOKE INSERT, UPDATE, DELETE ON public.moderation_logs FROM anon, authenticated;
GRANT SELECT ON public.moderation_logs TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.8 NOTIFICATIONS
-- Users read and update (is_read) only their own; created only by functions/triggers.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "notifications_select_own" ON public.notifications;
CREATE POLICY "notifications_select_own"
  ON public.notifications
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "notifications_update_own" ON public.notifications;
CREATE POLICY "notifications_update_own"
  ON public.notifications
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "notifications_delete_own" ON public.notifications;
CREATE POLICY "notifications_delete_own"
  ON public.notifications
  FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

REVOKE INSERT, UPDATE ON public.notifications FROM anon, authenticated;
GRANT SELECT, DELETE ON public.notifications TO authenticated;
GRANT UPDATE (is_read) ON public.notifications TO authenticated;

-- -----------------------------------------------------------------------------
-- 4.9 GLOSSARY TERMS
-- Read-only for everyone.
-- -----------------------------------------------------------------------------
DROP POLICY IF EXISTS "glossary_terms_select_all" ON public.glossary_terms;
CREATE POLICY "glossary_terms_select_all"
  ON public.glossary_terms
  FOR SELECT
  USING (true);

REVOKE INSERT, UPDATE, DELETE ON public.glossary_terms FROM anon, authenticated;
GRANT SELECT ON public.glossary_terms TO anon, authenticated;

-- =============================================================================
-- 5. AUTOMATIC NOTIFICATION TRIGGERS (REACTIONS, COMMENTS, REPLIES)
-- =============================================================================

-- 5.1 Notify rant author when someone reacts to their rant
CREATE OR REPLACE FUNCTION public.handle_new_reaction_notification()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rant record;
  v_reactor_username text;
BEGIN
  SELECT id, author_id, title INTO v_rant
  FROM public.rants
  WHERE id = NEW.rant_id;

  IF v_rant.id IS NULL OR v_rant.author_id = NEW.user_id THEN
    RETURN NEW;
  END IF;

  SELECT username INTO v_reactor_username
  FROM public.profiles
  WHERE id = NEW.user_id;

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    related_rant_id,
    is_read,
    created_at
  ) VALUES (
    v_rant.author_id,
    'reaction',
    COALESCE(v_reactor_username, 'Someone') || ' reacted to your rant: "' || v_rant.title || '"',
    v_rant.id,
    false,
    now()
  );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_on_reaction ON public.reactions;
CREATE TRIGGER trg_notify_on_reaction
  AFTER INSERT ON public.reactions
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_reaction_notification();

-- 5.2 Notify rant author on comment, or parent comment author on reply
CREATE OR REPLACE FUNCTION public.handle_new_comment_notification()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_rant record;
  v_parent_comment record;
  v_commenter_username text;
  v_snippet text;
BEGIN
  SELECT id, author_id, title INTO v_rant
  FROM public.rants
  WHERE id = NEW.rant_id;

  IF v_rant.id IS NULL THEN
    RETURN NEW;
  END IF;

  SELECT username INTO v_commenter_username
  FROM public.profiles
  WHERE id = NEW.author_id;

  v_snippet := CASE
    WHEN char_length(NEW.body) > 50 THEN left(NEW.body, 50) || '...'
    ELSE NEW.body
  END;

  IF NEW.parent_comment_id IS NOT NULL THEN
    SELECT id, author_id INTO v_parent_comment
    FROM public.comments
    WHERE id = NEW.parent_comment_id;

    IF v_parent_comment.id IS NOT NULL AND v_parent_comment.author_id <> NEW.author_id THEN
      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_parent_comment.author_id,
        'reply',
        COALESCE(v_commenter_username, 'Someone') || ' replied to your comment: "' || v_snippet || '"',
        v_rant.id,
        false,
        now()
      );
    END IF;
  ELSE
    IF v_rant.author_id <> NEW.author_id THEN
      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_rant.author_id,
        'comment',
        COALESCE(v_commenter_username, 'Someone') || ' commented on "' || v_rant.title || '": "' || v_snippet || '"',
        v_rant.id,
        false,
        now()
      );
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_notify_on_comment ON public.comments;
CREATE TRIGGER trg_notify_on_comment
  AFTER INSERT ON public.comments
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_comment_notification();

-- =============================================================================
-- 6. SECURITY DEFINER RPC FUNCTIONS
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 6.1 refresh_my_status()
-- Clears an expired suspension for the caller and returns their current status.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.refresh_my_status()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile public.profiles%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  SELECT * INTO v_profile
  FROM public.profiles
  WHERE id = v_uid;

  IF v_profile.id IS NULL THEN
    RAISE EXCEPTION 'Profile not found.';
  END IF;

  IF v_profile.status = 'suspended'
     AND v_profile.suspended_until IS NOT NULL
     AND v_profile.suspended_until <= now() THEN
    PERFORM set_config('app.bypass_profile_guard', 'true', true);

    UPDATE public.profiles
    SET status = 'active',
        suspended_until = NULL
    WHERE id = v_uid
    RETURNING * INTO v_profile;
  END IF;

  RETURN jsonb_build_object(
    'id', v_profile.id,
    'status', v_profile.status,
    'role', v_profile.role,
    'strikes', v_profile.strikes,
    'suspended_until', v_profile.suspended_until,
    'approved_rant_count', v_profile.approved_rant_count
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.2 create_rant(...)
-- Rejects suspended/banned users, runs pickleball keyword & banned-word checks,
-- applies the < 3 approved rants trust rule, sets flagged_off_topic, inserts
-- the rant, and returns its id, status, and reason.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_rant(
  p_title text,
  p_body text,
  p_mood_tag text,
  p_category text,
  p_intensity int DEFAULT 3,
  p_court_name text DEFAULT NULL,
  p_image_url text DEFAULT NULL,
  p_is_anonymous boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_profile public.profiles%ROWTYPE;
  v_clean_title text;
  v_clean_body text;
  v_combined text;
  v_has_pickleball_kw boolean;
  v_has_banned_kw boolean;
  v_flagged_off_topic boolean := false;
  v_status text;
  v_reason text;
  v_rant_id uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  -- Auto-clear expired suspension if applicable
  PERFORM public.refresh_my_status();

  SELECT * INTO v_profile
  FROM public.profiles
  WHERE id = v_uid;

  IF v_profile.id IS NULL THEN
    RAISE EXCEPTION 'Profile not found.';
  END IF;

  IF v_profile.status = 'banned' THEN
    RAISE EXCEPTION 'Your account has been permanently banned from Picklerant.';
  END IF;

  IF v_profile.status = 'suspended' THEN
    RAISE EXCEPTION 'Your account is currently suspended from posting.';
  END IF;

  v_clean_title := TRIM(COALESCE(p_title, ''));
  v_clean_body := TRIM(COALESCE(p_body, ''));

  IF v_clean_title = '' OR v_clean_body = '' THEN
    RAISE EXCEPTION 'Title and rant body cannot be empty.';
  END IF;

  IF char_length(v_clean_title) > 80 THEN
    RAISE EXCEPTION 'Title cannot exceed 80 characters.';
  END IF;

  IF char_length(v_clean_body) > 1000 THEN
    RAISE EXCEPTION 'Body cannot exceed 1000 characters.';
  END IF;

  v_combined := lower(v_clean_title || ' ' || v_clean_body);

  -- Whole-word match using PostgreSQL POSIX word boundaries (\m and \M)
  v_has_pickleball_kw := v_combined ~* '\m(pickleball|paddle|dink|kitchen|serve|court|rally|erne|banger|volley|lob|net|baseline|third shot|drop|atp|stacking|tournament|dupr|line call|pickle)\M';
  v_has_banned_kw := v_combined ~* '\m(hate|scam|cheat|slur|kill|violence|racist)\M';

  IF NOT v_has_pickleball_kw THEN
    v_flagged_off_topic := true;
    v_status := 'pending';
    v_reason := 'No pickleball keywords detected. Your rant was sent to the moderation queue for off-topic review.';
  ELSIF v_has_banned_kw THEN
    v_flagged_off_topic := true;
    v_status := 'pending';
    v_reason := 'Your rant contains words that require moderator review before appearing on the court feed.';
  ELSIF v_profile.approved_rant_count < 3 AND v_profile.role = 'user' THEN
    v_flagged_off_topic := false;
    v_status := 'pending';
    v_reason := 'New player rule: Your first 3 rants require moderator approval (' || v_profile.approved_rant_count || '/3 approved so far).';
  ELSE
    v_flagged_off_topic := false;
    v_status := 'approved';
    v_reason := 'Your rant is live on the court feed!';
  END IF;

  INSERT INTO public.rants (
    author_id,
    title,
    body,
    mood_tag,
    category,
    intensity,
    court_name,
    image_url,
    is_anonymous,
    status,
    flagged_off_topic,
    created_at,
    updated_at
  ) VALUES (
    v_uid,
    v_clean_title,
    v_clean_body,
    p_mood_tag,
    p_category,
    GREATEST(1, LEAST(5, COALESCE(p_intensity, 3))),
    NULLIF(TRIM(COALESCE(p_court_name, '')), ''),
    NULLIF(TRIM(COALESCE(p_image_url, '')), ''),
    COALESCE(p_is_anonymous, false),
    v_status,
    v_flagged_off_topic,
    now(),
    now()
  )
  RETURNING id INTO v_rant_id;

  -- If held in pending queue, create a system notification for the author
  IF v_status = 'pending' THEN
    INSERT INTO public.notifications (
      user_id,
      type,
      message,
      related_rant_id,
      is_read,
      created_at
    ) VALUES (
      v_uid,
      'system',
      'Your rant "' || v_clean_title || '" is pending moderator review. ' || v_reason,
      v_rant_id,
      false,
      now()
    );
  END IF;

  RETURN jsonb_build_object(
    'id', v_rant_id,
    'status', v_status,
    'is_live', (v_status = 'approved'),
    'flagged_off_topic', v_flagged_off_topic,
    'reason', v_reason
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.3 edit_rant(...)
-- Allows author or moderator/admin to edit a rant (re-running keyword checks).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.edit_rant(
  p_rant_id uuid,
  p_title text,
  p_body text,
  p_mood_tag text,
  p_category text,
  p_intensity int,
  p_court_name text DEFAULT NULL,
  p_image_url text DEFAULT NULL,
  p_is_anonymous boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_existing public.rants%ROWTYPE;
  v_clean_title text;
  v_clean_body text;
  v_combined text;
  v_has_pickleball_kw boolean;
  v_has_banned_kw boolean;
  v_new_status text;
  v_flagged boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required.';
  END IF;

  IF NOT public.is_active_user() THEN
    RAISE EXCEPTION 'Suspended or banned users cannot edit rants.';
  END IF;

  SELECT * INTO v_existing
  FROM public.rants
  WHERE id = p_rant_id;

  IF v_existing.id IS NULL THEN
    RAISE EXCEPTION 'Rant not found.';
  END IF;

  IF v_existing.author_id <> v_uid AND NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Permission denied: you can only edit your own rants.';
  END IF;

  v_clean_title := TRIM(COALESCE(p_title, ''));
  v_clean_body := TRIM(COALESCE(p_body, ''));

  IF v_clean_title = '' OR v_clean_body = '' THEN
    RAISE EXCEPTION 'Title and rant body cannot be empty.';
  END IF;

  IF char_length(v_clean_title) > 80 THEN
    RAISE EXCEPTION 'Title cannot exceed 80 characters.';
  END IF;

  IF char_length(v_clean_body) > 1000 THEN
    RAISE EXCEPTION 'Body cannot exceed 1000 characters.';
  END IF;

  v_combined := lower(v_clean_title || ' ' || v_clean_body);
  v_has_pickleball_kw := v_combined ~* '\m(pickleball|paddle|dink|kitchen|serve|court|rally|erne|banger|volley|lob|net|baseline|third shot|drop|atp|stacking|tournament|dupr|line call|pickle)\M';
  v_has_banned_kw := v_combined ~* '\m(hate|scam|cheat|slur|kill|violence|racist)\M';

  v_flagged := (NOT v_has_pickleball_kw) OR v_has_banned_kw;
  IF v_flagged AND NOT public.is_moderator() THEN
    v_new_status := 'pending';
  ELSE
    v_new_status := v_existing.status;
  END IF;

  UPDATE public.rants
  SET title = v_clean_title,
      body = v_clean_body,
      mood_tag = p_mood_tag,
      category = p_category,
      intensity = GREATEST(1, LEAST(5, COALESCE(p_intensity, v_existing.intensity))),
      court_name = NULLIF(TRIM(COALESCE(p_court_name, '')), ''),
      image_url = NULLIF(TRIM(COALESCE(p_image_url, '')), ''),
      is_anonymous = COALESCE(p_is_anonymous, v_existing.is_anonymous),
      status = v_new_status,
      flagged_off_topic = v_flagged,
      updated_at = now()
  WHERE id = p_rant_id;

  RETURN jsonb_build_object(
    'id', p_rant_id,
    'status', v_new_status,
    'flagged_off_topic', v_flagged
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.4 approve_rant(p_rant_id)
-- Moderator/Admin only: approves rant, increments author's approved_rant_count,
-- resolves open reports, logs action, and notifies author.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.approve_rant(p_rant_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mod_id uuid := auth.uid();
  v_rant public.rants%ROWTYPE;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  SELECT * INTO v_rant
  FROM public.rants
  WHERE id = p_rant_id
  FOR UPDATE;

  IF v_rant.id IS NULL THEN
    RAISE EXCEPTION 'Rant not found.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  -- 1. Approve the rant
  UPDATE public.rants
  SET status = 'approved',
      removal_reason = NULL,
      updated_at = now()
  WHERE id = p_rant_id;

  -- 2. Increment author's approved_rant_count (only if not already approved)
  IF v_rant.status <> 'approved' THEN
    UPDATE public.profiles
    SET approved_rant_count = approved_rant_count + 1
    WHERE id = v_rant.author_id;
  END IF;

  -- 3. Resolve any open reports on this rant
  UPDATE public.reports
  SET status = 'resolved'
  WHERE target_type = 'rant'
    AND target_id = p_rant_id
    AND status = 'open';

  -- 4. Write moderation log
  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_mod_id,
    'approve',
    v_rant.author_id,
    'rant',
    p_rant_id,
    'Approved for court publication',
    now()
  );

  -- 5. Notify author
  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    related_rant_id,
    is_read,
    created_at
  ) VALUES (
    v_rant.author_id,
    'rantApproved',
    'Your rant "' || v_rant.title || '" was approved by court moderators and is now LIVE!',
    p_rant_id,
    false,
    now()
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.5 remove_rant(p_rant_id, p_reason, p_with_strike)
-- Moderator/Admin only: removes rant, resolves reports, applies strike & 3-strike
-- 7-day suspension + strike reset atomically, writes moderation_logs, and notifies.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remove_rant(
  p_rant_id uuid,
  p_reason text,
  p_with_strike boolean DEFAULT true
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mod_id uuid := auth.uid();
  v_rant public.rants%ROWTYPE;
  v_author public.profiles%ROWTYPE;
  v_clean_reason text := COALESCE(NULLIF(TRIM(p_reason), ''), 'Community guideline violation');
  v_new_strikes int;
  v_suspend_until timestamptz;
  v_strike_msg text;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  SELECT * INTO v_rant
  FROM public.rants
  WHERE id = p_rant_id
  FOR UPDATE;

  IF v_rant.id IS NULL THEN
    RAISE EXCEPTION 'Rant not found.';
  END IF;

  SELECT * INTO v_author
  FROM public.profiles
  WHERE id = v_rant.author_id
  FOR UPDATE;

  IF v_author.id IS NULL THEN
    RAISE EXCEPTION 'Author profile not found.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  -- 1. Mark rant removed
  UPDATE public.rants
  SET status = 'removed',
      removal_reason = v_clean_reason,
      updated_at = now()
  WHERE id = p_rant_id;

  -- 2. Resolve open reports on this rant
  UPDATE public.reports
  SET status = 'resolved'
  WHERE target_type = 'rant'
    AND target_id = p_rant_id
    AND status = 'open';

  -- 3. Log rant removal
  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_mod_id,
    'remove',
    v_author.id,
    'rant',
    p_rant_id,
    v_clean_reason,
    now()
  );

  -- 4. Notify author of rant removal
  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    related_rant_id,
    is_read,
    created_at
  ) VALUES (
    v_author.id,
    'rantRemoved',
    'Your rant "' || v_rant.title || '" was removed by court moderators'
      || CASE WHEN p_with_strike THEN ' (1 strike added to your record)' ELSE '' END
      || '. Reason: ' || v_clean_reason,
    p_rant_id,
    false,
    now()
  );

  -- 5. Apply strike and 3-strike suspension rules
  IF COALESCE(p_with_strike, false) THEN
    v_new_strikes := v_author.strikes + 1;

    IF v_new_strikes >= 3 THEN
      v_suspend_until := now() + interval '7 days';

      UPDATE public.profiles
      SET status = 'suspended',
          suspended_until = v_suspend_until,
          strikes = 0
      WHERE id = v_author.id;

      INSERT INTO public.moderation_logs (
        moderator_id,
        action,
        target_user_id,
        target_type,
        target_id,
        reason,
        created_at
      ) VALUES (
        v_mod_id,
        'suspend',
        v_author.id,
        'user',
        v_author.id,
        'Received 3rd strike (' || v_clean_reason || '): automatic 7-day court suspension.',
        now()
      );

      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_author.id,
        'suspension',
        'Account suspended for 7 days until ' || to_char(v_suspend_until AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI UTC')
          || '. You may read rants but cannot post or comment (3 strikes reached: ' || v_clean_reason || ').',
        p_rant_id,
        false,
        now()
      );
    ELSE
      UPDATE public.profiles
      SET strikes = v_new_strikes
      WHERE id = v_author.id;

      INSERT INTO public.moderation_logs (
        moderator_id,
        action,
        target_user_id,
        target_type,
        target_id,
        reason,
        created_at
      ) VALUES (
        v_mod_id,
        'strike',
        v_author.id,
        'user',
        v_author.id,
        'Strike ' || v_new_strikes || ': ' || v_clean_reason,
        now()
      );

      IF v_new_strikes = 1 THEN
        v_strike_msg := 'Court warning: You have received your 1st strike (' || v_clean_reason || '). Please adhere to pickleball guidelines.';
      ELSE
        v_strike_msg := 'FINAL WARNING: You have received strike 2 (' || v_clean_reason || '). A 3rd strike will result in a 7-day court suspension!';
      END IF;

      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_author.id,
        'strike',
        v_strike_msg,
        p_rant_id,
        false,
        now()
      );
    END IF;
  END IF;
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.6 remove_comment(p_comment_id, p_reason, p_with_strike)
-- Moderator/Admin only: marks comment removed, resolves reports, applies optional strike.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.remove_comment(
  p_comment_id uuid,
  p_reason text,
  p_with_strike boolean DEFAULT false
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mod_id uuid := auth.uid();
  v_comment public.comments%ROWTYPE;
  v_author public.profiles%ROWTYPE;
  v_clean_reason text := COALESCE(NULLIF(TRIM(p_reason), ''), 'Comment violation');
  v_new_strikes int;
  v_suspend_until timestamptz;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  SELECT * INTO v_comment
  FROM public.comments
  WHERE id = p_comment_id
  FOR UPDATE;

  IF v_comment.id IS NULL THEN
    RAISE EXCEPTION 'Comment not found.';
  END IF;

  SELECT * INTO v_author
  FROM public.profiles
  WHERE id = v_comment.author_id
  FOR UPDATE;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.comments
  SET status = 'removed'
  WHERE id = p_comment_id;

  UPDATE public.reports
  SET status = 'resolved'
  WHERE target_type = 'comment'
    AND target_id = p_comment_id
    AND status = 'open';

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_mod_id,
    'remove_comment',
    v_comment.author_id,
    'comment',
    p_comment_id,
    v_clean_reason,
    now()
  );

  IF COALESCE(p_with_strike, false) AND v_author.id IS NOT NULL THEN
    v_new_strikes := v_author.strikes + 1;

    IF v_new_strikes >= 3 THEN
      v_suspend_until := now() + interval '7 days';

      UPDATE public.profiles
      SET status = 'suspended',
          suspended_until = v_suspend_until,
          strikes = 0
      WHERE id = v_author.id;

      INSERT INTO public.moderation_logs (
        moderator_id,
        action,
        target_user_id,
        target_type,
        target_id,
        reason,
        created_at
      ) VALUES (
        v_mod_id,
        'suspend',
        v_author.id,
        'user',
        v_author.id,
        'Received 3rd strike (' || v_clean_reason || '): automatic 7-day court suspension.',
        now()
      );

      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_author.id,
        'suspension',
        'Account suspended for 7 days (3 strikes reached: ' || v_clean_reason || ').',
        v_comment.rant_id,
        false,
        now()
      );
    ELSE
      UPDATE public.profiles
      SET strikes = v_new_strikes
      WHERE id = v_author.id;

      INSERT INTO public.moderation_logs (
        moderator_id,
        action,
        target_user_id,
        target_type,
        target_id,
        reason,
        created_at
      ) VALUES (
        v_mod_id,
        'strike',
        v_author.id,
        'user',
        v_author.id,
        'Strike ' || v_new_strikes || ' (comment): ' || v_clean_reason,
        now()
      );

      INSERT INTO public.notifications (
        user_id,
        type,
        message,
        related_rant_id,
        is_read,
        created_at
      ) VALUES (
        v_author.id,
        'strike',
        'Strike ' || v_new_strikes || ' issued for comment removal: ' || v_clean_reason,
        v_comment.rant_id,
        false,
        now()
      );
    END IF;
  ELSE
    INSERT INTO public.notifications (
      user_id,
      type,
      message,
      related_rant_id,
      is_read,
      created_at
    ) VALUES (
      v_comment.author_id,
      'warning',
      'Your comment was removed by court moderators: ' || v_clean_reason,
      v_comment.rant_id,
      false,
      now()
    );
  END IF;
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.7 warn_user(p_target_user_id, p_reason, p_target_type, p_target_id)
-- Moderator/Admin only: sends official warning and logs it.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.warn_user(
  p_target_user_id uuid,
  p_reason text,
  p_target_type text DEFAULT 'user',
  p_target_id uuid DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mod_id uuid := auth.uid();
  v_clean_reason text := COALESCE(NULLIF(TRIM(p_reason), ''), 'Official court warning');
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_mod_id,
    'warn',
    p_target_user_id,
    p_target_type,
    p_target_id,
    v_clean_reason,
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    related_rant_id,
    is_read,
    created_at
  ) VALUES (
    p_target_user_id,
    'warning',
    'Court warning from moderators: ' || v_clean_reason,
    CASE WHEN p_target_type = 'rant' THEN p_target_id ELSE NULL END,
    false,
    now()
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.8 dismiss_reports(p_target_type, p_target_id, p_reason)
-- Moderator/Admin only: marks open reports on target as dismissed and logs action.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.dismiss_reports(
  p_target_type text,
  p_target_id uuid,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mod_id uuid := auth.uid();
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  UPDATE public.reports
  SET status = 'dismissed'
  WHERE target_type = p_target_type
    AND target_id = p_target_id
    AND status = 'open';

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_mod_id,
    'dismiss_reports',
    v_mod_id,
    p_target_type,
    p_target_id,
    COALESCE(NULLIF(TRIM(p_reason), ''), 'Reports dismissed as non-violating.'),
    now()
  );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6.9 ADMIN RPC FUNCTIONS (Admin only; cannot demote, suspend, or ban self)
-- -----------------------------------------------------------------------------

-- admin_set_role
CREATE OR REPLACE FUNCTION public.admin_set_role(
  p_user_id uuid,
  p_new_role text,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: administrator role required.';
  END IF;

  IF p_new_role NOT IN ('user', 'moderator', 'admin') THEN
    RAISE EXCEPTION 'Invalid role: %', p_new_role;
  END IF;

  IF v_admin_id = p_user_id AND p_new_role <> 'admin' THEN
    RAISE EXCEPTION 'Admins cannot demote their own account.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.profiles
  SET role = p_new_role
  WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_admin_id,
    'change_role',
    p_user_id,
    'user',
    p_user_id,
    COALESCE(NULLIF(TRIM(p_reason), ''), 'Role updated to ' || upper(p_new_role) || ' by court admin'),
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    is_read,
    created_at
  ) VALUES (
    p_user_id,
    'system',
    'Your Picklerant court role has been updated to ' || upper(p_new_role) || '.'
      || CASE WHEN p_reason IS NOT NULL AND TRIM(p_reason) <> '' THEN ' Reason: ' || TRIM(p_reason) ELSE '' END,
    false,
    now()
  );
END;
$$;

-- admin_suspend
CREATE OR REPLACE FUNCTION public.admin_suspend(
  p_user_id uuid,
  p_days int,
  p_reason text DEFAULT 'Suspended by administrator'
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_until timestamptz;
  v_clean_reason text := COALESCE(NULLIF(TRIM(p_reason), ''), 'Suspended by administrator');
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: administrator role required.';
  END IF;

  IF v_admin_id = p_user_id THEN
    RAISE EXCEPTION 'Admins cannot suspend their own account.';
  END IF;

  IF COALESCE(p_days, 0) <= 0 THEN
    RAISE EXCEPTION 'Suspension duration must be at least 1 day.';
  END IF;

  v_until := now() + make_interval(days => p_days);

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.profiles
  SET status = 'suspended',
      suspended_until = v_until
  WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_admin_id,
    'suspend',
    p_user_id,
    'user',
    p_user_id,
    'Admin suspension (' || p_days || ' days): ' || v_clean_reason,
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    is_read,
    created_at
  ) VALUES (
    p_user_id,
    'suspension',
    'Account suspended until ' || to_char(v_until AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI UTC')
      || '. You may read rants but cannot post or comment (' || v_clean_reason || ').',
    false,
    now()
  );
END;
$$;

-- admin_unsuspend
CREATE OR REPLACE FUNCTION public.admin_unsuspend(
  p_user_id uuid,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: administrator role required.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.profiles
  SET status = 'active',
      suspended_until = NULL,
      strikes = 0
  WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_admin_id,
    'unsuspend',
    p_user_id,
    'user',
    p_user_id,
    COALESCE(NULLIF(TRIM(p_reason), ''), 'Court suspension lifted by administrator'),
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    is_read,
    created_at
  ) VALUES (
    p_user_id,
    'system',
    'Your court suspension has been lifted by an administrator! Welcome back to the court.'
      || CASE WHEN p_reason IS NOT NULL AND TRIM(p_reason) <> '' THEN ' Note: ' || TRIM(p_reason) ELSE '' END,
    false,
    now()
  );
END;
$$;

-- admin_ban
CREATE OR REPLACE FUNCTION public.admin_ban(
  p_user_id uuid,
  p_reason text DEFAULT 'Banned by administrator'
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
  v_clean_reason text := COALESCE(NULLIF(TRIM(p_reason), ''), 'Banned by administrator');
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: administrator role required.';
  END IF;

  IF v_admin_id = p_user_id THEN
    RAISE EXCEPTION 'Admins cannot ban their own account.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.profiles
  SET status = 'banned',
      suspended_until = NULL
  WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_admin_id,
    'ban',
    p_user_id,
    'user',
    p_user_id,
    v_clean_reason,
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    is_read,
    created_at
  ) VALUES (
    p_user_id,
    'system',
    'Your account has been permanently banned from Picklerant for community violations. Reason: ' || v_clean_reason,
    false,
    now()
  );
END;
$$;

-- admin_unban
CREATE OR REPLACE FUNCTION public.admin_unban(
  p_user_id uuid,
  p_reason text DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin_id uuid := auth.uid();
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: administrator role required.';
  END IF;

  PERFORM set_config('app.bypass_profile_guard', 'true', true);

  UPDATE public.profiles
  SET status = 'active',
      suspended_until = NULL,
      strikes = 0
  WHERE id = p_user_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Target user not found.';
  END IF;

  INSERT INTO public.moderation_logs (
    moderator_id,
    action,
    target_user_id,
    target_type,
    target_id,
    reason,
    created_at
  ) VALUES (
    v_admin_id,
    'unsuspend',
    p_user_id,
    'user',
    p_user_id,
    COALESCE(NULLIF(TRIM(p_reason), ''), 'Account unbanned by administrator'),
    now()
  );

  INSERT INTO public.notifications (
    user_id,
    type,
    message,
    is_read,
    created_at
  ) VALUES (
    p_user_id,
    'system',
    'Your account ban has been lifted by an administrator.'
      || CASE WHEN p_reason IS NOT NULL AND TRIM(p_reason) <> '' THEN ' Note: ' || TRIM(p_reason) ELSE '' END,
    false,
    now()
  );
END;
$$;

-- =============================================================================
-- 7. ADDITIONAL MODERATOR HELPER RPCs (FOR MODERATION DASHBOARD & QUEUES)
-- =============================================================================

-- 7.1 get_moderation_dashboard_counts()
CREATE OR REPLACE FUNCTION public.get_moderation_dashboard_counts()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pending int;
  v_open_reports int;
  v_actions_week int;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

  SELECT COUNT(*)::int INTO v_pending
  FROM public.rants
  WHERE status = 'pending';

  SELECT COUNT(*)::int INTO v_open_reports
  FROM public.reports
  WHERE status = 'open';

  SELECT COUNT(*)::int INTO v_actions_week
  FROM public.moderation_logs
  WHERE created_at >= now() - interval '7 days';

  RETURN jsonb_build_object(
    'pending_count', v_pending,
    'open_reports_count', v_open_reports,
    'actions_this_week_count', v_actions_week
  );
END;
$$;

-- 7.2 Harden moderation stats functions so only moderators/admins can call them
CREATE OR REPLACE FUNCTION public.get_moderation_stats(
  p_days int DEFAULT 7,
  p_top_limit int DEFAULT 5
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_by_mood jsonb;
  v_by_category jsonb;
  v_reports_per_day jsonb;
  v_top_users jsonb;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: moderator or admin role required.';
  END IF;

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

-- 7.3 Check username availability (callable by anon before signup)
CREATE OR REPLACE FUNCTION public.is_username_available(p_username text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT NOT EXISTS (
    SELECT 1
    FROM public.profiles
    WHERE lower(username) = lower(trim(p_username))
  );
$$;

GRANT EXECUTE ON FUNCTION public.is_username_available(text) TO anon, authenticated;

