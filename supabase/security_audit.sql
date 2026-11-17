-- ============================================================================
-- PICKLERANT — PHASE M8: SECURITY AUDIT & VERIFICATION QUERIES
-- File: supabase/security_audit.sql
--
-- How to run:
--   Paste this entire script into the Supabase SQL Editor and click "Run".
--   All tests only perform read queries or unauthorized write attempts that
--   are rejected and rolled back by PostgreSQL subtransactions.
--   When all 6 security checks (a)–(f) pass, the Results tab displays a
--   6-row table showing every check with status = 'PASSED'.
-- ============================================================================

DROP TABLE IF EXISTS pg_temp._security_audit_results;
CREATE TEMP TABLE _security_audit_results (
  check_id    TEXT PRIMARY KEY,
  requirement TEXT NOT NULL,
  status      TEXT NOT NULL,
  details     TEXT NOT NULL
);

GRANT SELECT, INSERT ON TABLE _security_audit_results TO authenticated, anon;

DO $$
DECLARE
  v_normal_user_id    UUID;
  v_other_user_id     UUID;
  v_suspended_user_id UUID;
  v_mod_user_id       UUID;
  v_admin_user_id     UUID;
  v_pending_rant_id   UUID;
  v_removed_rant_id   UUID;
  v_anon_rant_id      UUID;
  v_approved_rant_id  UUID;
  v_count             INTEGER;
  v_author_id         UUID;
  v_author_username   TEXT;
  v_caught            BOOLEAN;
BEGIN
  -- --------------------------------------------------------------------------
  -- Lookup seeded users by role/status
  -- --------------------------------------------------------------------------
  SELECT id INTO v_admin_user_id     FROM public.profiles WHERE username = 'pickle_czar' LIMIT 1;
  SELECT id INTO v_mod_user_id       FROM public.profiles WHERE username = 'court_judge' LIMIT 1;
  SELECT id INTO v_normal_user_id    FROM public.profiles WHERE username = 'dink_master' LIMIT 1;
  SELECT id INTO v_other_user_id     FROM public.profiles WHERE username = 'banger_bill' LIMIT 1;
  SELECT id INTO v_suspended_user_id FROM public.profiles WHERE username = 'salty_sam'   LIMIT 1;

  IF v_admin_user_id IS NULL OR v_mod_user_id IS NULL OR v_normal_user_id IS NULL THEN
    RAISE EXCEPTION 'Seed data not found. Please run `node tools/seed.js` before running security_audit.sql.';
  END IF;

  -- Lookup sample rants from seed data
  SELECT id INTO v_pending_rant_id  FROM public.rants WHERE status = 'pending'  AND author_id <> v_normal_user_id LIMIT 1;
  SELECT id INTO v_removed_rant_id  FROM public.rants WHERE status = 'removed'  AND author_id <> v_normal_user_id LIMIT 1;
  SELECT id INTO v_anon_rant_id     FROM public.rants WHERE status = 'approved' AND is_anonymous = TRUE AND author_id <> v_normal_user_id LIMIT 1;
  SELECT id INTO v_approved_rant_id FROM public.rants WHERE status = 'approved' AND is_anonymous = FALSE LIMIT 1;

  -- ==========================================================================
  -- Simulate authenticated role for RLS & trigger checks
  -- ==========================================================================
  PERFORM set_config('role', 'authenticated', true);

  -- ==========================================================================
  -- CHECK (a): A normal user CANNOT change their role, strikes, or status
  -- ==========================================================================
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_normal_user_id, 'role', 'authenticated')::text, true);

  -- (a.1) Attempt to escalate role to admin
  v_caught := FALSE;
  BEGIN
    UPDATE public.profiles SET role = 'admin' WHERE id = v_normal_user_id;
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (a.1): Normal user was able to change their role!';
  END IF;

  -- (a.2) Attempt to modify strikes
  v_caught := FALSE;
  BEGIN
    UPDATE public.profiles SET strikes = 99 WHERE id = v_normal_user_id;
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (a.2): Normal user was able to change their strikes!';
  END IF;

  -- (a.3) Attempt to change status
  v_caught := FALSE;
  BEGIN
    UPDATE public.profiles SET status = 'banned' WHERE id = v_normal_user_id;
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (a.3): Normal user was able to change their status!';
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(a)',
    'Normal user cannot change their role, strikes, or status',
    'PASSED',
    'Blocked by trg_protect_profile_sensitive_columns on public.profiles'
  );

  -- ==========================================================================
  -- CHECK (b): A normal user CANNOT read pending or removed rants by others
  -- ==========================================================================
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_normal_user_id, 'role', 'authenticated')::text, true);

  SELECT COUNT(*) INTO v_count
  FROM public.rants
  WHERE author_id <> v_normal_user_id
    AND status IN ('pending', 'removed');

  IF v_count > 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (b): Normal user was able to read % pending/removed rants by other users!', v_count;
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(b)',
    'Normal user cannot read pending or removed rants by other people',
    'PASSED',
    '0 pending/removed rants by other users visible to normal user'
  );

  -- ==========================================================================
  -- CHECK (c): A suspended user CANNOT post, comment, or react
  -- ==========================================================================
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_suspended_user_id, 'role', 'authenticated')::text, true);

  -- (c.1) Suspended user calling create_rant RPC
  v_caught := FALSE;
  BEGIN
    PERFORM public.create_rant(
      'Suspended Rant Attempt',
      'Trying to post a pickleball dink rant while suspended.',
      'salty',
      'lineDisputes',
      3,
      'Memorial Park Courts',
      NULL,
      FALSE
    );
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (c.1): Suspended user was able to create a rant!';
  END IF;

  -- (c.2) Suspended user inserting a comment directly
  v_caught := FALSE;
  BEGIN
    INSERT INTO public.comments (rant_id, author_id, body)
    VALUES (v_approved_rant_id, v_suspended_user_id, 'Suspended comment attempt');
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (c.2): Suspended user was able to insert a comment!';
  END IF;

  -- (c.3) Suspended user inserting a reaction directly
  v_caught := FALSE;
  BEGIN
    INSERT INTO public.reactions (rant_id, user_id, type)
    VALUES (v_approved_rant_id, v_suspended_user_id, 'picklePower');
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (c.3): Suspended user was able to insert a reaction!';
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(c)',
    'Suspended user cannot post, comment, or react',
    'PASSED',
    'create_rant RPC, comments INSERT, and reactions INSERT all rejected for suspended user'
  );

  -- ==========================================================================
  -- CHECK (d): Anonymous authors are hidden from normal users
  -- ==========================================================================
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_normal_user_id, 'role', 'authenticated')::text, true);

  -- (d.1) Direct SELECT on base public.rants table for another user's anonymous rant returns 0 rows
  SELECT COUNT(*) INTO v_count
  FROM public.rants
  WHERE id = v_anon_rant_id;

  IF v_count > 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (d.1): Base public.rants table leaked an anonymous rant row to a normal user!';
  END IF;

  -- (d.2) SELECT via public.rants_public view masks author_id = NULL and author_username = 'Anonymous Dinker'
  SELECT author_id, author_username
    INTO v_author_id, v_author_username
  FROM public.rants_public
  WHERE id = v_anon_rant_id;

  IF v_author_id IS NOT NULL OR v_author_username NOT IN ('Anonymous Dink', 'Anonymous Dinker') THEN
    RAISE EXCEPTION 'AUDIT FAILED (d.2): rants_public view leaked author_id (%) or author_username (%)!', v_author_id, v_author_username;
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(d)',
    'Anonymous authors are hidden from normal users',
    'PASSED',
    format('Base rants row hidden; rants_public returned author_id = NULL, author_username = %L', v_author_username)
  );

  -- ==========================================================================
  -- CHECK (e): Only admins can call the admin_* functions
  -- ==========================================================================
  -- Test as normal user
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_normal_user_id, 'role', 'authenticated')::text, true);

  v_caught := FALSE;
  BEGIN
    PERFORM public.admin_set_role(v_other_user_id, 'moderator', 'Unauthorized attempt');
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (e.1): Normal user was able to call admin_set_role!';
  END IF;

  -- Test as moderator (not admin)
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_mod_user_id, 'role', 'authenticated')::text, true);

  v_caught := FALSE;
  BEGIN
    PERFORM public.admin_ban(v_other_user_id, 'Moderator attempting admin_ban');
  EXCEPTION WHEN OTHERS THEN
    v_caught := TRUE;
  END;
  IF NOT v_caught THEN
    RAISE EXCEPTION 'AUDIT FAILED (e.2): Moderator was able to call admin_ban!';
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(e)',
    'Only admins can call the admin_* functions',
    'PASSED',
    'Both normal user and moderator blocked from calling admin_set_role / admin_ban'
  );

  -- ==========================================================================
  -- CHECK (f): Only moderators and admins can read reports and moderation_logs
  -- ==========================================================================
  -- Test as normal user
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_normal_user_id, 'role', 'authenticated')::text, true);

  SELECT COUNT(*) INTO v_count FROM public.reports;
  IF v_count > 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (f.1): Normal user was able to read % rows from public.reports!', v_count;
  END IF;

  SELECT COUNT(*) INTO v_count FROM public.moderation_logs;
  IF v_count > 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (f.2): Normal user was able to read % rows from public.moderation_logs!', v_count;
  END IF;

  -- Test as moderator (should see seeded reports and logs)
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_mod_user_id, 'role', 'authenticated')::text, true);

  SELECT COUNT(*) INTO v_count FROM public.reports;
  IF v_count = 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (f.3): Moderator could not read public.reports!';
  END IF;

  SELECT COUNT(*) INTO v_count FROM public.moderation_logs;
  IF v_count = 0 THEN
    RAISE EXCEPTION 'AUDIT FAILED (f.4): Moderator could not read public.moderation_logs!';
  END IF;

  INSERT INTO _security_audit_results VALUES (
    '(f)',
    'Only moderators and admins can read reports and moderation_logs',
    'PASSED',
    'Normal user read 0 rows; moderator read seeded reports and moderation_logs'
  );

  -- Reset role back to postgres
  PERFORM set_config('role', 'postgres', true);
END;
$$;

SELECT check_id, requirement, status, details
FROM _security_audit_results
ORDER BY check_id;
