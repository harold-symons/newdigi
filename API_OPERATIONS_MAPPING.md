# 📋 API Operations Mapping

## Swift iOS App ↔ PostgreSQL RPC Functions

This document maps every operation in `CirclesService.swift` to its corresponding PostgreSQL RPC function.

---

## Operations Overview

| # | Swift Method | SQL RPC Function | HTTP Method | Endpoint |
|---|--------------|------------------|-------------|----------|
| 1 | `listContacts()` | `rpc_list_contacts()` | POST | `/rest/v1/rpc/rpc_list_contacts` |
| 2 | `listCircles()` | `rpc_list_circles()` | POST | `/rest/v1/rpc/rpc_list_circles` |
| 3 | `createCircle()` | `rpc_create_circle()` | POST | `/rest/v1/rpc/rpc_create_circle` |
| 4 | `updateCircle()` | `rpc_update_circle()` | POST | `/rest/v1/rpc/rpc_update_circle` |
| 5 | `deleteCircle()` | `rpc_delete_circle()` | POST | `/rest/v1/rpc/rpc_delete_circle` |
| 6 | `listMembers()` | `rpc_list_circle_members()` | POST | `/rest/v1/rpc/rpc_list_circle_members` |
| 7 | `addMembership()` | `rpc_add_member_to_circle()` | POST | `/rest/v1/rpc/rpc_add_member_to_circle` |
| 8 | `addMemberships()` | `rpc_add_members_to_circle()` | POST | `/rest/v1/rpc/rpc_add_members_to_circle` |
| 9 | `removeMembership()` | `rpc_remove_member_from_circle()` | POST | `/rest/v1/rpc/rpc_remove_member_from_circle` |

---

## Detailed Mapping

### 1. List Contacts

**Swift Signature:**
```swift
func listContacts(limit: Int = 36, offset: Int = 0, search: String? = nil) async throws -> [Contact]
```

**SQL Function:**
```sql
rpc_list_contacts(
    p_limit INT DEFAULT 36,
    p_offset INT DEFAULT 0,
    p_search TEXT DEFAULT NULL
)
RETURNS SETOF users
```

**Request Body:**
```json
{
  "p_limit": 36,
  "p_offset": 0,
  "p_search": "john"
}
```

**Response:**
```json
[
  {
    "id": "uuid",
    "name": "John Doe",
    "email": "john@example.com",
    "avatar_url": null,
    "created_at": "2025-10-06T12:00:00Z",
    "updated_at": "2025-10-06T12:00:00Z"
  }
]
```

**Features:**
- Excludes current user from results
- Case-insensitive search by name
- Paginated results
- Ordered by `created_at DESC`

---

### 2. List Circles

**Swift Signature:**
```swift
func listCircles() async throws -> [Circle]
```

**SQL Function:**
```sql
rpc_list_circles()
RETURNS TABLE(
    id UUID,
    owner_id UUID,
    name TEXT,
    description TEXT,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ,
    member_count BIGINT
)
```

**Request Body:**
```json
{}
```

**Response:**
```json
[
  {
    "id": "uuid",
    "owner_id": "uuid",
    "name": "Family",
    "description": "My family members",
    "created_at": "2025-10-06T12:00:00Z",
    "updated_at": "2025-10-06T12:00:00Z",
    "member_count": 5
  }
]
```

**Features:**
- Only returns circles owned by current user
- Includes member count via JOIN + COUNT
- Ordered by `created_at DESC`

---

### 3. Create Circle

**Swift Signature:**
```swift
func createCircle(name: String) async throws -> Circle
```

**SQL Function:**
```sql
rpc_create_circle(
    p_name TEXT,
    p_description TEXT DEFAULT NULL
)
RETURNS circles
```

**Request Body:**
```json
{
  "p_name": "Friends",
  "p_description": "Close friends"
}
```

**Response:**
```json
{
  "id": "uuid",
  "owner_id": "uuid",
  "name": "Friends",
  "description": "Close friends",
  "created_at": "2025-10-06T12:00:00Z",
  "updated_at": "2025-10-06T12:00:00Z"
}
```

**Validations:**
- Name must be 2-30 characters
- No duplicate names for same owner
- `owner_id` automatically set to `auth.uid()`

**Errors:**
- `"Authentication required"` - Not logged in
- `"Circle name must be at least 2 characters"` - Too short
- `"Circle name must be at most 30 characters"` - Too long
- `"A circle with this name already exists"` - Duplicate

---

### 4. Update Circle

**Swift Signature:**
```swift
func updateCircle(id: UUID, name: String) async throws
```

**SQL Function:**
```sql
rpc_update_circle(
    p_circle_id UUID,
    p_name TEXT,
    p_description TEXT DEFAULT NULL
)
RETURNS circles
```

**Request Body:**
```json
{
  "p_circle_id": "uuid",
  "p_name": "Best Friends",
  "p_description": "Updated description"
}
```

**Response:**
```json
{
  "id": "uuid",
  "owner_id": "uuid",
  "name": "Best Friends",
  "description": "Updated description",
  "created_at": "2025-10-06T12:00:00Z",
  "updated_at": "2025-10-06T12:30:00Z"
}
```

**Validations:**
- Only owner can update
- Name must be 2-30 characters
- No duplicate names (excluding current circle)

**Errors:**
- `"Circle not found or you do not have permission to update it"` - Not owner or doesn't exist
- `"Another circle with this name already exists"` - Duplicate name

---

### 5. Delete Circle

**Swift Signature:**
```swift
func deleteCircle(id: UUID) async throws
```

**SQL Function:**
```sql
rpc_delete_circle(p_circle_id UUID)
RETURNS BOOLEAN
```

**Request Body:**
```json
{
  "p_circle_id": "uuid"
}
```

**Response:**
```json
true
```

**Features:**
- Only owner can delete
- Cascade deletes memberships and post shares

**Errors:**
- `"Circle not found or you do not have permission to delete it"` - Not owner or doesn't exist

---

### 6. List Circle Members

**Swift Signature:**
```swift
func listMembers(circleID: UUID) async throws -> [Contact]
```

**SQL Function:**
```sql
rpc_list_circle_members(p_circle_id UUID)
RETURNS SETOF users
```

**Request Body:**
```json
{
  "p_circle_id": "uuid"
}
```

**Response:**
```json
[
  {
    "id": "uuid",
    "name": "Jane Doe",
    "email": "jane@example.com",
    "avatar_url": null,
    "created_at": "2025-10-06T12:00:00Z",
    "updated_at": "2025-10-06T12:00:00Z"
  }
]
```

**Features:**
- Owner or circle members can view
- Ordered by `joined_at DESC`

**Errors:**
- `"Circle not found or you do not have permission to view it"` - No access

---

### 7. Add Single Member

**Swift Signature:**
```swift
func addMembership(circleID: UUID, contactID: UUID) async throws
```

**SQL Function:**
```sql
rpc_add_member_to_circle(
    p_circle_id UUID,
    p_user_id UUID,
    p_role TEXT DEFAULT 'member'
)
RETURNS circle_memberships
```

**Request Body:**
```json
{
  "p_circle_id": "uuid",
  "p_user_id": "uuid",
  "p_role": "member"
}
```

**Response:**
```json
{
  "circle_id": "uuid",
  "user_id": "uuid",
  "joined_at": "2025-10-06T12:00:00Z",
  "role": "member"
}
```

**Validations:**
- Only owner can add members
- User must exist
- Not already a member

**Errors:**
- `"Circle not found or you do not have permission to add members"` - Not owner
- `"User not found"` - Invalid user ID
- `"User is already a member of this circle"` - Duplicate

---

### 8. Add Multiple Members (Batch)

**Swift Signature:**
```swift
func addMemberships(circleID: UUID, contactIDs: [UUID]) async throws
```

**SQL Function:**
```sql
rpc_add_members_to_circle(
    p_circle_id UUID,
    p_user_ids UUID[],
    p_role TEXT DEFAULT 'member'
)
RETURNS TABLE(
    added_count INT,
    skipped_count INT,
    errors TEXT[]
)
```

**Request Body:**
```json
{
  "p_circle_id": "uuid",
  "p_user_ids": ["uuid1", "uuid2", "uuid3"],
  "p_role": "member"
}
```

**Response:**
```json
{
  "added_count": 2,
  "skipped_count": 1,
  "errors": ["User uuid3 not found"]
}
```

**Features:**
- Batch operation
- Partial success supported
- Skips duplicates
- Returns detailed results

**Errors:**
- `"Circle not found or you do not have permission to add members"` - Not owner

---

### 9. Remove Member

**Swift Signature:**
```swift
func removeMembership(circleID: UUID, contactID: UUID) async throws
```

**SQL Function:**
```sql
rpc_remove_member_from_circle(
    p_circle_id UUID,
    p_user_id UUID
)
RETURNS BOOLEAN
```

**Request Body:**
```json
{
  "p_circle_id": "uuid",
  "p_user_id": "uuid"
}
```

**Response:**
```json
true
```

**Permissions:**
- Owner can remove any member
- Users can remove themselves

**Errors:**
- `"You do not have permission to remove this member"` - Not owner and not self
- `"Member not found in this circle"` - Not a member

---

## Error Response Format

All errors from RPC functions return:

```json
{
  "code": "42501",
  "message": "Authentication required",
  "details": null,
  "hint": null
}
```

Swift should parse the `message` field for user-friendly errors.

---

## Auth Token Usage

All RPC functions require authentication via Bearer token:

```swift
request.addValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
```

The token is validated by Supabase, and `auth.uid()` returns the user's UUID inside the function.

---

## Testing Commands

### SQL Console

```sql
-- List your circles
SELECT * FROM rpc_list_circles();

-- Create a circle
SELECT * FROM rpc_create_circle('Test Circle', 'Description');

-- List contacts
SELECT * FROM rpc_list_contacts(10, 0, NULL);

-- Add members to circle (replace with actual UUIDs)
SELECT * FROM rpc_add_members_to_circle(
    'circle-uuid'::uuid,
    ARRAY['user-uuid-1'::uuid, 'user-uuid-2'::uuid]
);
```

### cURL

```bash
# List circles
curl -X POST 'https://your-project.supabase.co/rest/v1/rpc/rpc_list_circles' \
  -H "apikey: your-anon-key" \
  -H "Authorization: Bearer your-access-token" \
  -H "Content-Type: application/json" \
  -d '{}'

# Create circle
curl -X POST 'https://your-project.supabase.co/rest/v1/rpc/rpc_create_circle' \
  -H "apikey: your-anon-key" \
  -H "Authorization: Bearer your-access-token" \
  -H "Content-Type: application/json" \
  -d '{"p_name":"Test Circle","p_description":"Test"}'
```

---

## Migration Steps

1. ✅ Run migration: `20251006120000_circles_rpc_functions.sql`
2. Test RPC functions in SQL console
3. Update `CirclesService.swift` to call RPC endpoints
4. Test in iOS app
5. Monitor error logs for issues
6. Remove old REST API calls once verified

---

## Performance Notes

- **List Circles**: Optimized with single query including COUNT
- **Batch Add**: Runs in transaction, faster than multiple requests
- **All Operations**: Use RLS for security, no additional permission checks needed in Swift

---

## Future Enhancements

Consider adding:
- `rpc_search_circles()` - Search circles by name
- `rpc_transfer_circle_ownership()` - Transfer to another user
- `rpc_get_circle_stats()` - Activity metrics
- `rpc_batch_create_circles()` - Import multiple circles

