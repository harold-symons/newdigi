-- ============================================================================
-- RPC Functions for Social Media App
-- ============================================================================
-- All functions use SECURITY INVOKER so RLS policies still apply
-- All functions validate inputs and check permissions

-- ============================================================================
-- 1. CREATE CIRCLE
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_create_circle(
    name text,
    description text DEFAULT NULL
)
RETURNS circles
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_circle circles;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate input
    IF name IS NULL OR trim(name) = '' THEN
        RAISE EXCEPTION 'Circle name cannot be empty';
    END IF;

    IF length(trim(name)) < 2 THEN
        RAISE EXCEPTION 'Circle name must be at least 2 characters';
    END IF;

    IF length(trim(name)) > 100 THEN
        RAISE EXCEPTION 'Circle name must be less than 100 characters';
    END IF;

    -- Insert circle
    INSERT INTO circles (owner_id, name, description)
    VALUES (v_user_id, trim(name), description)
    RETURNING * INTO v_circle;

    -- Add owner as admin member
    INSERT INTO circle_memberships (user_id, circle_id, role)
    VALUES (v_user_id, v_circle.id, 'admin')
    ON CONFLICT (user_id, circle_id) DO NOTHING;

    RETURN v_circle;
END;
$$;

COMMENT ON FUNCTION rpc_create_circle IS 
    'Creates a new circle and automatically adds the creator as an admin member';

-- ============================================================================
-- 2. ADD MEMBER TO CIRCLE
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_add_member(
    circle_id uuid,
    user_id uuid,
    member_role text DEFAULT 'member'
)
RETURNS circle_memberships
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_membership circle_memberships;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate inputs
    IF circle_id IS NULL THEN
        RAISE EXCEPTION 'Circle ID cannot be null';
    END IF;

    IF user_id IS NULL THEN
        RAISE EXCEPTION 'User ID cannot be null';
    END IF;

    -- Check if authenticated user owns the circle
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = circle_id 
        AND owner_id = v_user_id
    ) THEN
        RAISE EXCEPTION 'Only circle owners can add members';
    END IF;

    -- Check if target user exists
    IF NOT EXISTS (
        SELECT 1 FROM users WHERE id = user_id
    ) THEN
        RAISE EXCEPTION 'User not found';
    END IF;

    -- Insert membership (or update if exists)
    INSERT INTO circle_memberships (user_id, circle_id, role)
    VALUES (user_id, circle_id, member_role)
    ON CONFLICT (user_id, circle_id) 
    DO UPDATE SET role = member_role
    RETURNING * INTO v_membership;

    RETURN v_membership;
END;
$$;

COMMENT ON FUNCTION rpc_add_member IS 
    'Adds a member to a circle. Only circle owners can add members.';

-- ============================================================================
-- 3. CREATE POST
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_create_post(
    media_url text,
    caption text DEFAULT NULL
)
RETURNS posts
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_post posts;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate input
    IF media_url IS NULL OR trim(media_url) = '' THEN
        RAISE EXCEPTION 'Media URL cannot be empty';
    END IF;

    -- Validate URL format (basic check)
    IF NOT (media_url ~ '^https?://') THEN
        RAISE EXCEPTION 'Media URL must be a valid HTTP(S) URL';
    END IF;

    -- Insert post
    INSERT INTO posts (owner_id, media_url, caption)
    VALUES (v_user_id, media_url, caption)
    RETURNING * INTO v_post;

    RETURN v_post;
END;
$$;

COMMENT ON FUNCTION rpc_create_post IS 
    'Creates a new post for the authenticated user';

-- ============================================================================
-- 4. SHARE POST TO CIRCLE
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_share_post_to_circle(
    post_id uuid,
    circle_id uuid
)
RETURNS circle_posts
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_share circle_posts;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate inputs
    IF post_id IS NULL THEN
        RAISE EXCEPTION 'Post ID cannot be null';
    END IF;

    IF circle_id IS NULL THEN
        RAISE EXCEPTION 'Circle ID cannot be null';
    END IF;

    -- Check if user owns the post
    IF NOT EXISTS (
        SELECT 1 FROM posts 
        WHERE id = post_id 
        AND owner_id = v_user_id
    ) THEN
        RAISE EXCEPTION 'You can only share your own posts';
    END IF;

    -- Check if user is a member of the circle or owns it
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = circle_id 
        AND owner_id = v_user_id
    ) AND NOT EXISTS (
        SELECT 1 FROM circle_memberships 
        WHERE circle_id = rpc_share_post_to_circle.circle_id 
        AND user_id = v_user_id
    ) THEN
        RAISE EXCEPTION 'You must be a member of the circle to share posts to it';
    END IF;

    -- Insert share (on conflict do nothing)
    INSERT INTO circle_posts (post_id, circle_id)
    VALUES (post_id, circle_id)
    ON CONFLICT (post_id, circle_id) DO NOTHING
    RETURNING * INTO v_share;

    -- If no row was inserted (conflict), fetch existing row
    IF v_share IS NULL THEN
        SELECT * INTO v_share 
        FROM circle_posts 
        WHERE circle_posts.post_id = rpc_share_post_to_circle.post_id 
        AND circle_posts.circle_id = rpc_share_post_to_circle.circle_id;
    END IF;

    RETURN v_share;
END;
$$;

COMMENT ON FUNCTION rpc_share_post_to_circle IS 
    'Shares a post to a circle. User must own the post and be a member of the circle.';

-- ============================================================================
-- 5. GET USER CIRCLES
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_user_circles()
RETURNS SETOF circles
LANGUAGE sql
SECURITY INVOKER
STABLE
SET search_path = public
AS $$
    SELECT DISTINCT c.*
    FROM circles c
    WHERE c.owner_id = auth.uid()
    OR EXISTS (
        SELECT 1 
        FROM circle_memberships cm
        WHERE cm.circle_id = c.id
        AND cm.user_id = auth.uid()
    )
    ORDER BY c.created_at DESC;
$$;

COMMENT ON FUNCTION rpc_get_user_circles IS 
    'Returns all circles where the user is owner or member';

-- ============================================================================
-- 6. GET USER FEED
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_feed(
    page_limit integer DEFAULT 20,
    page_offset integer DEFAULT 0
)
RETURNS TABLE (
    post_id uuid,
    post_owner_id uuid,
    media_url text,
    caption text,
    post_created_at timestamptz,
    post_updated_at timestamptz,
    shared_at timestamptz,
    circle_id uuid,
    circle_name text,
    owner_name text
)
LANGUAGE sql
SECURITY INVOKER
STABLE
SET search_path = public
AS $$
    SELECT 
        p.id as post_id,
        p.owner_id as post_owner_id,
        p.media_url,
        p.caption,
        p.created_at as post_created_at,
        p.updated_at as post_updated_at,
        cp.shared_at,
        c.id as circle_id,
        c.name as circle_name,
        u.name as owner_name
    FROM posts p
    INNER JOIN circle_posts cp ON cp.post_id = p.id
    INNER JOIN circles c ON c.id = cp.circle_id
    INNER JOIN users u ON u.id = p.owner_id
    WHERE EXISTS (
        -- User owns the circle
        SELECT 1 
        FROM circles circ
        WHERE circ.id = cp.circle_id
        AND circ.owner_id = auth.uid()
    )
    OR EXISTS (
        -- User is a member of the circle
        SELECT 1 
        FROM circle_memberships cm
        WHERE cm.circle_id = cp.circle_id
        AND cm.user_id = auth.uid()
    )
    ORDER BY cp.shared_at DESC
    LIMIT page_limit
    OFFSET page_offset;
$$;

COMMENT ON FUNCTION rpc_get_feed IS 
    'Returns feed of posts from circles the user is a member of, ordered by share date';

-- ============================================================================
-- 7. REMOVE MEMBER FROM CIRCLE
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_remove_member(
    circle_id uuid,
    user_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate inputs
    IF circle_id IS NULL THEN
        RAISE EXCEPTION 'Circle ID cannot be null';
    END IF;

    IF user_id IS NULL THEN
        RAISE EXCEPTION 'User ID cannot be null';
    END IF;

    -- Check if authenticated user owns the circle
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = circle_id 
        AND owner_id = v_user_id
    ) THEN
        RAISE EXCEPTION 'Only circle owners can remove members';
    END IF;

    -- Don't allow owner to remove themselves
    IF v_user_id = user_id THEN
        RAISE EXCEPTION 'Circle owners cannot remove themselves. Delete the circle instead.';
    END IF;

    -- Delete membership
    DELETE FROM circle_memberships 
    WHERE circle_memberships.user_id = rpc_remove_member.user_id 
    AND circle_memberships.circle_id = rpc_remove_member.circle_id;

    RETURN true;
END;
$$;

COMMENT ON FUNCTION rpc_remove_member IS 
    'Removes a member from a circle. Only circle owners can remove members.';

-- ============================================================================
-- 8. LEAVE CIRCLE (User removes themselves)
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_leave_circle(
    circle_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_is_owner boolean;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate input
    IF circle_id IS NULL THEN
        RAISE EXCEPTION 'Circle ID cannot be null';
    END IF;

    -- Check if user is the owner
    SELECT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = circle_id 
        AND owner_id = v_user_id
    ) INTO v_is_owner;

    -- Don't allow owner to leave their own circle
    IF v_is_owner THEN
        RAISE EXCEPTION 'Circle owners cannot leave their own circle. Delete the circle instead.';
    END IF;

    -- Check if user is a member
    IF NOT EXISTS (
        SELECT 1 FROM circle_memberships 
        WHERE user_id = v_user_id 
        AND circle_memberships.circle_id = rpc_leave_circle.circle_id
    ) THEN
        RAISE EXCEPTION 'You are not a member of this circle';
    END IF;

    -- Remove membership
    DELETE FROM circle_memberships 
    WHERE user_id = v_user_id 
    AND circle_memberships.circle_id = rpc_leave_circle.circle_id;

    RETURN true;
END;
$$;

COMMENT ON FUNCTION rpc_leave_circle IS 
    'Allows a user to leave a circle they are a member of (but not if they own it)';

-- ============================================================================
-- 9. GET CIRCLE WITH MEMBERS (Detailed view)
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_circle_details(
    circle_id uuid
)
RETURNS TABLE (
    id uuid,
    owner_id uuid,
    name text,
    description text,
    created_at timestamptz,
    updated_at timestamptz,
    member_count bigint
)
LANGUAGE sql
SECURITY INVOKER
STABLE
SET search_path = public
AS $$
    SELECT 
        c.id,
        c.owner_id,
        c.name,
        c.description,
        c.created_at,
        c.updated_at,
        COUNT(cm.user_id) as member_count
    FROM circles c
    LEFT JOIN circle_memberships cm ON cm.circle_id = c.id
    WHERE c.id = circle_id
    AND (
        c.owner_id = auth.uid()
        OR EXISTS (
            SELECT 1 
            FROM circle_memberships 
            WHERE circle_memberships.circle_id = c.id 
            AND circle_memberships.user_id = auth.uid()
        )
    )
    GROUP BY c.id, c.owner_id, c.name, c.description, c.created_at, c.updated_at;
$$;

COMMENT ON FUNCTION rpc_get_circle_details IS 
    'Returns detailed information about a circle including member count';

-- ============================================================================
-- 10. UNSHARE POST FROM CIRCLE
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_unshare_post_from_circle(
    post_id uuid,
    circle_id uuid
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
    v_user_id uuid;
    v_is_post_owner boolean;
    v_is_circle_owner boolean;
BEGIN
    -- Get authenticated user
    v_user_id := auth.uid();
    
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Validate inputs
    IF post_id IS NULL THEN
        RAISE EXCEPTION 'Post ID cannot be null';
    END IF;

    IF circle_id IS NULL THEN
        RAISE EXCEPTION 'Circle ID cannot be null';
    END IF;

    -- Check if user owns the post
    SELECT EXISTS (
        SELECT 1 FROM posts 
        WHERE id = post_id 
        AND owner_id = v_user_id
    ) INTO v_is_post_owner;

    -- Check if user owns the circle
    SELECT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = circle_id 
        AND owner_id = v_user_id
    ) INTO v_is_circle_owner;

    -- User must own either the post or the circle
    IF NOT v_is_post_owner AND NOT v_is_circle_owner THEN
        RAISE EXCEPTION 'You must own either the post or the circle to unshare';
    END IF;

    -- Delete the share
    DELETE FROM circle_posts 
    WHERE circle_posts.post_id = rpc_unshare_post_from_circle.post_id 
    AND circle_posts.circle_id = rpc_unshare_post_from_circle.circle_id;

    RETURN true;
END;
$$;

COMMENT ON FUNCTION rpc_unshare_post_from_circle IS 
    'Removes a post from a circle. Post owner or circle owner can unshare.';

-- ============================================================================
-- GRANT EXECUTE PERMISSIONS
-- ============================================================================

-- Grant execute permissions to authenticated users
GRANT EXECUTE ON FUNCTION rpc_create_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_add_member TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_create_post TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_share_post_to_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_get_user_circles TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_get_feed TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_remove_member TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_leave_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_get_circle_details TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_unshare_post_from_circle TO authenticated;

