# 🔄 RPC Functions Migration Guide

## Overview

This guide shows how to migrate from direct REST API calls to PostgreSQL RPC functions for better security, performance, and maintainability.

## Benefits of RPC Functions

- ✅ **Better Security**: All permission checks in one place
- ✅ **Atomic Operations**: Complex operations in single transactions
- ✅ **Clearer Errors**: Consistent error messages
- ✅ **Less Code**: Simpler Swift code, business logic in database
- ✅ **Better Performance**: Reduced round trips

---

## Migration Mapping

### 1. List Contacts

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/users?select=*&limit=\(limit)&offset=\(offset)")
let request = makeRequest(url: url, method: "GET", accessToken: accessToken)
let (data, _) = try await perform(request: request)
return try decoder.decode([Contact].self, from: data)
```

**New (RPC Function):**
```swift
// POST to RPC endpoint
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_list_contacts")
var request = makeRequest(url: url, method: "POST", accessToken: accessToken)

// Send parameters as JSON body
let params: [String: Any] = [
    "p_limit": limit,
    "p_offset": offset,
    "p_search": search as Any
]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
return try decoder.decode([Contact].self, from: data)
```

---

### 2. List Circles with Member Counts

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circles?select=id,owner_id,name,description,created_at,updated_at,circle_memberships(count)&order=created_at.desc")
let request = makeRequest(url: url, method: "GET", accessToken: session.accessToken)
let (data, _) = try await perform(request: request)
return try decoder.decode([Circle].self, from: data)
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_list_circles")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)
request.httpBody = try JSONSerialization.data(withJSONObject: [:])

let (data, _) = try await perform(request: request)
return try decoder.decode([Circle].self, from: data)
```

---

### 3. Create Circle

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circles")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)
request.addValue("return=representation", forHTTPHeaderField: "Prefer")

let body: [String: Any] = [
    "name": name,
    "owner_id": ownerID.uuidString
]
request.httpBody = try JSONSerialization.data(withJSONObject: body)

let (data, _) = try await perform(request: request)
let circles = try decoder.decode([Circle].self, from: data)
return circles.first!
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_create_circle")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = [
    "p_name": name,
    "p_description": description as Any // nil for NULL
]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
return try decoder.decode(Circle.self, from: data)
```

**Benefits:**
- No need to pass `owner_id` (automatically set from auth.uid())
- Better validation (name length, duplicate check)
- Clear error messages

---

### 4. Update Circle

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circles?id=eq.\(id.uuidString)")
var request = makeRequest(url: url, method: "PATCH", accessToken: session.accessToken)

let body: [String: Any] = ["name": name]
request.httpBody = try JSONSerialization.data(withJSONObject: body)
_ = try await perform(request: request)
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_update_circle")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = [
    "p_circle_id": id.uuidString,
    "p_name": name,
    "p_description": description as Any
]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
return try decoder.decode(Circle.self, from: data)
```

**Benefits:**
- Returns updated circle
- Validates name length
- Checks for duplicates
- Clear permission errors

---

### 5. Delete Circle

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circles?id=eq.\(id.uuidString)")
let request = makeRequest(url: url, method: "DELETE", accessToken: session.accessToken)
_ = try await perform(request: request)
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_delete_circle")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = ["p_circle_id": id.uuidString]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
let result = try decoder.decode(Bool.self, from: data)
if !result {
    throw CirclesError.server(message: "Failed to delete circle")
}
```

---

### 6. List Circle Members

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circle_memberships?select=users(*)&circle_id=eq.\(circleID.uuidString)")
let request = makeRequest(url: url, method: "GET", accessToken: session.accessToken)
let (data, _) = try await perform(request: request)
let memberships = try decoder.decode([CircleMembershipUserResponse].self, from: data)
return memberships.compactMap { $0.user }
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_list_circle_members")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = ["p_circle_id": circleID.uuidString]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
return try decoder.decode([Contact].self, from: data)
```

**Benefits:**
- Simpler response structure (directly returns users)
- Permission check built-in

---

### 7. Add Members to Circle (Batch)

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circle_memberships")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let memberships = contactIDs.map { contactID -> [String: Any] in
    var membership: [String: Any] = [
        "circle_id": circleID.uuidString,
        "user_id": contactID.uuidString
    ]
    return membership
}
request.httpBody = try JSONSerialization.data(withJSONObject: memberships)
_ = try await perform(request: request)
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_add_members_to_circle")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = [
    "p_circle_id": circleID.uuidString,
    "p_user_ids": contactIDs.map { $0.uuidString },
    "p_role": "member"
]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
let result = try decoder.decode(BatchAddResult.self, from: data)

// Handle partial success
if !result.errors.isEmpty {
    print("Some members failed to add: \(result.errors)")
}
```

**Response structure:**
```swift
struct BatchAddResult: Codable {
    let added_count: Int
    let skipped_count: Int
    let errors: [String]
    
    enum CodingKeys: String, CodingKey {
        case added_count = "added_count"
        case skipped_count = "skipped_count"
        case errors
    }
}
```

**Benefits:**
- Atomic operation (all or nothing, or partial with error reporting)
- Duplicate detection
- User existence validation
- Clear error messages for each user

---

### 8. Remove Member from Circle

**Current (REST API):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/circle_memberships?circle_id=eq.\(circleID.uuidString)&user_id=eq.\(contactID.uuidString)")
let request = makeRequest(url: url, method: "DELETE", accessToken: session.accessToken)
_ = try await perform(request: request)
```

**New (RPC Function):**
```swift
let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_remove_member_from_circle")
var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)

let params: [String: Any] = [
    "p_circle_id": circleID.uuidString,
    "p_user_id": contactID.uuidString
]
request.httpBody = try JSONSerialization.data(withJSONObject: params)

let (data, _) = try await perform(request: request)
let result = try decoder.decode(Bool.self, from: data)
```

---

## Implementation Strategy

### Phase 1: Add RPC Methods (Backward Compatible)

Add new methods to `CirclesService` without removing old ones:

```swift
// New RPC-based method
func listContactsRPC(limit: Int = 36, offset: Int = 0, search: String? = nil) async throws -> [Contact] {
    let url = baseURL.appendingPathComponent("rest/v1/rpc/rpc_list_contacts")
    var request = makeRequest(url: url, method: "POST", accessToken: session.accessToken)
    
    let params: [String: Any] = [
        "p_limit": limit,
        "p_offset": offset,
        "p_search": search as Any
    ]
    request.httpBody = try JSONSerialization.data(withJSONObject: params)
    
    let (data, _) = try await perform(request: request)
    return try decoder.decode([Contact].self, from: data)
}

// Keep old method for now
func listContacts(limit: Int = 36, offset: Int = 0, search: String? = nil) async throws -> [Contact] {
    // ... existing REST implementation
}
```

### Phase 2: Update ViewModels

Switch ViewModels to use RPC methods:

```swift
// In CirclesViewModel
func loadContacts(page: Int = 0) async {
    do {
        // Use new RPC method
        let newContacts = try await service.listContactsRPC(
            limit: pageSize,
            offset: page * pageSize,
            search: searchText.isEmpty ? nil : searchText
        )
        // ... rest of implementation
    } catch {
        errorMessage = error.localizedDescription
    }
}
```

### Phase 3: Test & Remove Old Methods

After testing, remove old REST API methods and rename RPC methods.

---

## Error Handling

RPC functions return clear error messages:

```swift
private func perform(request: URLRequest) async throws -> (Data, HTTPURLResponse) {
    let (data, response) = try await urlSession.data(for: request)
    guard let httpResponse = response as? HTTPURLResponse else {
        throw CirclesError.invalidResponse
    }
    
    guard (200..<300).contains(httpResponse.statusCode) else {
        // RPC errors come as JSON with clear messages
        if let errorDict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let message = errorDict["message"] as? String {
            throw CirclesError.server(message: message)
        }
        throw CirclesError.invalidResponse
    }
    
    return (data, httpResponse)
}
```

**Example errors:**
- `"Authentication required"` - No auth token
- `"Circle name must be at least 2 characters"` - Validation error
- `"A circle with this name already exists"` - Duplicate
- `"You do not have permission to add members"` - Permission denied
- `"User not found"` - Invalid user ID

---

## Testing

### Test RPC Functions Directly

Use Supabase SQL Editor:

```sql
-- Set auth context (replace with your user ID)
SELECT auth.uid(); -- Check current auth

-- Test list contacts
SELECT * FROM rpc_list_contacts(10, 0, NULL);

-- Test create circle
SELECT * FROM rpc_create_circle('Test Circle', 'Test description');

-- Test add members
SELECT * FROM rpc_add_members_to_circle(
    '12345678-1234-1234-1234-123456789012'::uuid,
    ARRAY['user-id-1'::uuid, 'user-id-2'::uuid]
);
```

### Integration Testing in Swift

```swift
func testCreateCircle() async throws {
    let service = CirclesService(baseURL: testURL, anonKey: testKey)
    
    // This should work
    let circle = try await service.createCircleRPC(name: "Test Circle")
    XCTAssertEqual(circle.name, "Test Circle")
    
    // This should fail with clear error
    do {
        _ = try await service.createCircleRPC(name: "T") // Too short
        XCTFail("Should have thrown error")
    } catch let error as CirclesError {
        XCTAssertEqual(error.localizedDescription, "Circle name must be at least 2 characters")
    }
}
```

---

## Performance Comparison

| Operation | REST API | RPC Function | Improvement |
|-----------|----------|--------------|-------------|
| List contacts | 1 request | 1 request | Same |
| List circles with counts | 1 request (complex query) | 1 request (optimized) | Faster query |
| Add 10 members | 1 request (batch) | 1 request (transaction) | More reliable |
| Create circle + add members | 2 requests | 1 request | 50% fewer |

---

## Migration Checklist

- [ ] Run migration: `supabase/migrations/20251006120000_circles_rpc_functions.sql`
- [ ] Test RPC functions in SQL editor
- [ ] Add RPC methods to `CirclesService.swift`
- [ ] Update `CirclesViewModel` to use RPC methods
- [ ] Test in iOS app
- [ ] Update error handling for clearer messages
- [ ] Remove old REST methods
- [ ] Update documentation

---

## Next Steps

After circles are migrated:

1. Create RPC functions for posts (`rpc_create_post`, `rpc_share_post`, etc.)
2. Create feed RPC (`rpc_get_feed`)
3. Create search RPC (`rpc_search_users`)

Each RPC should follow the same pattern:
- `SECURITY INVOKER` for RLS
- Validate `auth.uid()`
- Clear error messages
- Match Swift interface exactly

