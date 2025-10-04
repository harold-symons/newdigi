# 🔐 Supabase Phone Auth Setup Guide

## Overview
This guide walks you through setting up Supabase phone authentication for your digi iOS app from scratch.

---

## Part 1: Supabase Setup

### 1. Create Supabase Account
1. Visit [supabase.com](https://supabase.com)
2. Click **"Start your project"**
3. Sign up with GitHub, Google, or email
4. Verify your email

### 2. Create New Project
1. Click **"New Project"**
2. Enter project details:
   - **Name**: `digi` (or your preferred name)
   - **Database Password**: Create and **save this password**
   - **Region**: Choose closest to your users (e.g., `us-east-1`)
   - **Plan**: Free tier (sufficient for development)
3. Click **"Create new project"**
4. ⏳ Wait 2-3 minutes for setup to complete

### 3. Enable Phone Authentication
1. Navigate to **Authentication** → **Providers** (left sidebar)
2. Scroll to **Phone** section
3. Toggle **Enable Phone Sign-Up** to ON
4. Choose your SMS provider (see next section)

---

## Part 2: SMS Provider Setup (Choose One)

### Option A: Twilio (Recommended - Works with Real Phones)

#### Why Twilio?
- Reliable delivery
- Works worldwide
- $15 free trial credit
- Pay-as-you-go pricing (~$0.01 per SMS)

#### Setup Steps:
1. **Create Twilio Account**
   - Go to [twilio.com/try-twilio](https://www.twilio.com/try-twilio)
   - Sign up for free account
   - Verify your phone number

2. **Get a Phone Number**
   - In Twilio Console, click **"Get a Trial Number"** or **"Buy a Number"**
   - Select a number with **SMS capability**
   - For trial: You can only send to verified numbers
   - For production: Buy a number ($1-2/month)

3. **Get Your Credentials**
   - In Twilio Console, find:
     - **Account SID**: `ACxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx`
     - **Auth Token**: Click to reveal, then copy
     - **Phone Number**: The number you just got (format: `+15551234567`)

4. **Configure in Supabase**
   - Back in Supabase: Authentication → Providers → Phone
   - Enter:
     - **Twilio Account SID**
     - **Twilio Auth Token**
     - **Twilio Phone Number** (with country code, e.g., `+15551234567`)
   - Customize SMS template (optional):
     ```
     Your digi verification code is: {{ .Token }}
     ```
   - Click **Save**

### Option B: MessageBird (Alternative)
Similar to Twilio, follow their setup and enter credentials in Supabase.

### Option C: Test Mode (Development Only)
- **Use for**: Quick testing without SMS provider
- **Limitation**: Only works with pre-configured test numbers
- In Supabase Phone settings, you'll see test numbers you can use
- **NOT for production use**

---

## Part 3: Get Your Supabase Credentials

### Find Your Project Credentials
1. Go to **Project Settings** (gear icon ⚙️ in bottom left)
2. Click **API** section
3. Copy these two values:

   **Project URL** (Example):
   ```
   https://abcdefghijklmnop.supabase.co
   ```

   **anon public** key (Example):
   ```
   eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFiY2RlZmdoaWprbG1ub3AiLCJyb2xlIjoiYW5vbiIsImlhdCI6MTYxNjQzODk1MCwiZXhwIjoxOTMyMDE0OTUwfQ.abcdefghijklmnopqrstuvwxyz123456789
   ```

---

## Part 4: Configure Your iOS App

### 1. Update Configuration File

Open the file: `digi-ios/SupabaseConfig.plist`

Replace the placeholder values:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>SUPABASE_URL</key>
	<string>https://YOUR-PROJECT-ID.supabase.co</string>
	<key>SUPABASE_ANON_KEY</key>
	<string>eyJhbGci...YOUR-ACTUAL-KEY-HERE</string>
</dict>
</plist>
```

**Replace:**
- `YOUR-PROJECT-ID.supabase.co` → Your actual Project URL
- `eyJhbGci...YOUR-ACTUAL-KEY-HERE` → Your actual anon/public key

### 2. Add to Xcode Project

If `SupabaseConfig.plist` isn't already in Xcode:

1. In Xcode, right-click on `digi-ios` folder
2. Select **"Add Files to digi-ios..."**
3. Select `SupabaseConfig.plist`
4. ✅ Check **"Copy items if needed"**
5. ✅ Check **"digi-ios" target**
6. Click **Add**

### 3. Secure Your Config (Important!)

Add to `.gitignore`:
```
SupabaseConfig.plist
```

This prevents accidentally committing your secrets to GitHub.

---

## Part 5: Test Your Setup

### 1. Build and Run
1. Select iPhone Simulator (or real device)
2. Press **⌘R** to build and run
3. The app should launch without errors

### 2. Test Phone Auth Flow

**Enter Phone Number:**
- Format: `+1234567890` (with country code)
- For Twilio trial: Must be a verified number
- For production: Any valid phone number

**Receive SMS Code:**
- Check your phone for SMS
- Code will be 6 digits (e.g., `123456`)

**Enter Verification Code:**
- Type the 6-digit code
- Should automatically move to next step

**Complete Profile:**
- Enter your name
- Sign in!

### 3. Verify in Supabase Dashboard

After successful sign-in:
1. Go to Supabase dashboard
2. Navigate to **Authentication** → **Users**
3. You should see your new user with phone number

---

## Troubleshooting

### "Missing configuration" error
- ✅ Check `SupabaseConfig.plist` exists in project
- ✅ Verify it's added to the target in Xcode
- ✅ Ensure URL and key are correct (no extra spaces)

### SMS not received
- ✅ Check Twilio credentials are correct
- ✅ For Twilio trial: Verify your phone number in Twilio first
- ✅ Check Twilio logs for delivery status
- ✅ Ensure phone number has correct country code (e.g., `+1` for US)

### "Invalid OTP" error
- ✅ Code may have expired (10 min expiry)
- ✅ Request a new code
- ✅ Check for typos in code entry

### Build errors
- ✅ Clean build folder: **Product** → **Clean Build Folder** (⇧⌘K)
- ✅ Restart Xcode
- ✅ Delete DerivedData

---

## Cost Breakdown

### Free Tier
- **Supabase**: Free (up to 50,000 monthly active users)
- **Twilio Trial**: $15 credit (~1,500 SMS)

### Production (Estimated)
- **Supabase**: Free → $25/month (for more features)
- **Twilio**: ~$0.0079 per SMS (varies by country)
  - Example: 1,000 SMS/month = ~$8

---

## Security Best Practices

1. **Never commit credentials**
   - Keep `SupabaseConfig.plist` in `.gitignore`

2. **Use Row Level Security (RLS)**
   - In Supabase, enable RLS on all tables
   - Only allow users to access their own data

3. **Rotate keys periodically**
   - Generate new keys in Supabase dashboard
   - Update app config

4. **Monitor auth logs**
   - Check Supabase dashboard for suspicious activity
   - Set up alerts for unusual patterns

---

## Next Steps

Once authentication is working:

1. **Create User Profile Table** in Supabase
2. **Store user data** (name, preferences, etc.)
3. **Implement logout** functionality
4. **Add session persistence** (already done via SessionManager!)
5. **Build your main app features**

---

## Need Help?

- **Supabase Docs**: [supabase.com/docs/guides/auth/phone-login](https://supabase.com/docs/guides/auth/phone-login)
- **Twilio Docs**: [twilio.com/docs/sms](https://www.twilio.com/docs/sms)
- **Supabase Discord**: [discord.supabase.com](https://discord.supabase.com)

---

**You're all set!** 🎉 Your phone authentication should now be working with real SMS delivery.
