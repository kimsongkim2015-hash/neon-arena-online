# Neon Arena Online

The browser game runs from `index.html`. Supabase provides email/password authentication, per-account saves and the shared leaderboard.

## Cloud behavior

- Sign up, confirm the email if requested, and sign in on each device.
- Saves use version checks. If two devices change the same save, choose which copy to keep in the account dialog.
- The leaderboard is casual and based on client-reported game results. It is not cheat-resistant.
- The Supabase publishable key is intentionally included in the browser. Never add a service-role key or database password to this repository.
- Online administrator access requires the server-controlled `arena_admin: true` app metadata flag on a Supabase Auth user. Administrator test sessions cannot write cloud saves or scores.

The database schema is in `supabase/schema.sql`. Apply it only to a new project.

