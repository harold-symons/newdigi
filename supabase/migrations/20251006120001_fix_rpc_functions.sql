-- ============================================================================
-- FIX RPC FUNCTIONS - DROP AND RECREATE
-- ============================================================================
-- This migration drops existing RPC functions before recreating them
-- to fix parameter name conflicts
-- ============================================================================

-- Drop all existing RPC functions that have conflicts
DROP FUNCTION IF EXISTS rpc_create_circle(text, text);
DROP FUNCTION IF EXISTS rpc_add_member(uuid, uuid, text);
DROP FUNCTION IF EXISTS rpc_create_post(text, text);
DROP FUNCTION IF EXISTS rpc_share_post_to_circle(uuid, uuid);
DROP FUNCTION IF EXISTS rpc_get_user_circles();
DROP FUNCTION IF EXISTS rpc_get_feed(integer, integer);
DROP FUNCTION IF EXISTS rpc_remove_member(uuid, uuid);
DROP FUNCTION IF EXISTS rpc_leave_circle(uuid);
DROP FUNCTION IF EXISTS rpc_get_circle_details(uuid);
DROP FUNCTION IF EXISTS rpc_unshare_post_from_circle(uuid, uuid);

-- Also drop any functions that might not exist yet but could conflict
DROP FUNCTION IF EXISTS rpc_list_contacts(integer, integer, text);
DROP FUNCTION IF EXISTS rpc_list_circles();
DROP FUNCTION IF EXISTS rpc_update_circle(uuid, text, text);
DROP FUNCTION IF EXISTS rpc_delete_circle(uuid);
DROP FUNCTION IF EXISTS rpc_list_circle_members(uuid);
DROP FUNCTION IF EXISTS rpc_add_member_to_circle(uuid, uuid, text);
DROP FUNCTION IF EXISTS rpc_add_members_to_circle(uuid, uuid[], text);
DROP FUNCTION IF EXISTS rpc_remove_member_from_circle(uuid, uuid);
DROP FUNCTION IF EXISTS rpc_get_circle_with_members(uuid);

-- Now recreate all functions with consistent naming convention
-- ============================================================================
-- FUNCTION: rpc_list_contacts
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_list_contacts(
    p_limit INT DEFAULT 36,
    p_offset INT DEFAULT 0,
    p_search TEXT DEFAULT NULL
)
RETURNS SETOF users
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Return filtered users
    RETURN QUERY
    SELECT *
    FROM users
    WHERE 
        -- Exclude current user
        id != auth.uid()
        AND
        -- Apply search filter if provided
        (p_search IS NULL OR name ILIKE '%' || p_search || '%')
    ORDER BY created_at DESC
    LIMIT p_limit
    OFFSET p_offset;
END;
$$;

COMMENT ON FUNCTION rpc_list_contacts IS 
    'Lists users (contacts) with pagination and search. Excludes current user. Used by CirclesService.listContacts()';

-- ============================================================================
-- FUNCTION: rpc_list_circles
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_list_circles()
RETURNS TABLE(
    id UUID,
    owner_id UUID,
    name TEXT,
    description TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    member_count BIGINT
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Return circles with member counts
    RETURN QUERY
    SELECT 
        c.id,
        c.owner_id,
        c.name,
        c.description,
        c.created_at,
        c.updated_at,
        COALESCE(COUNT(cm.user_id), 0)::BIGINT as member_count
    FROM circles c
    LEFT JOIN circle_memberships cm ON c.id = cm.circle_id
    WHERE c.owner_id = auth.uid()
    GROUP BY c.id, c.owner_id, c.name, c.description, c.created_at, c.updated_at
    ORDER BY c.created_at DESC;
END;
$$;

COMMENT ON FUNCTION rpc_list_circles IS 
    'Lists circles owned by current user with member counts. Used by CirclesService.listCircles()';

-- ============================================================================
-- FUNCTION: rpc_create_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_create_circle(
    p_name TEXT,
    p_description TEXT DEFAULT NULL
)
RETURNS circles
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_circle circles;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Validate name length
    IF LENGTH(TRIM(p_name)) < 2 THEN
        RAISE EXCEPTION 'Circle name must be at least 2 characters';
    END IF;

    IF LENGTH(p_name) > 30 THEN
        RAISE EXCEPTION 'Circle name must be at most 30 characters';
    END IF;

    -- Check for duplicate circle name for this user
    IF EXISTS (
        SELECT 1 FROM circles 
        WHERE owner_id = auth.uid() 
        AND LOWER(name) = LOWER(TRIM(p_name))
    ) THEN
        RAISE EXCEPTION 'A circle with this name already exists';
    END IF;

    -- Create the circle
    INSERT INTO circles (owner_id, name, description)
    VALUES (auth.uid(), TRIM(p_name), p_description)
    RETURNING * INTO v_circle;

    RETURN v_circle;
END;
$$;

COMMENT ON FUNCTION rpc_create_circle IS 
    'Creates a new circle for the current user. Used by CirclesService.createCircle()';

-- ============================================================================
-- FUNCTION: rpc_update_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_update_circle(
    p_circle_id UUID,
    p_name TEXT,
    p_description TEXT DEFAULT NULL
)
RETURNS circles
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_circle circles;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Validate name length
    IF LENGTH(TRIM(p_name)) < 2 THEN
        RAISE EXCEPTION 'Circle name must be at least 2 characters';
    END IF;

    IF LENGTH(p_name) > 30 THEN
        RAISE EXCEPTION 'Circle name must be at most 30 characters';
    END IF;

    -- Check ownership
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to update it';
    END IF;

    -- Check for duplicate name (excluding current circle)
    IF EXISTS (
        SELECT 1 FROM circles 
        WHERE owner_id = auth.uid() 
        AND LOWER(name) = LOWER(TRIM(p_name))
        AND id != p_circle_id
    ) THEN
        RAISE EXCEPTION 'Another circle with this name already exists';
    END IF;

    -- Update the circle
    UPDATE circles
    SET 
        name = TRIM(p_name),
        description = p_description
    WHERE id = p_circle_id
    RETURNING * INTO v_circle;

    RETURN v_circle;
END;
$$;

COMMENT ON FUNCTION rpc_update_circle IS 
    'Updates a circle name/description. Only owner can update. Used by CirclesService.updateCircle()';

-- ============================================================================
-- FUNCTION: rpc_delete_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_delete_circle(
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

    -- Check ownership and delete
    DELETE FROM circles
    WHERE id = p_circle_id
    AND owner_id = auth.uid();

    -- Check if deletion occurred
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to delete it';
    END IF;

    RETURN TRUE;
END;
$$;

COMMENT ON FUNCTION rpc_delete_circle IS 
    'Deletes a circle. Only owner can delete. Used by CirclesService.deleteCircle()';

-- ============================================================================
-- FUNCTION: rpc_list_circle_members
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_list_circle_members(
    p_circle_id UUID
)
RETURNS SETOF users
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
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) AND NOT EXISTS (
        SELECT 1 FROM circle_memberships
        WHERE circle_id = p_circle_id
        AND user_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to view it';
    END IF;

    -- Return members
    RETURN QUERY
    SELECT u.*
    FROM users u
    INNER JOIN circle_memberships cm ON u.id = cm.user_id
    WHERE cm.circle_id = p_circle_id
    ORDER BY cm.joined_at DESC;
END;
$$;

COMMENT ON FUNCTION rpc_list_circle_members IS 
    'Lists all members of a circle. Owner or members can view. Used by CirclesService.listMembers()';

-- ============================================================================
-- FUNCTION: rpc_add_member_to_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_add_member_to_circle(
    p_circle_id UUID,
    p_user_id UUID,
    p_role TEXT DEFAULT 'member'
)
RETURNS circle_memberships
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_membership circle_memberships;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Check ownership
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to add members';
    END IF;

    -- Check if user exists
    IF NOT EXISTS (SELECT 1 FROM users WHERE id = p_user_id) THEN
        RAISE EXCEPTION 'User not found';
    END IF;

    -- Check if already a member
    IF EXISTS (
        SELECT 1 FROM circle_memberships 
        WHERE circle_id = p_circle_id 
        AND user_id = p_user_id
    ) THEN
        RAISE EXCEPTION 'User is already a member of this circle';
    END IF;

    -- Add member
    INSERT INTO circle_memberships (circle_id, user_id, role)
    VALUES (p_circle_id, p_user_id, p_role)
    RETURNING * INTO v_membership;

    RETURN v_membership;
END;
$$;

COMMENT ON FUNCTION rpc_add_member_to_circle IS 
    'Adds a single member to a circle. Only owner can add. Used by CirclesService.addMembership()';

-- ============================================================================
-- FUNCTION: rpc_add_members_to_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_add_members_to_circle(
    p_circle_id UUID,
    p_user_ids UUID[],
    p_role TEXT DEFAULT 'member'
)
RETURNS TABLE(
    added_count INT,
    skipped_count INT,
    errors TEXT[]
)
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_user_id UUID;
    v_added_count INT := 0;
    v_skipped_count INT := 0;
    v_errors TEXT[] := ARRAY[]::TEXT[];
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Check ownership
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to add members';
    END IF;

    -- Process each user
    FOREACH v_user_id IN ARRAY p_user_ids
    LOOP
        -- Check if user exists
        IF NOT EXISTS (SELECT 1 FROM users WHERE id = v_user_id) THEN
            v_errors := array_append(v_errors, 'User ' || v_user_id || ' not found');
            v_skipped_count := v_skipped_count + 1;
            CONTINUE;
        END IF;

        -- Check if already a member
        IF EXISTS (
            SELECT 1 FROM circle_memberships 
            WHERE circle_id = p_circle_id 
            AND user_id = v_user_id
        ) THEN
            v_skipped_count := v_skipped_count + 1;
            CONTINUE;
        END IF;

        -- Add member
        BEGIN
            INSERT INTO circle_memberships (circle_id, user_id, role)
            VALUES (p_circle_id, v_user_id, p_role);
            v_added_count := v_added_count + 1;
        EXCEPTION WHEN OTHERS THEN
            v_errors := array_append(v_errors, 'Failed to add user ' || v_user_id || ': ' || SQLERRM);
            v_skipped_count := v_skipped_count + 1;
        END;
    END LOOP;

    RETURN QUERY SELECT v_added_count, v_skipped_count, v_errors;
END;
$$;

COMMENT ON FUNCTION rpc_add_members_to_circle IS 
    'Adds multiple members to a circle in batch. Only owner can add. Used by CirclesService.addMemberships()';

-- ============================================================================
-- FUNCTION: rpc_remove_member_from_circle
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_remove_member_from_circle(
    p_circle_id UUID,
    p_user_id UUID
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

    -- Check if user is the circle owner OR removing themselves
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) AND p_user_id != auth.uid() THEN
        RAISE EXCEPTION 'You do not have permission to remove this member';
    END IF;

    -- Remove member
    DELETE FROM circle_memberships
    WHERE circle_id = p_circle_id
    AND user_id = p_user_id;

    -- Check if deletion occurred
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member not found in this circle';
    END IF;

    RETURN TRUE;
END;
$$;

COMMENT ON FUNCTION rpc_remove_member_from_circle IS 
    'Removes a member from a circle. Owner can remove anyone, users can remove themselves. Used by CirclesService.removeMembership()';

-- ============================================================================
-- FUNCTION: rpc_get_circle_with_members
-- ============================================================================

CREATE OR REPLACE FUNCTION rpc_get_circle_with_members(
    p_circle_id UUID
)
RETURNS JSON
LANGUAGE plpgsql
SECURITY INVOKER
AS $$
DECLARE
    v_result JSON;
BEGIN
    -- Validate authentication
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    -- Check access
    IF NOT EXISTS (
        SELECT 1 FROM circles 
        WHERE id = p_circle_id 
        AND owner_id = auth.uid()
    ) AND NOT EXISTS (
        SELECT 1 FROM circle_memberships
        WHERE circle_id = p_circle_id
        AND user_id = auth.uid()
    ) THEN
        RAISE EXCEPTION 'Circle not found or you do not have permission to view it';
    END IF;

    -- Build JSON response
    SELECT json_build_object(
        'circle', row_to_json(c.*),
        'members', COALESCE(
            (
                SELECT json_agg(row_to_json(u.*))
                FROM users u
                INNER JOIN circle_memberships cm ON u.id = cm.user_id
                WHERE cm.circle_id = p_circle_id
                ORDER BY cm.joined_at DESC
            ),
            '[]'::json
        ),
        'member_count', (
            SELECT COUNT(*) 
            FROM circle_memberships 
            WHERE circle_id = p_circle_id
        )
    ) INTO v_result
    FROM circles c
    WHERE c.id = p_circle_id;

    RETURN v_result;
END;
$$;

COMMENT ON FUNCTION rpc_get_circle_with_members IS 
    'Gets circle details with full member list as JSON. Used for detailed views.';

-- ============================================================================
-- GRANT EXECUTE PERMISSIONS
-- ============================================================================

GRANT EXECUTE ON FUNCTION rpc_list_contacts TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_list_circles TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_create_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_update_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_delete_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_list_circle_members TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_add_member_to_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_add_members_to_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_remove_member_from_circle TO authenticated;
GRANT EXECUTE ON FUNCTION rpc_get_circle_with_members TO authenticated;
