# 🔵 Circles Feature Implementation Guide

## Overview

This guide provides the complete architecture for implementing the Circles feature following your app's MVVM pattern and design system.

---

## ✅ What's Already Created

### 1. Data Models (`Features/Circles/Models/CirclesModels.swift`)
- `Contact` - Person model with UUID, name, avatar
- `Circle` - Circle model with member count
- `CircleMembership` - Join table model
- `CircleColor` - Color palette for circles

### 2. Service Layer (`Features/Circles/Services/CirclesService.swift`)
- Full CRUD operations for contacts and circles
- Membership management
- RLS-aware (checks SessionManager for auth)
- Follows same pattern as `SupabaseAuthService`

### 3. Localized Strings (`Core/Utilities/LocalizedStrings.swift`)
- All UI text centralized in `LocalizedStrings.Circles`
- Ready for internationalization

---

## 📋 What Still Needs Building

### 1. ViewModel (`Features/Circles/ViewModels/CirclesViewModel.swift`)

```swift
@MainActor
final class CirclesViewModel: ObservableObject {
    // Published State
    @Published var contacts: [Contact] = []
    @Published var circles: [Circle] = []
    @Published var selectedContacts: Set<UUID> = []
    @Published var isLoading = false
    @Published var isSelectMode = false
    @Published var searchText = ""
    @Published var errorMessage: String?

    // Pagination
    @Published var hasMoreContacts = true
    private var currentPage = 0
    private let pageSize = 36

    // Service
    private let service: CirclesServing

    init(service: CirclesServing? = nil) {
        // Initialize service similar to PhoneAuthViewModel
        if let service = service {
            self.service = service
        } else {
            // Create from SessionManager config
            guard let config = try? SupabaseConfiguration.fromBundle() else {
                self.service = CirclesServiceFallback()
                return
            }
            self.service = CirclesService(
                baseURL: config.url,
                anonKey: config.anonKey
            )
        }
    }

    // MARK: - Actions

    func loadInitialData() async {
        isLoading = true
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.loadCircles() }
            group.addTask { await self.loadContacts() }
        }
        isLoading = false
    }

    func loadContacts(page: Int = 0) async {
        do {
            let newContacts = try await service.listContacts(
                limit: pageSize,
                offset: page * pageSize,
                search: searchText.isEmpty ? nil : searchText
            )
            await MainActor.run {
                if page == 0 {
                    contacts = newContacts
                } else {
                    contacts.append(contentsOf: newContacts)
                }
                hasMoreContacts = newContacts.count == pageSize
                currentPage = page
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }

    func loadCircles() async {
        do {
            let loadedCircles = try await service.listCircles()
            await MainActor.run {
                circles = loadedCircles
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }

    func addToCircle(contactIDs: [UUID], circleID: UUID) async {
        // Optimistic update
        if let index = circles.firstIndex(where: { $0.id == circleID }) {
            circles[index].memberCount += contactIDs.count
        }

        do {
            try await service.addMemberships(circleID: circleID, contactIDs: contactIDs)
            // Success haptic
            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif
        } catch {
            // Revert optimistic update
            if let index = circles.firstIndex(where: { $0.id == circleID }) {
                circles[index].memberCount -= contactIDs.count
            }
            errorMessage = LocalizedStrings.Circles.couldntAddToCircle
        }
    }

    func createCircle(name: String) async -> Circle? {
        guard name.count >= 2 && name.count <= 30 else {
            errorMessage = LocalizedStrings.Circles.circleNameTooShort
            return nil
        }

        do {
            let circle = try await service.createCircle(name: name)
            await MainActor.run {
                circles.insert(circle, at: 0)
            }
            return circle
        } catch {
            await MainActor.run {
                errorMessage = LocalizedStrings.Circles.couldntCreateCircle
            }
            return nil
        }
    }

    func toggleSelection(_ contactID: UUID) {
        if selectedContacts.contains(contactID) {
            selectedContacts.remove(contactID)
        } else {
            selectedContacts.insert(contactID)
        }
    }

    func toggleSelectMode() {
        isSelectMode.toggle()
        if !isSelectMode {
            selectedContacts.removeAll()
        }
    }
}
```

---

### 2. Main View (`Features/Circles/Views/CirclesView.swift`)

Structure:
```
CirclesView
├── Search Header
├── People Grid (LazyVGrid)
│   ├── Add Person Tile
│   └── Contact Cards (draggable)
├── Circles Dock (bottom)
│   ├── Create Circle Bubble
│   └── Circle Bubbles (drop targets)
└── Loading/Empty States
```

Key components needed:
- `ContactCard` view
- `CircleBubble` view
- `CreateCircleSheet` modal
- Drag & drop gesture handling

---

### 3. Supporting Views

#### `ContactCard.swift`
- 72x72 avatar placeholder
- Name label
- Selection checkbox (when in select mode)
- Long-press drag gesture
- Textured card background (like auth cards)

#### `CircleBubble.swift`
- Perfect circle shape
- Circle name (semibold 17)
- Member count (regular 13, 60% opacity)
- Mini avatar chips (4-5 visible with "+N")
- Embossed effect (like buttons)
- Drop target highlighting

#### `CreateCircleSheet.swift`
- Modal presentation
- Text field with validation
- Create/Cancel buttons
- Follows auth modal style

---

## 🎨 Design Tokens (Already in DesignSystem)

Use existing:
- `DigiTextFieldStyle` for search
- `DigiPrimaryButtonStyle` for buttons
- `ColorPalette` for theming

New components needed:
```swift
struct ContactCardStyle {
    static let imageSize: CGFloat = 72
    static let cornerRadius: CGFloat = 12
    static let spacing: CGFloat = 8
}

struct CircleBubbleStyle {
    static let size: CGFloat = 120
    static let avatarChipSize: CGFloat = 28
    static let maxVisibleAvatars = 4
}
```

---

## 🗄️ Supabase Schema (SQL to run)

```sql
-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Contacts table
CREATE TABLE contacts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Circles table
CREATE TABLE circles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(owner_id, name)
);

-- Circle members (join table)
CREATE TABLE circle_members (
    circle_id UUID NOT NULL REFERENCES circles(id) ON DELETE CASCADE,
    contact_id UUID NOT NULL REFERENCES contacts(id) ON DELETE CASCADE,
    added_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (circle_id, contact_id)
);

-- Indexes for performance
CREATE INDEX idx_contacts_owner ON contacts(owner_id, name);
CREATE INDEX idx_circles_owner ON circles(owner_id);
CREATE INDEX idx_members_circle ON circle_members(circle_id);
CREATE INDEX idx_members_contact ON circle_members(contact_id);

-- RLS Policies
ALTER TABLE contacts ENABLE ROW LEVEL SECURITY;
ALTER TABLE circles ENABLE ROW LEVEL SECURITY;
ALTER TABLE circle_members ENABLE ROW LEVEL SECURITY;

-- Contacts policies
CREATE POLICY "Users can view own contacts"
    ON contacts FOR SELECT
    USING (auth.uid() = owner_id);

CREATE POLICY "Users can insert own contacts"
    ON contacts FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Users can update own contacts"
    ON contacts FOR UPDATE
    USING (auth.uid() = owner_id);

CREATE POLICY "Users can delete own contacts"
    ON contacts FOR DELETE
    USING (auth.uid() = owner_id);

-- Circles policies
CREATE POLICY "Users can view own circles"
    ON circles FOR SELECT
    USING (auth.uid() = owner_id);

CREATE POLICY "Users can insert own circles"
    ON circles FOR INSERT
    WITH CHECK (auth.uid() = owner_id);

CREATE POLICY "Users can update own circles"
    ON circles FOR UPDATE
    USING (auth.uid() = owner_id);

CREATE POLICY "Users can delete own circles"
    ON circles FOR DELETE
    USING (auth.uid() = owner_id);

-- Circle members policies
CREATE POLICY "Users can view own circle members"
    ON circle_members FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_members.circle_id
            AND circles.owner_id = auth.uid()
        )
    );

CREATE POLICY "Users can insert own circle members"
    ON circle_members FOR INSERT
    WITH CHECK (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_members.circle_id
            AND circles.owner_id = auth.uid()
        )
    );

CREATE POLICY "Users can delete own circle members"
    ON circle_members FOR DELETE
    USING (
        EXISTS (
            SELECT 1 FROM circles
            WHERE circles.id = circle_members.circle_id
            AND circles.owner_id = auth.uid()
        )
    );

-- View with member counts
CREATE VIEW circles_with_counts AS
SELECT
    c.id,
    c.owner_id,
    c.name,
    c.created_at,
    COALESCE(COUNT(cm.contact_id), 0)::INT as member_count
FROM circles c
LEFT JOIN circle_members cm ON c.id = cm.circle_id
GROUP BY c.id, c.owner_id, c.name, c.created_at;
```

---

## 📱 Usage Example

```swift
// In your main app
struct MainView: View {
    @StateObject private var viewModel = CirclesViewModel()

    var body: some View {
        CirclesView()
            .environmentObject(viewModel)
            .task {
                await viewModel.loadInitialData()
            }
    }
}
```

---

## 🧪 Testing Checklist

- [ ] Contacts load with pagination
- [ ] Search filters grid with <300ms debounce
- [ ] Drag contact to circle updates count
- [ ] Multi-select works in select mode
- [ ] Create circle validates name length
- [ ] Optimistic updates revert on error
- [ ] RLS prevents cross-user access
- [ ] Empty states show correctly
- [ ] Loading skeletons appear
- [ ] Haptic feedback on drop

---

## 🚀 Next Steps

1. Create `CirclesViewModel.swift` with code above
2. Build `CirclesView.swift` with grid + dock layout
3. Create `ContactCard`, `CircleBubble`, `CreateCircleSheet` components
4. Run SQL schema in Supabase dashboard
5. Test with real data

This architecture follows your existing patterns:
- ✅ MVVM separation
- ✅ Protocol-based services
- ✅ Centralized strings
- ✅ Design system reuse
- ✅ Same folder structure

The full implementation would be ~1500 lines. Would you like me to build any specific component first?
