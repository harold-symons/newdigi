# 🚀 Quick Start: RPC Functions

## Apply the Migration (5 minutes)

### Option 1: Supabase CLI (Recommended)

```bash
cd /Users/jason/digi_project/newdigi

# Make sure you're logged in
supabase login

# Link to your project (if not already linked)
supabase link --project-ref uwwnbpkeukltxxuddmcy

# Run the migration
supabase db push
```

### Option 2: Supabase Dashboard

1. Go to [Supabase Dashboard](https://app.supabase.com)
2. Select your project: `uwwnbpkeukltxxuddmcy`
3. Go to **SQL Editor** (left sidebar)
4. Click **New Query**
5. Copy contents of `supabase/migrations/20251006120000_circles_rpc_functions.sql`
6. Paste and click **Run**

---

## Test It Works (2 minutes)

### In Supabase SQL Editor

```sql
-- 1. Check you're authenticated
SELECT auth.uid();
-- Should return your user UUID

-- 2. Test list contacts (should return empty array or users)
SELECT * FROM rpc_list_contacts(10, 0, NULL);

-- 3. Test create circle
SELECT * FROM rpc_create_circle('Test Circle', 'This is a test');
-- Should return the new circle

-- 4. Test list your circles
SELECT * FROM rpc_list_circles();
-- Should show your circles with member counts

-- 5. Test error handling
SELECT * FROM rpc_create_circle('A');
-- Should fail with: "Circle name must be at least 2 characters"
```

---

## Update Swift Code (10 minutes)

### Step 1: Add RPC Helper Method

Add to `CirclesService.swift`:

```swift
// MARK: - RPC Helper

private func callRPC<T: Decodable>(
    _ functionName: String,
    parameters: [String: Any] = [:],
    accessToken: String? = nil
) async throws -> T {
    let url = baseURL.appendingPathComponent("rest/v1/rpc/\(functionName)")
    var request = makeRequest(url: url, method: "POST", accessToken: accessToken)
    request.httpBody = try JSONSerialization.data(withJSONObject: parameters)
    
    let (data, _) = try await perform(request: request)
    return try decoder.decode(T.self, from: data)
}
```

### Step 2: Update listCircles()

Replace the existing method:

```swift
func listCircles() async throws -> [Circle] {
    guard let session = SessionManager.shared.currentSession else {
        throw CirclesError.unauthorized
    }
    
    return try await callRPC(
        "rpc_list_circles",
        parameters: [:],
        accessToken: session.accessToken
    )
}
```

### Step 3: Update createCircle()

Replace the existing method:

```swift
func createCircle(name: String) async throws -> Circle {
    guard let session = SessionManager.shared.currentSession else {
        throw CirclesError.unauthorized
    }
    
    return try await callRPC(
        "rpc_create_circle",
        parameters: ["p_name": name],
        accessToken: session.accessToken
    )
}
```

### Step 4: Update addMemberships()

Replace the existing method:

```swift
struct BatchAddResult: Decodable {
    let addedCount: Int
    let skippedCount: Int
    let errors: [String]
    
    enum CodingKeys: String, CodingKey {
        case addedCount = "added_count"
        case skippedCount = "skipped_count"
        case errors
    }
}

func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws {
    guard let session = SessionManager.shared.currentSession else {
        throw CirclesError.unauthorized
    }
    
    let result: [BatchAddResult] = try await callRPC(
        "rpc_add_members_to_circle",
        parameters: [
            "p_circle_id": circleID.uuidString,
            "p_user_ids": contactIDs.map { $0.uuidString }
        ],
        accessToken: session.accessToken
    )
    
    // Handle batch result
    if let first = result.first, !first.errors.isEmpty {
        print("Some members failed: \(first.errors)")
        // Optionally throw error if any failed
    }
}
```

---

## Test in iOS App (5 minutes)

1. Build and run the app
2. Sign in
3. Try creating a circle
4. Try adding members
5. Check Xcode console for any errors

---

## Rollback (if needed)

If something goes wrong:

```sql
-- Drop all RPC functions
DROP FUNCTION IF EXISTS rpc_list_contacts;
DROP FUNCTION IF EXISTS rpc_list_circles;
DROP FUNCTION IF EXISTS rpc_create_circle;
DROP FUNCTION IF EXISTS rpc_update_circle;
DROP FUNCTION IF EXISTS rpc_delete_circle;
DROP FUNCTION IF EXISTS rpc_list_circle_members;
DROP FUNCTION IF EXISTS rpc_add_member_to_circle;
DROP FUNCTION IF EXISTS rpc_add_members_to_circle;
DROP FUNCTION IF EXISTS rpc_remove_member_from_circle;
DROP FUNCTION IF EXISTS rpc_get_circle_with_members;
```

Then restore your Swift code to use REST API calls.

---

## Common Errors & Fixes

### Error: "function rpc_list_circles does not exist"
**Fix:** Migration didn't run. Check Supabase SQL Editor for errors.

### Error: "permission denied for function rpc_list_circles"
**Fix:** Grant statements didn't run. Execute:
```sql
GRANT EXECUTE ON FUNCTION rpc_list_circles TO authenticated;
```

### Error: "Authentication required"
**Fix:** Check that access token is being sent:
```swift
request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
```

### Error: "Circle name must be at least 2 characters"
**Fix:** This is expected! Validation is working. Use longer names.

---

## Next Steps

Once circles are working with RPC:

1. ✅ Migrate all circle operations to RPC
2. Create post operations RPC functions
3. Create feed operations RPC functions
4. Remove old REST API code
5. Update documentation

---

## Performance Comparison

Test query performance:

```sql
-- Check RPC function stats
SELECT 
    funcname,
    calls,
    total_time,
    mean_exec_time
FROM pg_stat_user_functions
WHERE funcname LIKE 'rpc_%'
ORDER BY mean_exec_time DESC;
```

---

## Full Documentation

- **Migration Guide:** `digi-ios/RPC_MIGRATION_GUIDE.md`
- **API Mapping:** `API_OPERATIONS_MAPPING.md`
- **Implementation Summary:** `RPC_IMPLEMENTATION_SUMMARY.md`
- **SQL Migration:** `supabase/migrations/20251006120000_circles_rpc_functions.sql`

---

## Success Checklist

- [ ] Migration applied successfully
- [ ] Test queries work in SQL Editor
- [ ] RPC helper added to Swift
- [ ] `listCircles()` updated to use RPC
- [ ] `createCircle()` updated to use RPC
- [ ] `addMemberships()` updated to use RPC
- [ ] iOS app builds without errors
- [ ] Circles load correctly
- [ ] Can create new circles
- [ ] Can add members to circles
- [ ] Error messages display correctly

---

**Total Time:** ~30 minutes from start to finish

**Status:** Ready to apply! 🎉

