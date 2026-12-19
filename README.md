# Caffiends

Next.js 15 + Supabase scaffold.

## Tech stack

- **Framework:** Next.js 15 (App Router, Turbopack)
- **Language:** TypeScript
- **Auth / DB / Storage:** Supabase (Google OAuth, Postgres with RLS)
- **Styling:** Tailwind CSS v4 + shadcn/ui (Radix primitives)
- **Validation:** Zod v4
- **Testing:** Vitest
- **Package manager:** npm

See `AGENTS.md` for project conventions and `docs/architecture.md` for the
architecture overview.

## Getting started

Prerequisites: Node 20+, Docker running (for the local Supabase stack).

```bash
npm install
npm run db:start            # boots local Supabase in Docker
cp .env.example .env.local  # then paste the API URL + anon key from db:start output
npm run dev                 # http://localhost:3000
```

The first `db:start` applies `supabase/migrations/` and runs `supabase/seed.sql`,
which creates three email/password test users (all password `password123`):

| email                      | display name |
| -------------------------- | ------------ |
| alice@caffiends.local      | Alice        |
| bob@caffiends.local        | Bob          |
| carol@caffiends.local      | Carol        |

...along with ~30 UK venues and a handful of reviews. A second seed file,
`supabase/seeds/public_reviews.sql`, then adds ~130 more venues and imports
~500 attributed public reviews (Flat White Frank, Brian's Coffee Spot, Time
Out, European Coffee Trip, Sprudge and others) across 27 UK towns and cities,
each with an authenticity assessment. See [docs/public-reviews.md](docs/public-reviews.md).
The `/venues` page includes an **All cities / specific city** dropdown filter
driven by cities present in the database, and defaults to sorting venues by
displayed score (high to low).

### Useful URLs when the stack is up

- App / leaderboard (public): http://localhost:3000
  - Logged-out visitors see the score-desc leaderboard with "Sign in to personalise".
  - Signed-in users see the personalised ranked feed with sidebar, aha reveal, and nudge.
  - `/onboarding` redirects to `/` with a 308.
- Venues (auth-gated): http://localhost:3000/venues
- Supabase Studio: http://localhost:54323
- Inbucket (emails): http://localhost:54324
- Postgres: `postgresql://postgres:postgres@localhost:54322/postgres`

To wipe and re-seed:

```bash
npm run db:reset
```

### Signing in locally

The login page offers a magic-link flow. Enter one of the seeded emails (or
any email — Supabase local accepts all), click **Send magic link**, then open
Inbucket at http://localhost:54324 and click the link in the received email.
Google OAuth on the same page is disabled locally unless you configure
`[auth.external.google]` in `supabase/config.toml`.

### Production setup

Run the SQL in `supabase/migrations/` against your Supabase project (easiest:
`supabase db push` with the project linked), then insert your email into
`allowed_users` so RLS will allow reads/writes.

## Scripts

```bash
npm run dev         # Next dev server (Turbopack)
npm run build       # production build
npm run start       # run production build
npm run lint        # next lint
npm run typecheck   # tsc --noEmit
npm test            # vitest run
npm run test:watch  # vitest watch
npm run db:start    # supabase start (local stack)
npm run db:stop     # supabase stop
npm run db:reset    # re-apply migrations + re-seed
npm run public-reviews:generate  # rebuild the public-review seed SQL + audit from lib/public-reviews/ (dataset.ts + data/)
```

## Environment variables

See `.env.example`:

- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`

## Theme notes

- Color tokens are defined in `app/globals.css` via `@theme` and have dedicated
  dark-mode overrides in `@media (prefers-color-scheme: dark)`.
- When adding new UI states, use semantic tokens (`--color-muted`,
  `--color-foreground`, `--color-accent-soft`, etc.) instead of hardcoded light
  values so onboarding and modal surfaces remain legible in both themes.

## Scoring model

Reviews capture two 1-5 slider inputs (**Coffee** and **Vibe**, both
required) plus a Michelin-style **bucket** (Pilgrimage / Detour /
Convenience). The review flow at `/venues/[slug]/review` walks through:

1. **Bucket** — pick where this venue lands in your list.
2. **Tournament** — binary-search the new venue's rank within that bucket
   via head-to-head comparisons (skipped if the bucket is empty).
3. **Coffee + Vibe** — two 1-5 sliders, both required. No auto-fill default.
4. **Notes** — visit date and an optional free-text review.
5. **Reveal** — animated "lands at #N of M pilgrimages" card with the
   chosen coffee + vibe scores.

`rating_overall` is derived smallint storage from
`(bucket, rank_position, bucket_size)` rather than a free-form 1–10
slider. The scoring pipeline computes weighted venue composites for
`overall`, `coffee`, and `vibe`. The previous six-axis schema (taste, body,
aroma, ambience, service, value) was collapsed into the two axes above —
existing reviews were mapped automatically by halving and rounding the
relevant 3-axis averages. See `docs/ranking.md` for the bucketed-ranking
design + the two-axis collapse, and `docs/scoring.md` for the
weighted-scoring model.

Your personal ranked list lives at `/list` — drag to reorder within or
across buckets.
