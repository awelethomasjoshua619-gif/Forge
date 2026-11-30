# FORGE — Production Readiness Roadmap

> Last updated: 2026-11-13

---

## Status Legend
| Symbol | Meaning |
|--------|---------|
| ✅ | Done |
| 🔧 | Needs fixing (blocker or bug) |
| 🚀 | New feature to implement |
| 📋 | Config / infra task |

---

## CRITICAL BLOCKERS — Must fix before any user can use the app

### 🔧 1. Real Audio Recording
**Problem:** `AudioVoicePlayer` is a fake — it uses a hardcoded waveform animation and never actually plays audio. Voice notes are stored as URLs but nothing records or plays them.

**Fix needed:**
- Add `flutter_sound` or `just_audio` + `record` packages
- Wire record button → capture mic → upload to Supabase Storage → store URL
- Wire play button → stream from Supabase Storage URL

---

### 🔧 2. Supabase Migrations NOT Applied to Production DB
**Problem:** 8 SQL migration files exist locally in `supabase/migrations/` but have **never been pushed** to the live Supabase project (`kkqpyrqrpijdtxapbupo`). Tables like `daily_checkins`, `push_tokens`, `follows`, `subscriptions` may be missing or broken.

**Fix needed:**
- Run `supabase db push` via Supabase CLI (requires Docker) **OR**
- Manually paste each `.sql` file into Supabase Dashboard → SQL Editor → Run

---

### 🔧 3. Push Notifications Not Wired Up
**Problem:** `NotificationService` syncs an FCM token to Supabase `profiles.fcm_token` — but:
- Firebase is not initialized in `main.dart`
- `firebase_messaging` package is not in `pubspec.yaml`
- No FCM token is ever obtained
- No Supabase Edge Function exists to send notifications

**Fix needed:**
- Add `firebase_messaging` + `firebase_core` to pubspec
- Create `google-services.json` (Android) + `GoogleService-Info.plist` (iOS)
- Initialize Firebase in `main.dart`
- Create Supabase Edge Function to trigger push on new DM / mention / challenge

---

### 🔧 4. No Real In-App Purchases / Subscriptions
**Problem:** `PaywallScreen` and `SubscriptionProvider` exist but there is no actual payment integration — no `purchases_flutter` (RevenueCat), no Stripe, no Google Play Billing wired up.

**Fix needed:**
- Integrate **RevenueCat** (`purchases_flutter`) — easiest cross-platform solution
- Create FORGE Pro product in Google Play Console + App Store Connect
- Wire `subscription_provider.dart` to RevenueCat entitlements
- Gate Pro features behind real entitlement check

---

### 🔧 5. Image Upload Has No Error Handling or Size Limits
**Problem:** `StorageService` / `image_picker` integration exists but there's no file size check, no compression, no upload progress, and no retry on failure.

**Fix needed:**
- Add `flutter_image_compress` package
- Compress images to max 1MB before upload
- Show upload progress indicator
- Handle network failures gracefully

---

## IMPORTANT FIXES — Needed for a stable, good experience

### 🔧 6. No Offline / No-Network State Handling
App crashes or hangs if the user has no internet. No "you're offline" banner, no graceful degradation.

**Fix:** Add `connectivity_plus` package + a global offline banner widget in `AppShell`.

---

### 🔧 7. Deep Links Not Configured
Password reset emails send users to `supabase.co` redirect — not back into the app. Users can't complete password reset on mobile.

**Fix:**
- Configure `app.link` or custom scheme in `AndroidManifest.xml` and `Info.plist`
- Set Supabase auth redirect URL to your deep link
- Handle deep link in `app_router.dart` to land on `ResetPasswordScreen`

---

### 🔧 8. No Profile Photo Upload Flow
`AvatarWidget` shows a network image but there is no UI to actually change/upload a profile photo.

**Fix:** Add photo picker + crop + upload to Supabase Storage in `ProfileScreen`.

---

### 🔧 9. No Username Validation on Sign-Up
`SignUpScreen` likely accepts any username — no uniqueness check, no profanity filter, no reserved word blocking.

**Fix:** Add Supabase DB function to validate username uniqueness + format rules.

---

### 🔧 10. No Rate Limiting on Posts / Messages
A user can spam posts and DMs indefinitely. No server-side rate limit.

**Fix:** Add Supabase Row Level Security (RLS) rate-limit policies or an Edge Function throttle.

---

### 🔧 11. Session Refresh / Token Expiry Not Handled
If a user leaves the app for hours, their auth token expires. The app may silently fail on API calls without redirecting to login.

**Fix:** Supabase Flutter SDK auto-refreshes but needs `onAuthStateChange` to catch `signedOut` events and navigate to sign-in screen.

---

### 🔧 12. Android Back Button Handling
On Android, hitting the system back button in the main tab shell exits the app immediately instead of going to the previous tab.

**Fix:** Wrap `AppShell` in `PopScope` / `WillPopScope` to intercept back presses.

---

### 🔧 13. Keyboard Overlap
On several screens (compose, chat), the keyboard overlaps input fields. Need `resizeToAvoidBottomInset: true` and proper scroll behavior.

---

## MISSING FEATURES — The app needs these to be complete

### 🚀 14. Notifications Centre / Inbox
Users need to see: who liked their post, who replied, who followed them, challenge completions.

**Needed:**
- `notifications` table in Supabase (migration exists for push but not in-app)
- `NotificationsScreen` listing all activity
- Badge count on nav bar icon

---

### 🚀 15. Search
No way to search for brothers, posts, challenges, or vault content.

**Needed:** `SearchScreen` with Supabase `ilike` queries across `profiles`, `posts`, `challenges`.

---

### 🚀 16. User Onboarding Flow
New users land directly on the Feed with no context, empty state, and no guidance.

**Needed:**
- Onboarding carousel (3–4 screens explaining the brotherhood concept)
- Prompt to follow 3+ brothers before finishing setup
- Username + display name setup step

---

### 🚀 17. Challenge Creation (User-Generated)
Currently challenges are seeded by the system. Brothers should be able to create their own challenges and invite others.

**Needed:** Create challenge form, challenge detail screen, join/leave/complete actions.

---

### 🚀 18. Events Screen
`upcoming_event` model exists but there's no dedicated Events screen — events are likely only shown as cards. Brothers need to RSVP to events.

**Needed:** `EventsScreen` with RSVP + calendar export (`.ics`).

---

### 🚀 19. Report / Block / Moderation UI
Schema and backend logic may exist but the in-app report flow needs to be surfaced on posts, profiles and messages.

**Needed:** Long-press context menu on posts/messages → "Report", "Block user" options.

---

### 🚀 20. Admin / Moderation Dashboard
No way for moderators to review reports, ban users, remove content.

**Needed:** Either a web dashboard or a hidden in-app admin screen gated behind `profiles.role = 'admin'`.

---

### 🚀 21. Analytics Screen — Real Data
`AnalyticsScreen` exists but likely shows mock or empty data. It should show real XP earned, streak history, post engagement.

**Needed:** Wire to real Supabase queries against `daily_checkins`, `posts`, `xp_transactions`.

---

### 🚀 22. Wallet Screen — Real Data
`WalletScreen` exists. The wallet/XP/token economy needs to be fully defined and wired to real `transactions` table data.

---

### 🚀 23. Stories — Real Upload + Expiry
`BrotherStoryReel` shows stories but users can't create them from within the app. Stories should auto-expire after 24 hours.

**Needed:** Story creation button, camera/gallery picker, Supabase Storage upload, TTL-based expiry via Supabase scheduled function.

---

## PRODUCTION INFRA — Must do before App Store submission

### 📋 24. Release Build + App Signing (Android)
Currently only building debug APK. Play Store requires a **signed release AAB**.

**Needed:**
- Generate keystore: `keytool -genkey ...`
- Configure `key.properties` + `build.gradle` signing config
- Build: `flutter build appbundle --release`
- Enrol in Play Store internal testing track

---

### 📋 25. iOS Build Setup
No iOS-specific config has been done. For App Store:

**Needed:**
- Xcode project setup + bundle ID
- Apple Developer account provisioning profile + signing cert
- `Info.plist` permissions (microphone, camera, photo library, notifications)
- `flutter build ipa --release`

---

### 📋 26. Environment Separation (Dev / Prod)
Supabase credentials are hardcoded in `supabase_config.dart`. Production should use:
- **Separate Supabase project** for prod vs dev
- Build flavors (`--dart-define-from-file=.env.prod`)

---

### 📋 27. Crashlytics / Error Monitoring
No crash reporting. When the app crashes in production you'll have no visibility.

**Needed:** Add `firebase_crashlytics` + `sentry_flutter` for real-time error tracking.

---

### 📋 28. App Store Assets
**Needed before submission:**
- App icon (1024×1024 PNG, no alpha)
- Splash screen (replace Flutter default)
- Screenshots for Play Store / App Store (at least 3 per device size)
- Privacy Policy URL (required for both stores)
- Terms of Service URL
- Support email

---

### 📋 29. Data Deletion Flow (App Store Requirement)
Both Apple and Google require apps with accounts to offer **account deletion** in-app.

**Check:** Confirm `SettingsScreen` has a working "Delete Account" that calls a Supabase function to hard-delete the user's data.

---

### 📋 30. Privacy Policy + EULA Acceptance on Sign-Up
**Required by both stores.** Users must affirmatively accept Terms before creating an account.

**Needed:** Checkbox on `SignUpScreen` linking to Privacy Policy + EULA URLs.

---

## PRIORITY BUILD ORDER

```
Phase 1 — Make it actually work (Weeks 1-2)
  2 → Apply DB migrations
  3 → Push notifications (Firebase)
  7 → Deep links for password reset
  11 → Session refresh handling
  12 → Android back button
  1 → Real audio recording
  5 → Image upload + compression

Phase 2 — Make it complete (Weeks 3-4)
  14 → Notifications inbox
  15 → Search
  16 → Onboarding flow
  19 → Report/Block UI
  4 → Real IAP (RevenueCat)
  6 → Offline handling

Phase 3 — Polish + store prep (Weeks 5-6)
  17 → User-created challenges
  18 → Events + RSVP
  23 → Story creation
  24 → Android release signing + AAB
  25 → iOS build
  27 → Crashlytics
  28 → App Store assets
  29 → Account deletion
  30 → Privacy / EULA checkbox
```
