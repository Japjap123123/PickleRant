-- =============================================================================
-- PICKLERANT - PHASE M5: SUPABASE STORAGE BUCKETS & RLS POLICIES
-- =============================================================================
-- Run this entire script in the Supabase SQL Editor.
-- Creates public buckets `avatars` and `rant-images` with size/MIME limits
-- and folder-scoped RLS policies on `storage.objects`.
-- =============================================================================

-- =============================================================================
-- 1. CREATE STORAGE BUCKETS (`avatars` and `rant-images`)
-- =============================================================================
-- Both buckets are public for reading, capped at 5 MB per file, and restricted
-- to standard image MIME types.

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'avatars',
  'avatars',
  true,
  5242880, -- 5 MB
  ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO UPDATE
SET public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'rant-images',
  'rant-images',
  true,
  5242880, -- 5 MB
  ARRAY['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif']
)
ON CONFLICT (id) DO UPDATE
SET public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;

-- =============================================================================
-- 2. STORAGE.OBJECTS RLS POLICIES
-- =============================================================================

-- 2.1 Public Read: Anyone can view images in `avatars` and `rant-images`
DROP POLICY IF EXISTS "storage_public_read_avatars_and_rants" ON storage.objects;
CREATE POLICY "storage_public_read_avatars_and_rants"
  ON storage.objects
  FOR SELECT
  USING (bucket_id IN ('avatars', 'rant-images'));

-- 2.2 Upload (INSERT): Signed-in active users can upload ONLY into `<their_user_id>/...`
DROP POLICY IF EXISTS "storage_active_user_insert_own_folder" ON storage.objects;
CREATE POLICY "storage_active_user_insert_own_folder"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id IN ('avatars', 'rant-images')
    AND public.is_active_user()
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- 2.3 Update (UPDATE): Signed-in active users can update ONLY files in `<their_user_id>/...`
DROP POLICY IF EXISTS "storage_active_user_update_own_folder" ON storage.objects;
CREATE POLICY "storage_active_user_update_own_folder"
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id IN ('avatars', 'rant-images')
    AND public.is_active_user()
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id IN ('avatars', 'rant-images')
    AND public.is_active_user()
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- 2.4 Delete (DELETE): Signed-in users can delete ONLY files in `<their_user_id>/...`
DROP POLICY IF EXISTS "storage_user_delete_own_folder" ON storage.objects;
CREATE POLICY "storage_user_delete_own_folder"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id IN ('avatars', 'rant-images')
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
