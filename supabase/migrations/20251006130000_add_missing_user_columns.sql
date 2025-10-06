-- ============================================================================
-- Add Missing Columns to Users and Circle Memberships
-- ============================================================================
-- This migration adds columns expected by the Swift iOS app:
-- - email and avatar_url to users (Contact model)
-- - added_by to circle_memberships (CircleMembership model)
-- ============================================================================

-- Add email column to users table if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'users' AND column_name = 'email'
    ) THEN
        ALTER TABLE users ADD COLUMN email TEXT;
        CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);
        COMMENT ON COLUMN users.email IS 'User email address from Supabase Auth';
    END IF;
END $$;

-- Add avatar_url column to users table if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'users' AND column_name = 'avatar_url'
    ) THEN
        ALTER TABLE users ADD COLUMN avatar_url TEXT;
        COMMENT ON COLUMN users.avatar_url IS 'URL to user profile avatar image';
    END IF;
END $$;

-- Add added_by column to circle_memberships if it doesn't exist
DO $$ 
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'circle_memberships' AND column_name = 'added_by'
    ) THEN
        ALTER TABLE circle_memberships ADD COLUMN added_by UUID REFERENCES users(id) ON DELETE SET NULL;
        CREATE INDEX IF NOT EXISTS idx_circle_memberships_added_by ON circle_memberships(added_by);
        COMMENT ON COLUMN circle_memberships.added_by IS 'User who added this member to the circle';
    END IF;
END $$;

-- ============================================================================
-- Update RLS policy to allow users to read their own email
-- ============================================================================
-- The existing "Users can view all users" policy already allows SELECT,
-- so no changes needed. Email is visible to all authenticated users for
-- contact discovery, matching the Swift Contact model expectations.

COMMENT ON TABLE users IS 'Core users table with profile information from Supabase Auth';

