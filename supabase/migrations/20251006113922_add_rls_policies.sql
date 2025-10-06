-- ============================================================================
-- Additional RLS Policies for Social Media App
-- ============================================================================
-- This migration adds refined RLS policies based on app requirements
-- Note: Some policies may already exist from previous migration

-- ============================================================================
-- USERS TABLE POLICIES
-- ============================================================================

-- Drop existing policies if they exist to avoid conflicts
DO $$ 
BEGIN
    DROP POLICY IF EXISTS "Users can read their own profile" ON users;
    DROP POLICY IF EXISTS "Users can update their own profile" ON users;
    DROP POLICY IF EXISTS "Users can view all users" ON users;
EXCEPTION
    WHEN undefined_object THEN NULL;
END $$;

-- Users can read their own profile
CREATE POLICY "Users can read their own profile"
    ON users FOR SELECT
    USING (auth.uid() = id);

-- Users can read other users (for discovery, adding to circles)
CREATE POLICY "Users can discover other users"
    ON users FOR SELECT
    USING (true);

-- Users can update only their own profile
CREATE POLICY "Users can update their own profile"
    ON users FOR UPDATE
    USING (auth.uid() = id)
    WITH CHECK (auth.uid() = id);

-- ============================================================================
-- CIRCLES TABLE POLICIES
-- ============================================================================

DO $$ 
BEGIN
    DROP POLICY IF EXISTS "Users can view circles they are members of" ON circles;
    DROP POLICY IF EXISTS "Users can create their own circles" ON circles;
    DROP POLICY IF EXISTS "Circle owners can update circles" ON circles;
    DROP POLICY IF EXISTS "Circle owners can delete circles" ON circles;
EXCEPTION
    WHEN undefined_object THEN NULL;
END $$;

-- Users can see circles they're a member of (or own)
CREATE POLICY "Users can view circles they are members of"
    ON circles FOR SELECT
    USING (
        auth.uid() = owner_id 
        OR EXISTS (
            SELECT 1 FROM circle_memberships
            WHERE circle_memberships.circle_id = circles.id
            AND circle_memberships.user_id = auth.uid()
        )
    );

-- Users can create circles (they become the owner)
CREATE POLICY "Users can create their own circles"
    ON circles FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

-- Only circle owners can update their circles
CREATE POLICY "Circle owners can update circles"
    ON circles FOR UPDATE
    USING (auth.uid() = owner_id)
    WITH CHECK (auth.uid() = owner_id);

-- Only circle owners can delete their circles
CREATE POLICY "Circle owners can delete circles"
    ON circles FOR DELETE
    USING (auth.uid() = owner_id);

-- ============================================================================
-- CIRCLE_MEMBERSHIPS TABLE POLICIES
-- ============================================================================

DO $$ 
BEGIN
    DROP POLICY IF EXISTS "Users can view memberships in their circles" ON circle_memberships;
    DROP POLICY IF EXISTS "Circle owners can add members" ON circle_memberships;
    DROP POLICY IF EXISTS "Circle owners can remove members" ON circle_memberships;
    DROP POLICY IF EXISTS "Users can leave circles" ON circle_memberships;
EXCEPTION
    WHEN undefined_object THEN NULL;
END $$;

-- Users can see memberships for circles they're in or own
CREATE POLICY "Users can view memberships in their circles"
    ON circle_memberships FOR SELECT
    USING (
        -- User is the member
        auth.uid() = user_id
        OR 
        -- User owns the circle
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_memberships.circle_id
            AND circles.owner_id = auth.uid()
        )
        OR
        -- User is a member of the circle
        EXISTS (
            SELECT 1 FROM circle_memberships cm
            WHERE cm.circle_id = circle_memberships.circle_id
            AND cm.user_id = auth.uid()
        )
    );

-- Circle owners can add members to their circles
CREATE POLICY "Circle owners can add members"
    ON circle_memberships FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_id
            AND circles.owner_id = auth.uid()
        )
    );

-- Circle owners can remove members from their circles
CREATE POLICY "Circle owners can remove members"
    ON circle_memberships FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_id
            AND circles.owner_id = auth.uid()
        )
    );

-- Users can leave circles they're members of (but not if they own it)
CREATE POLICY "Users can leave circles"
    ON circle_memberships FOR DELETE
    USING (
        auth.uid() = user_id
        AND NOT EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_id
            AND circles.owner_id = auth.uid()
        )
    );

-- ============================================================================
-- POSTS TABLE POLICIES
-- ============================================================================

DO $$ 
BEGIN
    DROP POLICY IF EXISTS "Users can view posts in circles they belong to" ON posts;
    DROP POLICY IF EXISTS "Users can create posts for themselves" ON posts;
    DROP POLICY IF EXISTS "Users can update their own posts" ON posts;
    DROP POLICY IF EXISTS "Users can delete their own posts" ON posts;
EXCEPTION
    WHEN undefined_object THEN NULL;
END $$;

-- Users can only see posts shared to circles they're members of (or their own)
CREATE POLICY "Users can view posts in circles they belong to"
    ON posts FOR SELECT
    USING (
        -- User owns the post
        auth.uid() = owner_id
        OR
        -- Post is shared to a circle the user is a member of
        EXISTS (
            SELECT 1 FROM circle_posts
            INNER JOIN circle_memberships
                ON circle_posts.circle_id = circle_memberships.circle_id
            WHERE circle_posts.post_id = posts.id
            AND circle_memberships.user_id = auth.uid()
        )
        OR
        -- Post is shared to a circle the user owns
        EXISTS (
            SELECT 1 FROM circle_posts
            INNER JOIN circles
                ON circle_posts.circle_id = circles.id
            WHERE circle_posts.post_id = posts.id
            AND circles.owner_id = auth.uid()
        )
    );

-- Users can only create posts for themselves
CREATE POLICY "Users can create posts for themselves"
    ON posts FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

-- Users can update their own posts
CREATE POLICY "Users can update their own posts"
    ON posts FOR UPDATE
    USING (auth.uid() = owner_id)
    WITH CHECK (auth.uid() = owner_id);

-- Users can delete their own posts
CREATE POLICY "Users can delete their own posts"
    ON posts FOR DELETE
    USING (auth.uid() = owner_id);

-- ============================================================================
-- CIRCLE_POSTS TABLE POLICIES
-- ============================================================================

DO $$ 
BEGIN
    DROP POLICY IF EXISTS "Users can view posts shared to their circles" ON circle_posts;
    DROP POLICY IF EXISTS "Post owners can share to circles they belong to" ON circle_posts;
    DROP POLICY IF EXISTS "Post owners can unshare from circles" ON circle_posts;
    DROP POLICY IF EXISTS "Circle owners can remove posts from circles" ON circle_posts;
EXCEPTION
    WHEN undefined_object THEN NULL;
END $$;

-- Users can see which posts are shared to circles they're in
CREATE POLICY "Users can view posts shared to their circles"
    ON circle_posts FOR SELECT
    USING (
        -- User owns the circle
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_posts.circle_id
            AND circles.owner_id = auth.uid()
        )
        OR
        -- User is a member of the circle
        EXISTS (
            SELECT 1 FROM circle_memberships
            WHERE circle_memberships.circle_id = circle_posts.circle_id
            AND circle_memberships.user_id = auth.uid()
        )
    );

-- Post owners can share their posts to circles they belong to
CREATE POLICY "Post owners can share to circles they belong to"
    ON circle_posts FOR INSERT
    WITH CHECK (
        -- User owns the post
        EXISTS (
            SELECT 1 FROM posts
            WHERE posts.id = post_id
            AND posts.owner_id = auth.uid()
        )
        AND
        -- User owns the circle OR is a member of the circle
        (
            EXISTS (
                SELECT 1 FROM circles
                WHERE circles.id = circle_id
                AND circles.owner_id = auth.uid()
            )
            OR
            EXISTS (
                SELECT 1 FROM circle_memberships
                WHERE circle_memberships.circle_id = circle_id
                AND circle_memberships.user_id = auth.uid()
            )
        )
    );

-- Post owners can remove their posts from any circle
CREATE POLICY "Post owners can unshare from circles"
    ON circle_posts FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM posts
            WHERE posts.id = post_id
            AND posts.owner_id = auth.uid()
        )
    );

-- Circle owners can remove any post from their circles
CREATE POLICY "Circle owners can remove posts from circles"
    ON circle_posts FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_id
            AND circles.owner_id = auth.uid()
        )
    );

-- ============================================================================
-- VERIFY RLS IS ENABLED
-- ============================================================================

-- Ensure RLS is enabled on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE circles ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_posts ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================================================

COMMENT ON POLICY "Users can read their own profile" ON users IS 
    'Users can view their own profile data';

COMMENT ON POLICY "Users can discover other users" ON users IS 
    'All authenticated users can see other users for discovery and adding to circles';

COMMENT ON POLICY "Users can view circles they are members of" ON circles IS 
    'Users can only see circles they own or are members of';

COMMENT ON POLICY "Circle owners can add members" ON circle_memberships IS 
    'Only circle owners can add new members to their circles';

COMMENT ON POLICY "Users can leave circles" ON circle_memberships IS 
    'Users can remove themselves from circles (but not from circles they own)';

COMMENT ON POLICY "Users can view posts in circles they belong to" ON posts IS 
    'Users can only see their own posts or posts shared to circles they are part of';

COMMENT ON POLICY "Users can create posts for themselves" ON posts IS 
    'Users can only create posts with themselves as the owner';

