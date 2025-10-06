# 🧪 Testing RPC Functions

## ✅ Migration Successfully Applied!

The RPC functions have been successfully deployed to your Supabase database. Here's what was fixed:

### Problem
- The existing migration had conflicting function parameter names (`name` vs `p_name`)
- PostgreSQL doesn't allow changing parameter names with `CREATE OR REPLACE FUNCTION`

### Solution
- Created `20251006120001_fix_rpc_functions.sql` that:
  1. Drops all conflicting functions first
  2. Recreates them with consistent `p_` parameter naming convention
  3. Grants execute permissions to authenticated users

---

## Test the Functions

### Option 1: Supabase SQL Editor (Recommended)

Go to your Supabase dashboard → SQL Editor and run:

```sql
-- 1. Test list circles (should return your circles)
SELECT * FROM rpc_list_circles();

-- 2. Test create a circle
SELECT * FROM rpc_create_circle('Test Circle', 'This is a test');

-- 3. Test list contacts (returns other users)
SELECT * FROM rpc_list_contacts(10, 0, NULL);

-- 4. Test error handling (should fail with clear message)
SELECT * FROM rpc_create_circle('A', NULL); 
-- Expected: "Circle name must be at least 2 characters"
```

### Option 2: Node.js Test Script

1. Create `.env.local` file:
```bash
# Copy from your iOS app's SupabaseConfig.plist
NEXT_PUBLIC_SUPABASE_URL=https://uwwnbpkeukltxxuddmcy.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key-here
```

2. Run the test script:
```bash
node test-rpc-functions.js
```

### Option 3: Test from iOS App

The Swift app can now use the RPC functions. See the migration guide in `digi-ios/RPC_MIGRATION_GUIDE.md` for implementation details.

---

## Functions Available

| Function | Purpose |
|----------|---------|
| `rpc_list_contacts(p_limit, p_offset, p_search)` | List users with search |
| `rpc_list_circles()` | List user's circles with member counts |
| `rpc_create_circle(p_name, p_description)` | Create new circle |
| `rpc_update_circle(p_circle_id, p_name, p_description)` | Update circle |
| `rpc_delete_circle(p_circle_id)` | Delete circle |
| `rpc_list_circle_members(p_circle_id)` | Get circle members |
| `rpc_add_member_to_circle(p_circle_id, p_user_id)` | Add single member |
| `rpc_add_members_to_circle(p_circle_id, p_user_ids[])` | Add multiple members |
| `rpc_remove_member_from_circle(p_circle_id, p_user_id)` | Remove member |
| `rpc_get_circle_with_members(p_circle_id)` | Get full circle details |

---

## What's Next

1. **Test in SQL Editor** - Verify functions work
2. **Update iOS App** - Implement RPC calls in `CirclesService.swift`
3. **Create Post Functions** - Similar RPC functions for posts
4. **Create Feed Functions** - RPC for getting user feeds

---

## Troubleshooting

### "function does not exist" error
- Make sure migration was applied: Check Supabase Dashboard → Database → Migrations

### "Authentication required" error  
- You need to be signed in. Test with a valid user session.

### "Circle name must be..." errors
- These are validation errors - the functions are working correctly!

---

## Files Created/Modified

- ✅ Deleted: `20251006120000_circles_rpc_functions.sql` (had conflicts)
- ✅ Created: `20251006120001_fix_rpc_functions.sql` (fixed version)
- ✅ Status: Migration successfully applied to Supabase

The RPC functions are now live and ready to use! 🎉
