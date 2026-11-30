# FORGE — Stronger Together

A Flutter + Supabase application foundation for a community centred on brotherhood, accountability, support, mentorship and personal growth.

> **Delivery status: production-oriented engineering candidate, not production-certified.** The source includes a redesigned brand foundation, a real Supabase-auth-only session model, an initial RLS-protected database migration, and the existing Flutter feature surfaces. Live backend configuration, feature-by-feature integration, device QA, independent security testing, and deployment remain required before public release.

## Requirements

- Flutter SDK compatible with Dart `^3.11.0`
- Android Studio / Xcode for native builds
- A Supabase project
- Supabase CLI for database migrations

## Configure Supabase

Copy .env.example to .env and fill in your project URL and publishable/anon key. The app reads these as Dart compile-time environment variables. The local .env file is ignored by Git.

```bash
flutter pub get
flutter run --dart-define-from-file=.env
```

The anon/publishable key is intended for client use only when Row Level Security is correctly configured. **Never use a Supabase `service_role` key in Flutter, Android resources, iOS resources, CI artifacts, or this repository.**

### Password reset links

The app sends password recovery links back to `forge://reset-password`. Add this exact URL under **Supabase Dashboard → Authentication → URL Configuration → Redirect URLs**. If the Password recovery email template has a custom redirect link, use `{{ .RedirectTo }}` instead of `{{ .SiteURL }}` so the app callback is preserved. The mobile app is registered to open this URL and lets the user set a new password.

## Database setup

Review the migration, then apply it to a staging project first:

```bash
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
```

The initial migration creates profiles, posts, comments, likes, conversations, memberships, messages, communities, events, challenges, notifications, reports, blocks, private storage buckets, and baseline RLS policies.

Enable email confirmation in Supabase Auth before public onboarding. Configure SMTP for reliable production delivery, password recovery redirect URLs, allowed redirect URLs, and appropriate Auth rate limits/CAPTCHA in the Supabase dashboard.

## Important current product boundaries

- Local/demo authentication fallback has been removed. A local cached profile is never treated as proof of identity.
- Demo sign-in is disabled.
- Profile verification is not inferred or automatically granted.
- Wallet transfers and stored-value balances are not production-enabled. Do not enable money movement until server-authoritative ledger design, idempotency, reconciliation, payment-provider integration, fraud controls, and jurisdiction-specific legal review are complete.
- Conversation membership writes are intentionally closed in the initial migration until an invitation/acceptance workflow is implemented.
- Challenge progress is intentionally not client-writable until server-verified check-ins are implemented.
- The app's existing screens/providers still require end-to-end wiring and validation against your own Supabase schema. A screen existing is not evidence that its workflow is production complete.

## Build and validate

```bash
flutter analyze
flutter test
flutter build apk --release --dart-define-from-file=.env
```

Run Android and iOS tests on physical devices, including slow/failed networks, expired sessions, email confirmation, account recovery, upload failures, and concurrent messaging. Use a separate staging Supabase project and test accounts.

## Repository layout

- `lib/core`: app configuration, routing, theme
- `lib/features` / `lib/screens`: application surfaces
- `lib/providers`: state and data access
- `lib/models`: data models
- `supabase/migrations`: versioned database schema and policies
- `brand`: visual identity rules
- `docs`: operational and security notes

## Security reporting

Do not disclose vulnerabilities publicly. Report them to the project owner with reproducible steps and affected versions. Do not include real user data, secrets, or production tokens in reports.


