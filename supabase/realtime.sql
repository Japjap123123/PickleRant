-- =============================================================================
-- PICKLERANT - PHASE M6: SUPABASE REALTIME CONFIGURATION
-- =============================================================================
-- Run this entire script in the Supabase SQL Editor.
-- Enables Realtime Postgres Changes for `public.notifications` and `public.rants`.
-- =============================================================================

-- Ensure full row payloads on UPDATE/DELETE
ALTER TABLE public.notifications REPLICA IDENTITY FULL;
ALTER TABLE public.rants REPLICA IDENTITY FULL;

-- Add `public.notifications` and `public.rants` to `supabase_realtime` publication
-- (Idempotent DO block so running more than once never fails)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'notifications'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'rants'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.rants;
  END IF;
END $$;
