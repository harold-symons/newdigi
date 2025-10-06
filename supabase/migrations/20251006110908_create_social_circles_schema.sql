-- ============================================================================
-- Social Media App Database Schema
-- ============================================================================

-- Enable UUID extension if not already enabled
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- USERS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Index for user lookups
CREATE INDEX idx_users_created_at ON users(created_at DESC);

-- ============================================================================
-- CIRCLES TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS circles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for circle lookups
CREATE INDEX idx_circles_owner_id ON circles(owner_id);
CREATE INDEX idx_circles_created_at ON circles(created_at DESC);

-- ============================================================================
-- CIRCLE_MEMBERSHIPS JUNCTION TABLE (Many-to-Many: Users <-> Circles)
-- ============================================================================
CREATE TABLE IF NOT EXISTS circle_memberships (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    circle_id UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    role TEXT DEFAULT 'member', -- 'member', 'admin', etc.
    PRIMARY KEY (user_id, circle_id)
);

-- Indexes for membership lookups
CREATE INDEX idx_circle_memberships_user_id ON circle_memberships(user_id);
CREATE INDEX idx_circle_memberships_circle_id ON circle_memberships(circle_id);
CREATE INDEX idx_circle_memberships_joined_at ON circle_memberships(joined_at DESC);

-- ============================================================================
-- POSTS TABLE
-- ============================================================================
CREATE TABLE IF NOT EXISTS posts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    media_url TEXT NOT NULL,
    caption TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Indexes for post lookups
CREATE INDEX idx_posts_owner_id ON posts(owner_id);
CREATE INDEX idx_posts_created_at ON posts(created_at DESC);

-- ============================================================================
-- CIRCLE_POSTS JUNCTION TABLE (Many-to-Many: Posts <-> Circles)
-- ============================================================================
CREATE TABLE IF NOT EXISTS circle_posts (
    post_id UUID NOT NULL REFERENCES posts(id) ON DELETE CASCADE,
    circle_id UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
    shared_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (post_id, circle_id)
);

-- Indexes for circle post lookups
CREATE INDEX idx_circle_posts_post_id ON circle_posts(post_id);
CREATE INDEX idx_circle_posts_circle_id ON circle_posts(circle_id);
CREATE INDEX idx_circle_posts_shared_at ON circle_posts(shared_at DESC);

-- ============================================================================
-- ROW LEVEL SECURITY (RLS)
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE circles ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_posts ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RLS POLICIES FOR USERS
-- ============================================================================

-- Users can view all users (for discovery/search)
CREATE POLICY "Users can view all users"
    ON users FOR SELECT
    USING (true);

-- Users can update their own profile
CREATE POLICY "Users can update own profile"
    ON users FOR UPDATE
    USING (auth.uid() = id);

-- Users can insert their own profile
CREATE POLICY "Users can insert own profile"
    ON users FOR INSERT
    WITH CHECK (auth.uid() = id);

-- ============================================================================
-- RLS POLICIES FOR CIRCLES
-- ============================================================================

-- Users can view circles they own or are members of
CREATE POLICY "Users can view circles they own or are members of"
    ON circles FOR SELECT
    USING (
        auth.uid() = owner_id 
        OR EXISTS (
            SELECT 1 FROM circle_memberships 
            WHERE circle_memberships.circle_id = circles.id 
            AND circle_memberships.user_id = auth.uid()
        )
    );

-- Users can create circles
CREATE POLICY "Users can create circles"
    ON circles FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

-- Circle owners can update their circles
CREATE POLICY "Circle owners can update their circles"
    ON circles FOR UPDATE
    USING (auth.uid() = owner_id);

-- Circle owners can delete their circles
CREATE POLICY "Circle owners can delete their circles"
    ON circles FOR DELETE
    USING (auth.uid() = owner_id);

-- ============================================================================
-- RLS POLICIES FOR CIRCLE_MEMBERSHIPS
-- ============================================================================

-- Users can view memberships for circles they own or are members of
CREATE POLICY "Users can view memberships for their circles"
    ON circle_memberships FOR SELECT
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM circles 
            WHERE circles.id = circle_memberships.circle_id 
            AND circles.owner_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM circle_memberships cm 
            WHERE cm.circle_id = circle_memberships.circle_id 
            AND cm.user_id = auth.uid()
        )
    );

-- Circle owners can add members
CREATE POLICY "Circle owners can add members"
    ON circle_memberships FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM circles 
            WHERE circles.id = circle_id 
            AND circles.owner_id = auth.uid()
        )
    );

-- Circle owners can remove members, or users can remove themselves
CREATE POLICY "Circle owners can remove members or users can leave"
    ON circle_memberships FOR DELETE
    USING (
        auth.uid() = user_id
        OR EXISTS (
            SELECT 1 FROM circles 
            WHERE circles.id = circle_id 
            AND circles.owner_id = auth.uid()
        )
    );

-- ============================================================================
-- RLS POLICIES FOR POSTS
-- ============================================================================

-- Users can view posts shared to circles they're members of
CREATE POLICY "Users can view posts in their circles"
    ON posts FOR SELECT
    USING (
        auth.uid() = owner_id
        OR EXISTS (
            SELECT 1 FROM circle_posts 
            INNER JOIN circle_memberships 
                ON circle_posts.circle_id = circle_memberships.circle_id
            WHERE circle_posts.post_id = posts.id 
            AND circle_memberships.user_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM circle_posts
            INNER JOIN circles 
                ON circle_posts.circle_id = circles.id
            WHERE circle_posts.post_id = posts.id 
            AND circles.owner_id = auth.uid()
        )
    );

-- Users can create their own posts
CREATE POLICY "Users can create posts"
    ON posts FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

-- Post owners can update their posts
CREATE POLICY "Post owners can update their posts"
    ON posts FOR UPDATE
    USING (auth.uid() = owner_id);

-- Post owners can delete their posts
CREATE POLICY "Post owners can delete their posts"
    ON posts FOR DELETE
    USING (auth.uid() = owner_id);

-- ============================================================================
-- RLS POLICIES FOR CIRCLE_POSTS
-- ============================================================================

-- Users can view circle_posts for circles they own or are members of
CREATE POLICY "Users can view circle_posts for their circles"
    ON circle_posts FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM circles 
            WHERE circles.id = circle_posts.circle_id 
            AND circles.owner_id = auth.uid()
        )
        OR EXISTS (
            SELECT 1 FROM circle_memberships 
            WHERE circle_memberships.circle_id = circle_posts.circle_id 
            AND circle_memberships.user_id = auth.uid()
        )
    );

-- Post owners can share their posts to circles they own or are members of
CREATE POLICY "Post owners can share posts to their circles"
    ON circle_posts FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM posts 
            WHERE posts.id = post_id 
            AND posts.owner_id = auth.uid()
        )
        AND (
            EXISTS (
                SELECT 1 FROM circles 
                WHERE circles.id = circle_id 
                AND circles.owner_id = auth.uid()
            )
            OR EXISTS (
                SELECT 1 FROM circle_memberships 
                WHERE circle_memberships.circle_id = circle_id 
                AND circle_memberships.user_id = auth.uid()
            )
        )
    );

-- Post owners can remove their posts from circles
CREATE POLICY "Post owners can remove posts from circles"
    ON circle_posts FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM posts 
            WHERE posts.id = post_id 
            AND posts.owner_id = auth.uid()
        )
    );

-- Circle owners can remove any posts from their circles
CREATE POLICY "Circle owners can remove posts from their circles"
    ON circle_posts FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM circles 
            WHERE circles.id = circle_id 
            AND circles.owner_id = auth.uid()
        )
    );

-- ============================================================================
-- HELPER FUNCTIONS
-- ============================================================================

-- Function to automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Triggers to automatically update updated_at
CREATE TRIGGER update_users_updated_at 
    BEFORE UPDATE ON users 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_circles_updated_at 
    BEFORE UPDATE ON circles 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_posts_updated_at 
    BEFORE UPDATE ON posts 
    FOR EACH ROW 
    EXECUTE FUNCTION update_updated_at_column();

-- ============================================================================
-- COMMENTS FOR DOCUMENTATION
-- ============================================================================

COMMENT ON TABLE users IS 'Core users table for the social media app';
COMMENT ON TABLE circles IS 'Private groups that users can create and manage';
COMMENT ON TABLE circle_memberships IS 'Junction table for many-to-many relationship between users and circles';
COMMENT ON TABLE posts IS 'Media posts created by users';
COMMENT ON TABLE circle_posts IS 'Junction table for sharing posts to specific circles';

COMMENT ON COLUMN circles.owner_id IS 'User who created and owns the circle';
COMMENT ON COLUMN circle_memberships.role IS 'Role of the user in the circle (member, admin, etc.)';
COMMENT ON COLUMN posts.media_url IS 'URL to the media content (image, video, etc.)';

