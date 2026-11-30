# FORGE production readiness checklist

This checklist is deliberately evidence-based. A checked item means evidence exists; it does not imply a general certification.

## Implemented in this delivery
- [x] Supabase credentials are build-time configuration, not hard-coded project defaults.
- [x] No local/demo authentication fallback.
- [x] Session identity is derived from Supabase Auth.
- [x] Demo sign-in is disabled.
- [x] User verification is not fabricated in the client profile projection.
- [x] Password policy enforced in the auth service (minimum 12 characters).
- [x] Initial PostgreSQL schema and RLS migration included.
- [x] Private storage buckets and owner-path upload policies included.
- [x] Wallet money movement is explicitly out of scope until a secure ledger is designed.

## Required before public launch
- [ ] Apply migration to staging; inspect all policies with Supabase advisor and SQL tests.
- [ ] Complete invitation and acceptance flows for DMs/group conversations.
- [ ] Implement server-side notification creation and push delivery (FCM/APNs).
- [ ] Wire every feed, comment, like, profile, messaging, community, event and challenge action to real database operations.
- [ ] Implement block-aware visibility and message delivery rules across every query and realtime channel.
- [ ] Add moderation queue, admin roles, audit trail and report resolution workflows. Admin authority must be server controlled, never client-settable.
- [ ] Add server-side rate limits, CAPTCHA/abuse controls and account enumeration protections.
- [ ] Validate media content, size, ownership and lifecycle server-side; scan risky uploads where appropriate.
- [ ] Add account deletion/export workflows and retention policy.
- [ ] Add privacy policy, terms, community guidelines, consent and age eligibility decisions.
- [ ] Add automated unit, widget, integration, RLS and adversarial tests.
- [ ] Run dependency, secret, static analysis and mobile security scans.
- [ ] Test Android/iOS release builds on physical devices and real network conditions.
- [ ] Configure backups, restore drills, monitoring, crash reporting and incident response.
- [ ] Complete accessibility, performance, load and resilience testing.
- [ ] Complete legal review for target markets and app-store policy compliance.

## Important schema review notes
The migration is a secure starting point, not a complete final authorization model. In particular, verify the intended public profile visibility, anonymous-post identity exposure, block enforcement, group membership lifecycle, admin moderation access, and storage read access. Anonymous posts must hide author identity from ordinary clients while preserving controlled moderator access. Do not rely on Flutter UI hiding to enforce privacy.
