# ⚡ Quick Start - Digi iOS App

## 🎯 What Currently Works

✅ **Email Authentication** - Sign up and sign in  
✅ **Circles** - Create, list, update, delete  
✅ **Members** - Add/remove contacts to/from circles  
✅ **Backend** - All RPC functions ready (including posts/feed)

## 🚀 Run in 3 Steps

### 1. Verify Configuration

The app is already configured with production Supabase credentials in `digi-ios/digi-ios/SupabaseConfig.plist` (gitignored).

```bash
# Optional: Verify credentials are present
cat digi-ios/digi-ios/SupabaseConfig.plist | grep -E "(SUPABASE_URL|ANON_KEY)"
```

### 2. Apply Migrations (if not already done)

```bash
cd /Users/jason/digi_project/newdigi

# Link to remote project (already done)
supabase link --project-ref uwwnbpkeukltxxuddmcy

# Push migrations (requires DB password in environment)
# User will run: export SUPABASE_DB_PASSWORD="your-password"
# Then: supabase db push
```

### 3. Run in Xcode

```bash
# Open project
open digi-ios/digi-ios.xcodeproj

# Select iPhone 15 Pro simulator
# Press ⌘R to build and run
```

## 📱 Test Flow

1. **Sign Up**
   - Email: `test@example.com`
   - Password: `password123`
   - Name: `Test User`

2. **Create Circle**
   - Tap "Create Circle" button
   - Enter name: `My Circle`
   - Tap Create

3. **Add Members**
   - View contacts list (other registered users)
   - Select contacts
   - Add to your circle

4. **Verify**
   - See circle with member count
   - Tap circle to view members

## 🔧 Troubleshooting

### "Configuration missing" error
- Verify `SupabaseConfig.plist` exists in `digi-ios/digi-ios/`
- Check that URL and key are present

### "Authentication required" error
- Sign in first before accessing circles
- Check Supabase dashboard for user accounts

### Empty contacts list
- Create multiple user accounts to see contacts
- Users can only see other users (not themselves)

### RPC function errors
- Ensure migrations are applied: `supabase db push`
- Check Supabase logs in dashboard

## 📊 Current Limitations

- ❌ **Posts/Feed** - Backend ready, Swift implementation missing
- ❌ **Media Upload** - No UI for photo selection/upload
- ✅ **Auth + Circles** - Fully functional

## 🔗 More Information

- **Full Setup**: See `docs/backend.md`
- **Integration Status**: See `INTEGRATION_STATUS.md`
- **API Documentation**: See `API_OPERATIONS_MAPPING.md`
- **Migrations**: See `supabase/migrations/`

## 🧪 Verify Backend

```sql
-- Run in Supabase SQL Editor:
-- https://app.supabase.com/project/uwwnbpkeukltxxuddmcy/sql

-- Check your user ID
SELECT auth.uid();

-- List your circles
SELECT * FROM rpc_list_circles();

-- List contacts
SELECT * FROM rpc_list_contacts(10, 0, NULL);

-- Test create circle
SELECT * FROM rpc_create_circle('Test Circle', 'Description');
```

## 📞 Support

- **Backend Issues**: Check `supabase/tests/smoke.sql` for test queries
- **iOS Issues**: Check Xcode console for error messages
- **RLS Issues**: Check Supabase Dashboard → Logs → API Logs

