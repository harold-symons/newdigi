-- ============================================================================
-- Optional Seed Data for Testing (LOCAL DEVELOPMENT ONLY)
-- ============================================================================
-- This migration creates test users and data for local development.
-- It's safe to run multiple times (idempotent).
-- 
-- WARNING: Do NOT run this on production!
-- To skip: Comment out or delete this file before deploying.
-- ============================================================================

-- Only run if we're in a development environment (has very few users)
DO $$
DECLARE
    v_user_count INT;
BEGIN
    SELECT COUNT(*) INTO v_user_count FROM users;
    
    -- Only seed if there are fewer than 5 users (likely dev environment)
    IF v_user_count < 5 THEN
        
        -- Create test users (if they don't exist)
        -- Note: These UUIDs should match actual auth.users entries
        -- In real usage, users are created via Supabase Auth signup
        
        INSERT INTO users (id, name, email, avatar_url, created_at, updated_at)
        VALUES 
            ('00000000-0000-0000-0000-000000000001', 'Alice Johnson', 'alice@example.com', NULL, NOW() - INTERVAL '30 days', NOW() - INTERVAL '30 days'),
            ('00000000-0000-0000-0000-000000000002', 'Bob Smith', 'bob@example.com', NULL, NOW() - INTERVAL '25 days', NOW() - INTERVAL '25 days'),
            ('00000000-0000-0000-0000-000000000003', 'Carol Williams', 'carol@example.com', NULL, NOW() - INTERVAL '20 days', NOW() - INTERVAL '20 days'),
            ('00000000-0000-0000-0000-000000000004', 'David Brown', 'david@example.com', NULL, NOW() - INTERVAL '15 days', NOW() - INTERVAL '15 days')
        ON CONFLICT (id) DO NOTHING;
        
        RAISE NOTICE 'Seed data: Created 4 test users (if they did not exist)';
        
        -- Note: To fully test, you would need to:
        -- 1. Sign up via the app (creates entry in auth.users and users table)
        -- 2. Create circles
        -- 3. Add members
        -- 4. Create and share posts
        --
        -- The seed users above are placeholders and won't work for auth
        -- unless you also create them in auth.users (via Supabase Auth API).
        
    ELSE
        RAISE NOTICE 'Seed data: Skipped (found % users, looks like prod/staging)', v_user_count;
    END IF;
END $$;

-- ============================================================================
-- Example Data Queries (Commented Out - Use for Manual Testing)
-- ============================================================================

-- Create a test circle (run as authenticated user):
-- SELECT * FROM rpc_create_circle('Friends', 'My close friends');

-- List all users to add as members:
-- SELECT id, name, email FROM users ORDER BY name;

-- Add members to a circle (replace UUIDs):
-- SELECT * FROM rpc_add_members_to_circle(
--     'your-circle-uuid'::uuid,
--     ARRAY[
--         'member-uuid-1'::uuid,
--         'member-uuid-2'::uuid
--     ]
-- );

-- Create a post (after uploading media):
-- SELECT * FROM rpc_create_post(
--     'https://your-project.supabase.co/storage/v1/object/public/post-media/your-user-id/photo.jpg',
--     'Check out this photo!'
-- );

-- Share post to circles:
-- SELECT * FROM rpc_share_post_to_circles(
--     'your-post-uuid'::uuid,
--     ARRAY['circle-uuid-1'::uuid, 'circle-uuid-2'::uuid]
-- );

-- Get your feed:
-- SELECT * FROM rpc_get_user_feed(20, 0);

-- Get posts in a specific circle:
-- SELECT * FROM rpc_get_circle_posts('circle-uuid'::uuid, 20, 0);

