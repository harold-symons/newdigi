-- ============================================================================
-- Post-Related RPC Functions
-- ============================================================================
-- This migration creates RPC functions for post operations:
-- - create_post: Create a new post with media
-- - update_post: Update post caption
-- - delete_post: Delete a post and its shares
-- - share_post_to_circles: Share a post to multiple circles
-- - unshare_post_from_circle: Remove post from a circle
-- - get_user_feed: Get posts from circles user belongs to
-- - get_circle_posts: Get all posts in a specific circle
-- All functions use SECURITY INVOKER and validate auth.uid()
-- ============================================================================

-- ============================================================================
-- FUNCTION: rpc_create_post
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_create_post(
    p_media_url TEXT,
    p_caption TEXT DEFAULT NULL
)
RETURNS posts
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_post posts;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Validate media URL
    IF p_media_url IS NULL OR LENGTH(TRIM(p_media_url)) = 0 THEN
        RAISE EXCEPTION 'Media URL is required';
    END IF;

    -- Create the post
    INSERT INTO posts (owner_id, media_url, caption)
    VALUES (auth.uid(), p_media_url, p_caption)
    RETURNING * INTO v_post;

    RETURN v_post;
END;
$$;

COMMENT ON FUNCTION rpc_create_post IS 
    'Creates a new post owned by the current user. Returns the created post.';

GRANT EXECUTE ON FUNCTION rpc_create_post TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_update_post
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_update_post(
    p_post_id UUID,
    p_caption TEXT
)
RETURNS posts
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_post posts;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Update the post (RLS will ensure ownership)
    UPDATE posts
    SET caption = p_caption
    WHERE id = p_post_id AND owner_id = auth.uid()
    RETURNING * INTO v_post;

    IF v_post IS NULL THEN
        RAISE EXCEPTION 'Post not found or you do not have permission to update it';
    END IF;

    RETURN v_post;
END;
$$;

COMMENT ON FUNCTION rpc_update_post IS 
    'Updates a post caption. Only the owner can update.';

GRANT EXECUTE ON FUNCTION rpc_update_post TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_delete_post
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_delete_post(
    p_post_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_deleted BOOLEAN;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Delete the post (cascade will handle circle_posts)
    DELETE FROM posts
    WHERE id = p_post_id AND owner_id = auth.uid();

    GET DIAGNOSTICS v_deleted = ROW_COUNT;

    IF NOT v_deleted THEN
        RAISE EXCEPTION 'Post not found or you do not have permission to delete it';
    END IF;

    RETURN TRUE;
END;
$$;

COMMENT ON FUNCTION rpc_delete_post IS 
    'Deletes a post and all its shares. Only the owner can delete.';

GRANT EXECUTE ON FUNCTION rpc_delete_post TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_share_post_to_circles
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_share_post_to_circles(
    p_post_id UUID,
    p_circle_ids UUID[]
)
RETURNS TABLE(
    circle_id UUID,
    success BOOLEAN,
    error TEXT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_circle_id UUID;
    v_error TEXT;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Verify post ownership
    IF NOT EXISTS (
        SELECT 1 FROM posts 
        WHERE id = p_post_id AND owner_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Post not found or you do not own it';
    END IF;

    -- Process each circle
    FOREACH v_circle_id IN ARRAY p_circle_ids
    LOOP
        BEGIN
            -- Check if user owns or is member of the circle
            IF NOT EXISTS (
                SELECT 1 FROM circles 
                WHERE id = v_circle_id AND owner_id = auth.uid()
            ) AND NOT EXISTS (
                SELECT 1 FROM circle_memberships 
                WHERE circle_id = v_circle_id AND user_id = auth.uid()
            ) THEN
                v_error := 'You do not have access to this circle';
                RETURN QUERY SELECT v_circle_id, FALSE, v_error;
                CONTINUE;
            END IF;

            -- Insert or ignore if already shared
            INSERT INTO circle_posts (post_id, circle_id)
            VALUES (p_post_id, v_circle_id)
            ON CONFLICT DO NOTHING;

            -- Success
            RETURN QUERY SELECT v_circle_id, TRUE, NULL::TEXT;

        EXCEPTION WHEN OTHERS THEN
            v_error := SQLERRM;
            RETURN QUERY SELECT v_circle_id, FALSE, v_error;
        END;
    END LOOP;
END;
$$;

COMMENT ON FUNCTION rpc_share_post_to_circles IS 
    'Shares a post to multiple circles. Returns success/error for each circle.';

GRANT EXECUTE ON FUNCTION rpc_share_post_to_circles TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_unshare_post_from_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_unshare_post_from_circle(
    p_post_id UUID,
    p_circle_id UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Delete the share (RLS will ensure post ownership)
    DELETE FROM circle_posts
    WHERE post_id = p_post_id AND circle_id = p_circle_id
    AND EXISTS (
        SELECT 1 FROM posts 
        WHERE posts.id = p_post_id AND posts.owner_id = auth.uid()
    );

    RETURN FOUND;
END;
$$;

COMMENT ON FUNCTION rpc_unshare_post_from_circle IS 
    'Removes a post from a circle. Only post owner can unshare.';

GRANT EXECUTE ON FUNCTION rpc_unshare_post_from_circle TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_get_user_feed
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_user_feed(
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE(
    id UUID,
    owner_id UUID,
    media_url TEXT,
    caption TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    owner_name TEXT,
    owner_avatar_url TEXT,
    circle_id UUID,
    circle_name TEXT,
    shared_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Return posts from circles the user belongs to or owns
    RETURN QUERY
    SELECT DISTINCT
        p.id,
        p.owner_id,
        p.media_url,
        p.caption,
        p.created_at,
        p.updated_at,
        u.name as owner_name,
        u.avatar_url as owner_avatar_url,
        cp.circle_id,
        c.name as circle_name,
        cp.shared_at
    FROM posts p
    INNER JOIN circle_posts cp ON p.id = cp.post_id
    INNER JOIN circles c ON cp.circle_id = c.id
    INNER JOIN users u ON p.owner_id = u.id
    WHERE 
        -- User owns the circle
        c.owner_id = auth.uid()
        OR
        -- User is a member of the circle
        EXISTS (
            SELECT 1 FROM circle_memberships cm
            WHERE cm.circle_id = c.id AND cm.user_id = auth.uid()
        )
    ORDER BY cp.shared_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$;

COMMENT ON FUNCTION rpc_get_user_feed IS 
    'Gets feed of posts from circles the user owns or belongs to, with pagination.';

GRANT EXECUTE ON FUNCTION rpc_get_user_feed TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_get_circle_posts
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_circle_posts(
    p_circle_id UUID,
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE(
    id UUID,
    owner_id UUID,
    media_url TEXT,
    caption TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    owner_name TEXT,
    owner_avatar_url TEXT,
    shared_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Check if user has access to this circle
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id AND owner_id = auth.uid()
    ) AND NOT EXISTS (
        SELECT 1 FROM circle_memberships 
        WHERE circle_id = p_circle_id AND user_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have access to it';
    END IF;

    -- Return posts in this circle
    RETURN QUERY
    SELECT 
        p.id,
        p.owner_id,
        p.media_url,
        p.caption,
        p.created_at,
        p.updated_at,
        u.name as owner_name,
        u.avatar_url as owner_avatar_url,
        cp.shared_at
    FROM posts p
    INNER JOIN circle_posts cp ON p.id = cp.post_id
    INNER JOIN users u ON p.owner_id = u.id
    WHERE cp.circle_id = p_circle_id
    ORDER BY cp.shared_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$;

COMMENT ON FUNCTION rpc_get_circle_posts IS 
    'Gets all posts shared to a specific circle with pagination.';

GRANT EXECUTE ON FUNCTION rpc_get_circle_posts TO authenticated;

-- ============================================================================
-- FUNCTION: rpc_get_user_posts
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_user_posts(
    p_limit INT DEFAULT 20,
    p_offset INT DEFAULT 0
)
RETURNS TABLE(
    id UUID,
    owner_id UUID,
    media_url TEXT,
    caption TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    shared_circle_count BIGINT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Return user's own posts with circle count
    RETURN QUERY
    SELECT 
        p.id,
        p.owner_id,
        p.media_url,
        p.caption,
        p.created_at,
        p.updated_at,
        COUNT(cp.circle_id)::BIGINT as shared_circle_count
    FROM posts p
    LEFT JOIN circle_posts cp ON p.id = cp.post_id
    WHERE p.owner_id = auth.uid()
    GROUP BY p.id, p.owner_id, p.media_url, p.caption, p.created_at, p.updated_at
    ORDER BY p.created_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$;

COMMENT ON FUNCTION rpc_get_user_posts IS 
    'Gets current user''s own posts with count of circles shared to.';

GRANT EXECUTE ON FUNCTION rpc_get_user_posts TO authenticated;

