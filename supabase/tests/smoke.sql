-- ============================================================================
-- Smoke Tests for Supabase Backend
-- ============================================================================
-- Run these queries in Supabase SQL Editor to verify everything works.
-- Make sure you're authenticated (logged in) before running.
-- ============================================================================

-- ============================================================================
-- 1. Check Authentication
-- ============================================================================

-- This should return your user UUID
SELECT auth.uid() AS my_user_id;
-- Expected: Returns a UUID (e.g., 550e8400-e29b-41d4-a716-446655440000)
-- If NULL, you're not authenticated


-- ============================================================================
-- 2. Verify User Record Exists
-- ============================================================================

-- Check if your user record exists in users table
SELECT id, name, email, created_at 
FROM users 
WHERE id = auth.uid();
-- Expected: Returns 1 row with your user data
-- If empty, the signup process didn't create the user record


-- ============================================================================
-- 3. Test RPC: List Contacts
-- ============================================================================

-- List other users (potential contacts)
SELECT * FROM rpc_list_contacts(10, 0, NULL);
-- Expected: Returns up to 10 users, excluding yourself
-- If empty, you're the only user (create more test accounts)


-- Search for specific user
SELECT * FROM rpc_list_contacts(10, 0, 'Alice');
-- Expected: Returns users with 'Alice' in their name


-- ============================================================================
-- 4. Test RPC: Create Circle
-- ============================================================================

-- Create a test circle
SELECT * FROM rpc_create_circle('Test Circle', 'This is a test circle');
-- Expected: Returns the created circle with ID, owner_id, name, etc.
-- Save the circle ID for next tests!

-- Try to create duplicate (should fail)
-- SELECT * FROM rpc_create_circle('Test Circle', 'Duplicate name');
-- Expected: Error "A circle with this name already exists"

-- Try invalid name (should fail)
-- SELECT * FROM rpc_create_circle('A', 'Too short');
-- Expected: Error "Circle name must be at least 2 characters"


-- ============================================================================
-- 5. Test RPC: List Circles
-- ============================================================================

-- List your circles with member counts
SELECT * FROM rpc_list_circles();
-- Expected: Returns all circles you own, with member_count
-- The circle you just created should show member_count = 0


-- ============================================================================
-- 6. Test RPC: Add Members to Circle
-- ============================================================================

-- First, get some user IDs to add
-- SELECT id, name FROM users WHERE id != auth.uid() LIMIT 3;

-- Add multiple members (replace UUIDs with actual user IDs)
/*
SELECT * FROM rpc_add_members_to_circle(
    'your-circle-id-here'::uuid,
    ARRAY[
        'user-id-1'::uuid,
        'user-id-2'::uuid
    ]
);
*/
-- Expected: Returns added_count, skipped_count, errors[]


-- ============================================================================
-- 7. Test RPC: List Circle Members
-- ============================================================================

-- List members of your circle (replace UUID)
-- SELECT * FROM rpc_list_circle_members('your-circle-id-here'::uuid);
-- Expected: Returns users you added


-- ============================================================================
-- 8. Test RPC: Update Circle
-- ============================================================================

-- Update circle name (replace UUID)
-- SELECT * FROM rpc_update_circle('your-circle-id-here'::uuid, 'Updated Name', 'Updated description');
-- Expected: Returns updated circle


-- ============================================================================
-- 9. Test Storage: Upload Media
-- ============================================================================

-- You can't test this directly in SQL - use the Supabase Dashboard or app
-- Go to Storage > post-media bucket
-- Upload a file to a folder named with your user ID
-- Example path: {your-user-id}/test-photo.jpg

-- After uploading, verify with:
/*
SELECT * 
FROM storage.objects 
WHERE bucket_id = 'post-media' 
  AND (storage.foldername(name))[1] = auth.uid()::text;
*/
-- Expected: Returns your uploaded file(s)


-- ============================================================================
-- 10. Test RPC: Create Post
-- ============================================================================

-- Create a post with uploaded media URL
-- Replace with actual URL from storage upload
/*
SELECT * FROM rpc_create_post(
    'https://your-project.supabase.co/storage/v1/object/public/post-media/your-user-id/test-photo.jpg',
    'My first test post!'
);
*/
-- Expected: Returns created post with ID, owner_id, media_url, caption


-- ============================================================================
-- 11. Test RPC: Share Post to Circles
-- ============================================================================

-- Share your post to circles (replace UUIDs)
/*
SELECT * FROM rpc_share_post_to_circles(
    'your-post-id'::uuid,
    ARRAY['circle-id-1'::uuid, 'circle-id-2'::uuid]
);
*/
-- Expected: Returns circle_id, success, error for each circle


-- ============================================================================
-- 12. Test RPC: Get User Feed
-- ============================================================================

-- Get your feed of posts from circles you're in
SELECT * FROM rpc_get_user_feed(20, 0);
-- Expected: Returns posts shared to circles you own or belong to
-- Includes post details, owner info, circle info


-- ============================================================================
-- 13. Test RPC: Get Circle Posts
-- ============================================================================

-- Get all posts in a specific circle (replace UUID)
-- SELECT * FROM rpc_get_circle_posts('your-circle-id'::uuid, 20, 0);
-- Expected: Returns all posts shared to that circle


-- ============================================================================
-- 14. Test RPC: Get User Posts
-- ============================================================================

-- Get your own posts
SELECT * FROM rpc_get_user_posts(20, 0);
-- Expected: Returns posts you created, with shared_circle_count


-- ============================================================================
-- 15. Test RPC: Delete/Cleanup
-- ============================================================================

-- Remove member from circle (replace UUIDs)
-- SELECT * FROM rpc_remove_member_from_circle('circle-id'::uuid, 'user-id'::uuid);
-- Expected: Returns true if successful

-- Unshare post from circle (replace UUIDs)
-- SELECT * FROM rpc_unshare_post_from_circle('post-id'::uuid, 'circle-id'::uuid);
-- Expected: Returns true if successful

-- Delete post (replace UUID)
-- SELECT * FROM rpc_delete_post('post-id'::uuid);
-- Expected: Returns true if successful

-- Delete circle (replace UUID)
-- SELECT * FROM rpc_delete_circle('circle-id'::uuid);
-- Expected: Returns true if successful


-- ============================================================================
-- 16. Test RLS: Verify Policies Work
-- ============================================================================

-- Try to view another user's private circle (should return empty)
-- This would only work if you're a member
SELECT * FROM circles WHERE owner_id != auth.uid();
-- Expected: Empty or only circles you're a member of (via RLS)

-- Verify you can only see your own user record for UPDATE
UPDATE users SET name = name WHERE id != auth.uid();
-- Expected: 0 rows affected (RLS prevents updating other users)


-- ============================================================================
-- Summary Checklist
-- ============================================================================

/*
✅ All tests passing:
[ ] auth.uid() returns your UUID
[ ] Your user record exists
[ ] Can list contacts (other users)
[ ] Can create circles
[ ] Can list your circles
[ ] Can add members to circles
[ ] Can list circle members
[ ] Can update circles
[ ] Can upload media to storage
[ ] Can create posts with media URLs
[ ] Can share posts to circles
[ ] Can view your feed
[ ] Can view posts in a circle
[ ] Can view your own posts
[ ] Can delete posts/circles
[ ] RLS policies prevent unauthorized access

If any test fails, check:
1. Are you authenticated? (auth.uid() returns UUID)
2. Did migrations run successfully?
3. Are there any errors in Supabase logs?
4. Do you have the correct UUIDs?
*/

