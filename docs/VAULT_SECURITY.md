# Vault Privacy Boundary

Apply `supabase/migrations/202611110001_secure_vault_and_profiles.sql` to the
Supabase project before releasing the Vault UI. The migration removes anonymous
rows from `posts`, deletes their private-bucket media objects, and moves eligible
text posts into `vault_posts`. Legacy posts without text are not migrated.

The ordinary community feed now accepts and returns only
`posts.is_anonymous = false`. Anonymous submissions use the
`create_vault_post` RPC. It stores the post without an author ID and assigns a
stable pseudonym within a single thread. The encrypted-at-rest `vault_author_map`
and `vault_thread_aliases` tables have RLS enabled and no client grants or RLS
policies. Their rows are covered by the database's encryption at rest, but the
author UUID is not separately field-encrypted. The mobile app uses only the
publishable key; never put a Supabase service-role key in the app.

Profile updates are limited by PostgreSQL column grants to presentation fields.
Users cannot change `tier`, verification, XP, streak, reputation, online state,
ratings, or review counts through the Data API.

## Operational limits

- A service-role credential can still read the author mapping. Keep that
  credential only in a trusted server environment.
- Two-person approval, de-anonymization audit records, abuse reporting, and
  moderator tooling still need a trusted backend workflow before production.
- The migration intentionally removes attached legacy Vault media because its
  signed storage URL can contain the account UUID. New Vault images remain
  disabled until a privacy-preserving media pipeline is implemented.
- The migration has not been applied to a remote Supabase project from this
  workspace. Review and apply it through the project's normal migration flow.
