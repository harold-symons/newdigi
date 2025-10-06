-- ============================================================================
-- CIRCLES iOS APP - RPC FUNCTIONS
-- ============================================================================
-- This migration creates PostgreSQL RPC functions that match the exact
-- operations called by the Swift iOS app (CirclesService.swift).
--
-- All functions use SECURITY INVOKER to respect RLS policies.
-- Permissions are validated using auth.uid().
-- ============================================================================

-- ============================================================================
-- FUNCTION: rpc_list_contacts
-- ============================================================================
-- Matches: CirclesService.listContacts(limit:offset:search:)
-- Lists users (contacts) with pagination and optional search filter
-- Excludes the current user from results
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
-- Matches: CirclesService.listCircles()
-- Returns circles owned by the current user with member counts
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
-- Matches: CirclesService.createCircle(name:)
-- Creates a new circle owned by the current user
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
-- Matches: CirclesService.updateCircle(id:name:)
-- Updates a circle's name (only owner can update)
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
-- Matches: CirclesService.deleteCircle(id:)
-- Deletes a circle (only owner can delete)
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
-- Matches: CirclesService.listMembers(circleID:)
-- Returns all members of a circle (owner or members can view)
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
-- Matches: CirclesService.addMembership(circleID:contactID:)
-- Adds a single member to a circle (only owner can add)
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
-- Matches: CirclesService.addMemberships(circleID:contactIDs:)
-- Adds multiple members to a circle in batch (only owner can add)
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
-- Matches: CirclesService.removeMembership(circleID:contactID:)
-- Removes a member from a circle (owner can remove, or user can remove themselves)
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
-- Additional helper function to get circle details with member list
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

-- ============================================================================
-- EXAMPLE USAGE (COMMENTED OUT - FOR REFERENCE)
-- ============================================================================

/*
-- Example 1: List contacts with search
SELECT * FROM rpc_list_contacts(36, 0, 'john');

-- Example 2: List all circles for current user
SELECT * FROM rpc_list_circles();

-- Example 3: Create a new circle
SELECT * FROM rpc_create_circle('Family', 'My close family members');

-- Example 4: Update a circle
SELECT * FROM rpc_update_circle(
    '12345678-1234-1234-1234-123456789012'::uuid,
    'Close Family',
    'Updated description'
);

-- Example 5: Add a single member to a circle
SELECT * FROM rpc_add_member_to_circle(
    '12345678-1234-1234-1234-123456789012'::uuid,
    '87654321-4321-4321-4321-210987654321'::uuid
);

-- Example 6: Add multiple members to a circle
SELECT * FROM rpc_add_members_to_circle(
    '12345678-1234-1234-1234-123456789012'::uuid,
    ARRAY[
        '87654321-4321-4321-4321-210987654321'::uuid,
        '11111111-1111-1111-1111-111111111111'::uuid,
        '22222222-2222-2222-2222-222222222222'::uuid
    ]::uuid[]
);

-- Example 7: List members of a circle
SELECT * FROM rpc_list_circle_members('12345678-1234-1234-1234-123456789012'::uuid);

-- Example 8: Remove a member from a circle
SELECT * FROM rpc_remove_member_from_circle(
    '12345678-1234-1234-1234-123456789012'::uuid,
    '87654321-4321-4321-4321-210987654321'::uuid
);

-- Example 9: Delete a circle
SELECT * FROM rpc_delete_circle('12345678-1234-1234-1234-123456789012'::uuid);

-- Example 10: Get circle with members (detailed view)
SELECT * FROM rpc_get_circle_with_members('12345678-1234-1234-1234-123456789012'::uuid);

-- Example 11: Test error handling - try to create circle without auth
-- This should fail with 'Authentication required'
SELECT * FROM rpc_create_circle('Test Circle');

-- Example 12: Test duplicate prevention
-- First create a circle
SELECT * FROM rpc_create_circle('My Circle');
-- Try to create another with the same name (should fail)
SELECT * FROM rpc_create_circle('My Circle');
*/

