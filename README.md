# Digi - Social Media iOS App

A privacy-focused social media app where you share photos with specific circles of people.

## ⚡ Quick Start

```bash
# 1. Apply database migrations
export SUPABASE_DB_PASSWORD="your-password"
supabase db push

# 2. Open in Xcode
open digi-ios/digi-ios.xcodeproj

# 3. Run (⌘R)
# Test: Sign up → Create circle → Add members
```

See **[QUICK_START.md](QUICK_START.md)** for detailed instructions.

---

## 🎯 Current Status (2025-10-06)

**✅ 60% Complete** - Auth + Circles fully functional

| Feature | Backend | iOS | Status |
|---------|---------|-----|--------|
| Authentication | ✅ | ✅ | **WORKING** |
| Circles | ✅ | ✅ | **WORKING** |
| Members | ✅ | ✅ | **WORKING** |
| Media Upload | ✅ | ❌ | Backend ready |
| Posts | ✅ | ❌ | Backend ready |
| Feed | ✅ | ❌ | Backend ready |

---

## 🏗️ Architecture

### Backend (Supabase)
- **Database**: PostgreSQL with RLS policies
- **Auth**: Supabase Auth (email/password)
- **Storage**: Public bucket for post media
- **API**: RPC functions (not REST)

### Frontend (Swift/SwiftUI)
- **Pattern**: MVVM architecture
- **Design**: Custom design system with neumorphic elements
- **State**: ObservableObject ViewModels
- **Networking**: Native URLSession with RPC wrappers

---

## 📱 Features

### ✅ Implemented
- **Email Authentication**: Sign up, sign in, session persistence
- **Circles Management**: Create, update, delete circles
- **Member Management**: Add/remove users to/from circles
- **Contact Discovery**: Search users by name
- **Real-time Updates**: Optimistic UI updates

### ⚠️ Backend Ready (Swift Implementation Needed)
- **Photo Upload**: Storage bucket configured
- **Post Creation**: RPC functions ready
- **Post Sharing**: Multi-circle sharing with RPC
- **Feed**: Personalized feed from user's circles

---

## 🚀 Getting Started

### Prerequisites
- macOS with Xcode 16.4+
- Supabase CLI: `brew install supabase/tap/supabase`
- Supabase account (free tier works)

### Setup

1. **Configure Supabase**
   - Project is already configured
   - Credentials in `digi-ios/digi-ios/SupabaseConfig.plist`
   - ⚠️ **Never commit this file** (already in .gitignore)

2. **Apply Migrations**
   ```bash
   export SUPABASE_DB_PASSWORD="your-password"
   supabase db push
   ```

3. **Run App**
   ```bash
   open digi-ios/digi-ios.xcodeproj
   # Press ⌘R in Xcode
   ```

### Test Flow

1. **Sign Up**: Create account with email + password
2. **Create Circle**: Tap "Create Circle", enter name
3. **Add Members**: Select contacts, add to circle
4. **Verify**: See member count update

---

## 📚 Documentation

- **[QUICK_START.md](QUICK_START.md)** - Run the app in 3 steps
- **[FINAL_DELIVERABLES.md](FINAL_DELIVERABLES.md)** - Complete status and next steps
- **[INTEGRATION_STATUS.md](INTEGRATION_STATUS.md)** - Feature breakdown
- **[docs/backend.md](docs/backend.md)** - Full backend guide
- **[API_OPERATIONS_MAPPING.md](API_OPERATIONS_MAPPING.md)** - Swift ↔ SQL mapping

---

## 🔒 Security

- ✅ Row Level Security (RLS) on all tables
- ✅ Server-side validation in RPC functions
- ✅ JWT token authentication
- ✅ User data isolation
- ✅ No cross-user data leaks

---

## 🧪 Testing

### Automated Verification
```bash
./verify-setup.sh
```

### Backend Tests
```bash
# Run smoke tests in Supabase SQL Editor
# Copy queries from supabase/tests/smoke.sql
```

### iOS Tests
```bash
# In Xcode
# Press ⌘U to run tests (when tests are added)
```

---

## 🛠️ Tech Stack

### Backend
- **Supabase** - Backend as a Service
- **PostgreSQL** - Database with RLS
- **Supabase Auth** - Authentication
- **Supabase Storage** - File storage

### iOS
- **SwiftUI** - UI framework
- **MVVM** - Architecture pattern
- **URLSession** - Native networking
- **Codable** - JSON serialization

---

## 📂 Project Structure

```
digi-ios/
├── Features/
│   ├── Auth/         # Email authentication
│   └── Circles/      # Circles management (RPC integrated)
└── Core/
    ├── DesignSystem/ # Custom UI components
    ├── Managers/     # SessionManager
    └── Utilities/    # LocalizedStrings

supabase/
├── migrations/       # Database schema (10 files)
└── tests/           # Smoke tests
```

---

## 🤝 Contributing

This is a personal project, but if you'd like to contribute:

1. Follow the MVVM pattern
2. Use RPC functions (not REST)
3. Update documentation
4. Add tests for new features

---

## 📝 License

MIT License - See [LICENSE](LICENSE) file

---

## 🙋 Support

### Common Issues

**"Configuration missing"**
- Verify `SupabaseConfig.plist` exists
- Check both keys are present

**"Function does not exist"**
- Run `supabase db push`
- Check Supabase SQL Editor

**"Permission denied"**
- RLS policies not applied
- Run migrations again

See **[FINAL_DELIVERABLES.md](FINAL_DELIVERABLES.md)** for comprehensive troubleshooting.

---

## 🔗 Links

- **Supabase Dashboard**: https://app.supabase.com/project/uwwnbpkeukltxxuddmcy
- **SQL Editor**: https://app.supabase.com/project/uwwnbpkeukltxxuddmcy/sql
- **Storage**: https://app.supabase.com/project/uwwnbpkeukltxxuddmcy/storage

---

**Status**: ✅ Auth + Circles Fully Functional | ⚠️ Posts/Feed Backend Ready  
**Branch**: `backend/supabase-integration`  
**Last Updated**: October 6, 2025

