# 🚀 Supabase Backend Setup Guide

Complete guide to set up and run the Supabase backend for the digi social media iOS app.

---

## 🎯 Current Status (2025-10-06)

**✅ Backend: 100% Complete** - All migrations, RLS policies, RPC functions, and storage are operational  
**✅ iOS: 60% Complete** - Auth + Circles fully functional with RPC integration  
**⚠️ iOS: Posts/Feed** - Backend ready, Swift implementation needed (models, service, views)

**What Works Right Now:**
- ✅ Email authentication (sign up, sign in, session management)
- ✅ Circles (create, list, update, delete with RPC functions)
- ✅ Members (add, remove, list contacts with search)

**What's Missing:**
- ❌ Media upload (no photo picker UI)
- ❌ Posts (backend complete, Swift implementation needed)
- ❌ Feed (backend complete, Swift implementation needed)

👉 **See `QUICK_START.md` for immediate testing** | **See `INTEGRATION_STATUS.md` for detailed breakdown**

---

## 📋 10-Step "Run It Now" Checklist

### ✅ Prerequisites
- [ ] Supabase account created at [supabase.com](https://supabase.com)
- [ ] Supabase CLI installed: `brew install supabase/tap/supabase`
- [ ] Git repository cloned locally
- [ ] Xcode installed (for iOS app)

### ✅ Backend Setup

**Step 1: Create Supabase Project**
```bash
# Go to https://app.supabase.com
# Click "New Project"
# Name: digi (or your choice)
# Region: Choose closest to you
# Database password: Create strong password (save it!)
# Plan: Free tier is fine for development
```

**Step 2: Get Your Credentials**
```bash
# In Supabase Dashboard:
# Go to Settings → API
# Copy:
#   - Project URL: https://xxxxx.supabase.co
#   - anon/public key: eyJhbGci...
```

**Step 3: Configure iOS App**
```bash
cd digi-ios/digi-ios

# Edit SupabaseConfig.plist (or create from example)
cat > SupabaseConfig.plist << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>SUPABASE_URL</key>
	<string>https://YOUR-PROJECT-ID.supabase.co</string>
	<key>SUPABASE_ANON_KEY</key>
	<string>YOUR-ANON-KEY-HERE</string>
</dict>
</plist>
EOF

# Replace YOUR-PROJECT-ID and YOUR-ANON-KEY-HERE with actual values
```

**Step 4: Link Local Project to Supabase**
```bash
cd /path/to/newdigi
supabase login
supabase link --project-ref YOUR-PROJECT-ID
```

**Step 5: Run Migrations**
```bash
# Apply all migrations to your Supabase database
supabase db push

# You should see:
# ✓ Applied migration 20251006110908_create_social_circles_schema.sql
# ✓ Applied migration 20251006112246_create_storage_buckets.sql
# ...and all others
```

**Step 6: Verify Database Setup**
```bash
# Option A: Using Supabase Dashboard
# Go to https://app.supabase.com/project/YOUR-PROJECT/editor
# Run smoke tests from supabase/tests/smoke.sql

# Option B: Using CLI
supabase db reset --linked  # Resets and reapplies all migrations
```

**Step 7: Enable Email Auth**
```bash
# In Supabase Dashboard:
# Go to Authentication → Providers
# Ensure Email is enabled
# Configure email templates if desired
```

**Step 8: Verify Storage Bucket**
```bash
# In Supabase Dashboard:
# Go to Storage
# You should see "post-media" bucket (public)
# Test: Upload a file to test/{your-user-id}/test.jpg
```

**Step 9: Build and Run iOS App**
```bash
# Open Xcode
open digi-ios/digi-ios.xcodeproj

# Select target device (simulator or real device)
# Press ⌘R to build and run
```

**Step 10: Test Core Flows**
```
1. Sign up with email/password
   ✅ Creates user in auth.users and users table
   
2. Create a circle
   ✅ Circle appears in "Your Circles"
   
3. Add members
   ✅ Select contacts and add to circle
   
4. Upload media (future feature)
   ✅ Will use post-media storage bucket
   
5. Create post (future feature)
   ✅ Will call rpc_create_post
   
6. Share to circle (future feature)
   ✅ Will call rpc_share_post_to_circles
   
7. View feed (future feature)
   ✅ Will call rpc_get_user_feed
```

---

## 📊 Database Schema

### Tables

#### `users`
Core user profiles (synced from Supabase Auth)
```sql
id            UUID PRIMARY KEY
name          TEXT NOT NULL
email         TEXT
avatar_url    TEXT
created_at    TIMESTAMPTZ
updated_at    TIMESTAMPTZ
```

#### `circles`
Private groups owned by users
```sql
id            UUID PRIMARY KEY
owner_id      UUID → users(id)
name          TEXT NOT NULL
description   TEXT
created_at    TIMESTAMPTZ
updated_at    TIMESTAMPTZ

UNIQUE (owner_id, name)  -- No duplicate names per user
```

#### `circle_memberships`
Many-to-many: Users ↔ Circles
```sql
user_id       UUID → users(id)
circle_id     UUID → circles(id)
added_by      UUID → users(id)
joined_at     TIMESTAMPTZ
role          TEXT (default: 'member')

PRIMARY KEY (user_id, circle_id)
```

#### `posts`
Media posts created by users
```sql
id            UUID PRIMARY KEY
owner_id      UUID → users(id)
media_url     TEXT NOT NULL
caption       TEXT
created_at    TIMESTAMPTZ
updated_at    TIMESTAMPTZ
```

#### `circle_posts`
Many-to-many: Posts ↔ Circles (sharing)
```sql
post_id       UUID → posts(id)
circle_id     UUID → circles(id)
shared_at     TIMESTAMPTZ

PRIMARY KEY (post_id, circle_id)
```

### Indexes
```sql
-- Users
idx_users_created_at
idx_users_email

-- Circles
idx_circles_owner_id
idx_circles_created_at

-- Memberships
idx_circle_memberships_user_id
idx_circle_memberships_circle_id
idx_circle_memberships_added_by

-- Posts
idx_posts_owner_id
idx_posts_created_at

-- Circle Posts
idx_circle_posts_post_id
idx_circle_posts_circle_id
```

---

## 🔒 Row Level Security (RLS) Policies

### Users Table
- **SELECT**: All authenticated users can view all users (for discovery)
- **INSERT**: Users can create their own record (via auth.uid())
- **UPDATE**: Users can only update their own record
- **DELETE**: No direct delete (handled by auth cascade)

### Circles Table
- **SELECT**: View circles you own OR are a member of
- **INSERT**: Can create circles (you become owner)
- **UPDATE**: Only owners can update
- **DELETE**: Only owners can delete

### Circle Memberships Table
- **SELECT**: View if you're the user, circle owner, or another member
- **INSERT**: Only circle owners can add members
- **DELETE**: Circle owners OR the member themselves can remove

### Posts Table
- **SELECT**: View your own posts OR posts shared to circles you belong to
- **INSERT**: Can create posts (you become owner)
- **UPDATE**: Only owners can update
- **DELETE**: Only owners can delete

### Circle Posts Table (Sharing)
- **SELECT**: View shares for circles you own or belong to
- **INSERT**: Post owners can share to circles they own or belong to
- **DELETE**: Post owners can unshare; circle owners can remove posts

### 🔍 Key RLS Pattern
All policies use `auth.uid()` to get current user:
```sql
-- Example: User can only update their own profile
CREATE POLICY "Users can update own profile"
ON users FOR UPDATE
USING (auth.uid() = id);

-- Example: View circles you own or are member of
CREATE POLICY "Users can view their circles"
ON circles FOR SELECT
USING (
    auth.uid() = owner_id 
    OR EXISTS (
        SELECT 1 FROM circle_memberships 
        WHERE circle_id = circles.id 
        AND user_id = auth.uid()
    )
);
```

---

## 🔧 RPC Functions

All RPC functions use `SECURITY INVOKER` (RLS policies apply) and validate `auth.uid()`.

### Circles

#### `rpc_list_contacts(p_limit, p_offset, p_search)`
Lists users (excluding self) with optional search.
```sql
SELECT * FROM rpc_list_contacts(36, 0, 'Alice');
-- Returns up to 36 users with 'Alice' in name
```

#### `rpc_list_circles()`
Lists your circles with member counts.
```sql
SELECT * FROM rpc_list_circles();
-- Returns: id, owner_id, name, description, member_count, timestamps
```

#### `rpc_create_circle(p_name, p_description)`
Creates a circle you own.
```sql
SELECT * FROM rpc_create_circle('Friends', 'My close friends');
-- Validates: name 2-30 chars, no duplicates
```

#### `rpc_update_circle(p_circle_id, p_name, p_description)`
Updates circle (owner only).
```sql
SELECT * FROM rpc_update_circle(
    'uuid-here'::uuid, 
    'Best Friends', 
    'Updated description'
);
```

#### `rpc_delete_circle(p_circle_id)`
Deletes circle (owner only).
```sql
SELECT * FROM rpc_delete_circle('uuid-here'::uuid);
-- Cascades: Deletes memberships and post shares
```

#### `rpc_list_circle_members(p_circle_id)`
Lists members of a circle (if you have access).
```sql
SELECT * FROM rpc_list_circle_members('uuid-here'::uuid);
-- Returns user records
```

#### `rpc_add_member_to_circle(p_circle_id, p_user_id, p_role)`
Adds one member (owner only).
```sql
SELECT * FROM rpc_add_member_to_circle(
    'circle-id'::uuid,
    'user-id'::uuid,
    'member'
);
```

#### `rpc_add_members_to_circle(p_circle_id, p_user_ids, p_role)`
Batch add members (owner only).
```sql
SELECT * FROM rpc_add_members_to_circle(
    'circle-id'::uuid,
    ARRAY['user1'::uuid, 'user2'::uuid],
    'member'
);
-- Returns: added_count, skipped_count, errors[]
```

#### `rpc_remove_member_from_circle(p_circle_id, p_user_id)`
Removes member (owner or self can remove).
```sql
SELECT * FROM rpc_remove_member_from_circle(
    'circle-id'::uuid,
    'user-id'::uuid
);
```

### Posts

#### `rpc_create_post(p_media_url, p_caption)`
Creates a post.
```sql
SELECT * FROM rpc_create_post(
    'https://project.supabase.co/storage/v1/object/public/post-media/user-id/photo.jpg',
    'Check out this photo!'
);
```

#### `rpc_update_post(p_post_id, p_caption)`
Updates post caption (owner only).
```sql
SELECT * FROM rpc_update_post('post-id'::uuid, 'New caption');
```

#### `rpc_delete_post(p_post_id)`
Deletes post (owner only).
```sql
SELECT * FROM rpc_delete_post('post-id'::uuid);
```

#### `rpc_share_post_to_circles(p_post_id, p_circle_ids)`
Shares post to multiple circles.
```sql
SELECT * FROM rpc_share_post_to_circles(
    'post-id'::uuid,
    ARRAY['circle1'::uuid, 'circle2'::uuid]
);
-- Returns: circle_id, success, error for each
```

#### `rpc_unshare_post_from_circle(p_post_id, p_circle_id)`
Removes post from circle (owner only).
```sql
SELECT * FROM rpc_unshare_post_from_circle(
    'post-id'::uuid,
    'circle-id'::uuid
);
```

#### `rpc_get_user_feed(p_limit, p_offset)`
Gets feed from circles you belong to.
```sql
SELECT * FROM rpc_get_user_feed(20, 0);
-- Returns: posts with owner info, circle info
```

#### `rpc_get_circle_posts(p_circle_id, p_limit, p_offset)`
Gets posts in a specific circle.
```sql
SELECT * FROM rpc_get_circle_posts('circle-id'::uuid, 20, 0);
```

#### `rpc_get_user_posts(p_limit, p_offset)`
Gets your own posts.
```sql
SELECT * FROM rpc_get_user_posts(20, 0);
-- Returns: posts with shared_circle_count
```

---

## 📦 Storage

### Bucket: `post-media` (Public)

**Structure:**
```
post-media/
  {user_id}/
    photo-1.jpg
    video-1.mp4
```

**Policies:**
- **Upload**: Authenticated users can upload to their own folder
- **Update**: Users can update their own files
- **Delete**: Users can delete their own files
- **Read**: Public (anyone can view via URL)

**Usage in Swift:**
```swift
// 1. Upload media
let filePath = "\(userId)/photo-\(UUID()).jpg"
supabase.storage.from("post-media").upload(filePath, data)

// 2. Get public URL
let url = supabase.storage.from("post-media").getPublicUrl(filePath)

// 3. Create post with URL
let post = try await rpc_create_post(url, "My caption")
```

**Helper Function:**
```sql
SELECT get_post_media_url('user-id/photo.jpg');
-- Returns: https://project.supabase.co/storage/v1/object/public/post-media/user-id/photo.jpg
```

---

## 🐛 Common RLS Errors & Fixes

### Error: "new row violates row-level security policy"
**Cause:** Trying to insert with wrong owner_id or missing auth

**Fix:**
```sql
-- Check authentication
SELECT auth.uid();  -- Must return UUID, not NULL

-- Ensure owner_id matches auth.uid()
INSERT INTO circles (owner_id, name)
VALUES (auth.uid(), 'My Circle');  -- ✅ Correct
-- NOT: VALUES ('some-other-id', ...)  -- ❌ Wrong
```

### Error: "permission denied for table circles"
**Cause:** Querying without auth or missing RLS policy

**Fix:**
```sql
-- Verify you're authenticated
SELECT auth.uid();

-- Check if RLS is enabled
SELECT tablename, rowsecurity 
FROM pg_tables 
WHERE schemaname = 'public' AND tablename = 'circles';
-- rowsecurity should be 't' (true)

-- Check policies exist
SELECT * FROM pg_policies 
WHERE schemaname = 'public' AND tablename = 'circles';
```

### Error: "function rpc_list_circles() does not exist"
**Cause:** Migrations not applied

**Fix:**
```bash
# Run migrations
supabase db push

# Or verify in dashboard
# SQL Editor → Run: SELECT * FROM rpc_list_circles();
```

### Error: "Cannot read properties of null (reading 'accessToken')"
**Cause:** User not authenticated in Swift app

**Fix:**
```swift
// Ensure SessionManager has session
guard let session = SessionManager.shared.currentSession else {
    throw CirclesError.unauthorized
}

// Use session.accessToken in Authorization header
request.addValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
```

---

## 🧪 Testing

### 1. SQL Console (Supabase Dashboard)
Go to SQL Editor and run queries from `supabase/tests/smoke.sql`

### 2. Swift App Testing
```bash
# Build and run
open digi-ios/digi-ios.xcodeproj
# Press ⌘R

# Check Xcode console for:
# ✅ Successful API calls
# ❌ Error messages with details
```

### 3. Supabase Logs
```
Dashboard → Logs → API Logs
- See all requests/responses
- Check for 401/403 errors
- Verify RPC calls
```

---

## 📁 Project Structure

```
newdigi/
├── digi-ios/                      # Swift iOS app
│   └── digi-ios/
│       ├── Features/
│       │   ├── Auth/              # Email auth
│       │   └── Circles/           # Circles feature
│       └── SupabaseConfig.plist   # Credentials (gitignored)
│
├── supabase/
│   ├── config.toml                # Supabase CLI config
│   ├── migrations/                # Database migrations
│   │   ├── 20251006110908_create_social_circles_schema.sql
│   │   ├── 20251006120001_fix_rpc_functions.sql
│   │   ├── 20251006130000_add_missing_user_columns.sql
│   │   ├── 20251006130001_add_post_rpc_functions.sql
│   │   ├── 20251006130002_create_storage_bucket_and_policies.sql
│   │   └── 20251006999999_optional_seed_data.sql
│   └── tests/
│       └── smoke.sql              # Smoke tests
│
├── docs/
│   └── backend.md                 # This file
│
├── .gitignore                     # Includes SupabaseConfig.plist
└── README.md
```

---

## 🔄 Migration Order

Migrations run in filename order:
1. `20251006110908` - Base schema (users, circles, memberships, posts, circle_posts)
2. `20251006112246` - Storage buckets (older, may conflict)
3. `20251006112440` - Fix existing schema (indexes)
4. `20251006113922` - Add RLS policies
5. `20251006115943` - RPC app actions (older version)
6. `20251006120000` - (Empty file, can be deleted)
7. `20251006120001` - Fix RPC functions (drops and recreates circles RPCs)
8. `20251006130000` - **NEW**: Add email, avatar_url to users
9. `20251006130001` - **NEW**: Post RPC functions
10. `20251006130002` - **NEW**: Storage bucket + policies
11. `20251006999999` - **OPTIONAL**: Seed data (local dev only)

**Note:** If you get conflicts, you can:
- Delete old migrations (120000, 115943, 112246) if they've already run
- Or start fresh with `supabase db reset`

---

## 🚨 Production Checklist

Before deploying to production:

- [ ] Change `.env` values to production Supabase project
- [ ] Remove or comment out seed migration (`999999_optional_seed_data.sql`)
- [ ] Enable email confirmation in Supabase Auth settings
- [ ] Set up custom SMTP for email (not Supabase's default)
- [ ] Review and tighten RLS policies if needed
- [ ] Set up database backups (automatic on paid plans)
- [ ] Monitor logs for suspicious activity
- [ ] Set storage limits in Supabase dashboard
- [ ] Test all flows end-to-end
- [ ] Update `SupabaseConfig.plist` with production URL/key
- [ ] Ensure `SupabaseConfig.plist` is in `.gitignore`

---

## 🛠 Troubleshooting

### "Migration conflicts" error
```bash
# Reset database (WARNING: Deletes all data)
supabase db reset --linked

# Or delete conflicting migration files and push
rm supabase/migrations/20251006120000_circles_rpc_functions.sql
supabase db push
```

### "Invalid project ref" when linking
```bash
# Get project ref from dashboard URL:
# https://app.supabase.com/project/YOUR-PROJECT-REF/...

supabase link --project-ref YOUR-PROJECT-REF
```

### Swift app can't connect
```swift
// Verify SupabaseConfig.plist exists and has correct values
// Check: File → Add Files to "digi-ios"
// Ensure target is checked

// Test in terminal:
cat digi-ios/digi-ios/SupabaseConfig.plist
// Should show your URL and key
```

### Storage upload fails
```bash
# Check bucket exists
# Dashboard → Storage → Should see "post-media"

# Check bucket is public
# Storage → post-media → Settings → Public bucket: ON

# Verify policies
# SQL Editor: SELECT * FROM pg_policies WHERE tablename = 'objects';
```

---

## 📚 Additional Resources

- [Supabase Docs](https://supabase.com/docs)
- [RLS Deep Dive](https://supabase.com/docs/guides/auth/row-level-security)
- [Storage Guide](https://supabase.com/docs/guides/storage)
- [Swift Client Docs](https://github.com/supabase-community/supabase-swift)

---

## 🎉 Success!

If you've completed all steps, you should be able to:

✅ Sign up/in with email+password  
✅ Create circles  
✅ Add members to circles  
✅ View circles with member counts  
✅ Update/delete circles  
✅ Upload media to storage (via Supabase client)  
✅ Create posts with media URLs  
✅ Share posts to circles  
✅ View feed of posts from your circles  

**Next Steps:**
1. Implement Posts UI in Swift
2. Implement Feed UI in Swift
3. Add image picker and upload
4. Add real-time updates (Supabase Realtime)
5. Add push notifications

---

**Questions or issues?** Check:
1. Supabase Dashboard Logs
2. Xcode console output
3. `supabase/tests/smoke.sql` - run each test manually
4. This documentation - search for error messages

**Happy coding! 🚀**

