-- ============================================================================
-- Storage Bucket and Policies for Post Media
-- ============================================================================
-- This migration creates:
-- - post-media bucket for storing uploaded images/videos
-- - Storage policies allowing authenticated users to upload/update/delete
-- - Public read access for media URLs to work in the app
-- ============================================================================

-- Create post-media bucket if it doesn't exist
INSERT INTO storage.buckets (id, name, public)
VALUES ('post-media', 'post-media', true)
ON CONFLICT (id) DO UPDATE
SET public = true;

-- ============================================================================
-- Storage Policies for post-media bucket
-- ============================================================================

-- Policy: Authenticated users can upload files
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Authenticated users can upload post media'
    ) THEN
        CREATE POLICY "Authenticated users can upload post media"
        ON storage.objects FOR INSERT
        TO authenticated
        WITH CHECK (
            bucket_id = 'post-media'
            AND auth.uid()::text = (storage.foldername(name))[1]
        );
    END IF;
END $$;

-- Policy: Users can update their own files
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Users can update own post media'
    ) THEN
        CREATE POLICY "Users can update own post media"
        ON storage.objects FOR UPDATE
        TO authenticated
        USING (
            bucket_id = 'post-media'
            AND auth.uid()::text = (storage.foldername(name))[1]
        );
    END IF;
END $$;

-- Policy: Users can delete their own files
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Users can delete own post media'
    ) THEN
        CREATE POLICY "Users can delete own post media"
        ON storage.objects FOR DELETE
        TO authenticated
        USING (
            bucket_id = 'post-media'
            AND auth.uid()::text = (storage.foldername(name))[1]
        );
    END IF;
END $$;

-- Policy: Public read access for all files in post-media
-- This allows the app to display images without authentication headers
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_policies 
        WHERE schemaname = 'storage' 
        AND tablename = 'objects' 
        AND policyname = 'Public read access for post media'
    ) THEN
        CREATE POLICY "Public read access for post media"
        ON storage.objects FOR SELECT
        TO public
        USING (bucket_id = 'post-media');
    END IF;
END $$;

-- ============================================================================
-- Helper Function: Get Storage URL for Post Media
-- ============================================================================

CREATE OR REPLACE FUNCTION get_post_media_url(file_path TEXT)
RETURNS TEXT
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_base_url TEXT;
BEGIN
    -- Get the Supabase project URL from settings
    SELECT setting INTO v_base_url 
    FROM pg_settings 
    WHERE name = 'supabase.project_url';
    
    -- Fallback if not found (for local development)
    IF v_base_url IS NULL THEN
        v_base_url := 'http://localhost:54321';
    END IF;
    
    RETURN v_base_url || '/storage/v1/object/public/post-media/' || file_path;
END;
$$;

COMMENT ON FUNCTION get_post_media_url IS 
    'Generates the full public URL for a file in the post-media bucket. Usage: SELECT get_post_media_url(''user-id/image.jpg'')';

GRANT EXECUTE ON FUNCTION get_post_media_url TO authenticated;

-- ============================================================================
-- Storage Organization Guidelines
-- ============================================================================
-- post-media bucket organization:
--   Structure: post-media/{user_id}/{filename}
--   Example: post-media/550e8400-e29b-41d4-a716-446655440000/photo-2025-10-06.jpg
--   Policies ensure users can only write to their own folder
--   All files are publicly readable via URL
--   Supported formats: .jpg, .jpeg, .png, .gif, .mp4, .mov, .webp
--   Max file size: 50MB (configure in Supabase dashboard if needed)
-- ============================================================================

