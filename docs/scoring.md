# Weighted scoring for Caffiends

## Context

Caffiends computes venue scores from two review inputs on a 1-5 scale:
**`rating_coffee_5`** (the cup itself) and **`rating_vibe_5`** (everything
around it). The pipeline scales these to a 1-10 internal representation
(multiply by 2) so existing aggregation, prior, and confidence machinery
keeps operating on a single scale. The goal is the moat mechanism described
in `AGENTS.md`: reviews from experienced and critical reviewers count more
than reviews from casual contributors, applied per-axis so expertise in one
domain doesn't leak into others.

The previous six-axis schema (taste / body / aroma / ambience / service /
value) was collapsed into the two axes above by migration
`20260428000000_two_axis_collapse.sql`. See `docs/ranking.md` for the
backfill mapping and rationale.

## Non-goals

- `rating_overall` is derived from `(bucket, rank_position, bucket_size)`
  via `compute_rating_overall(...)`, not user-entered. See
  `docs/ranking.md`.
- `rating_coffee` (the legacy nullable column) is untouched.
- Review form captures two sliders (coffee + vibe) plus the bucket choice
  and pairwise tournament; the six axis sliders no longer exist.
- No public reviewer profiles or follow graph.
- No auth or allowlist changes.

## Section 1: Schema additions

All changes in a new timestamped migration under `supabase/migrations/`. Do
not edit the existing init migration.

Add to `reviewers` table:

- `status text not null default 'active' check (status in ('beaned', 'invited', 'active'))`
- Partial index: `create index reviewers_status_idx on public.reviewers(status) where status != 'active'`

New table `reviewer_axis_weights`:

- `reviewer_id uuid references reviewers(id) on delete cascade`
- `axis text check (axis in ('overall', 'coffee', 'vibe'))`
- `weight numeric(4,3) not null default 0.500 check (weight >= 0 and weight <= 3)`
- `review_count_in_axis int not null default 0`
- `updated_at timestamptz not null default now()`
- Primary key `(reviewer_id, axis)`

New table `reviewer_tenure`:

- `reviewer_id uuid primary key references reviewers(id) on delete cascade`
- `tenure_score numeric(4,3) not null default 0.100 check (tenure_score >= 0 and tenure_score <= 1)`
- `consistency_score numeric(4,3) not null default 0.500 check (consistency_score >= 0 and consistency_score <= 1)`
- `updated_at timestamptz not null default now()`

New table `review_weights` — cached computed weight per review per axis:

- `review_id uuid references reviews(id) on delete cascade`
- `axis text check (axis in ('overall', 'coffee', 'vibe'))`
- `weight numeric(5,4) not null check (weight >= 0 and weight <= 1)`
- `computed_at timestamptz not null default now()`
- Primary key `(review_id, axis)`

New table `venue_axis_scores` — output read by the UI:

- `venue_id uuid references venues(id) on delete cascade`
- `axis text check (axis in ('overall', 'coffee', 'vibe'))`
- `score numeric(4,2) not null check (score >= 1 and score <= 10)`
- `confidence numeric(4,3) not null check (confidence >= 0 and confidence <= 1)`
- `effective_review_count numeric(6,2) not null`
- `raw_review_count int not null`
- `last_calculated_at timestamptz not null default now()`
- Primary key `(venue_id, axis)`

### RLS

All four new tables: readable by any allowlisted user via `is_allowed_email()`
(confidence and review counts are surfaced in the UI for transparency).
Writable only by the service role — populated by the scoring pipeline, never
by user actions. RLS policies must be in the same migration as the table DDL.

**Exception — public leaderboard:** `public.venues` and
`public.venue_axis_scores` additionally carry an `anon`-role SELECT policy
(`venues_anon_select` and `venue_axis_scores_anon_select`, added in
`20260419110000_anon_select_venues.sql`) so that the landing page (`/`) can
render a score-desc leaderboard for unauthenticated visitors. All other tables
— `reviews`, `reviewers`, `reviewer_axis_weights`, `reviewer_tenure`,
`review_weights`, `scoring_dirty_queue` — remain allowlist-gated and are not
readable by the `anon` role.

### No triggers

Do not add triggers that recompute scores on review insert. Scoring is batched
(Section 4). The existing `reviews_stats_trigger` on `public.reviews` stays
as-is.

### Pipeline reads

PostgREST returns at most 1000 rows per request (the Supabase default), and
long `in.(…)` filters overflow the request URL. Every pipeline read goes
through `selectRows` in `lib/scoring/pipeline.ts`, which splits id lists into
chunks of 200 and pages each query with `range` under a stable order. The
**Scoring Run** GitHub Actions workflow (`.github/workflows/scoring-run.yml`)
runs `npm run scoring:run` against the hosted database nightly (02:43 UTC)
and on manual dispatch, using the repo's `SUPABASE_SERVICE_ROLE_KEY` secret.
`vercel.json` does not schedule `/api/scoring/run`; this workflow is the
nightly run.

## Section 2: Pure functions in `lib/scoring/`

New directory `lib/scoring/`. All functions here are pure — no database
access, no imports from `utils/supabase/*`.

### File `lib/scoring/weights.ts`

```typescript
export type Axis = 'overall' | 'coffee' | 'vibe';

export type ReviewerState = {
  id: string;
  status: 'beaned' | 'invited' | 'active';
  createdAt: Date;
  reviewCount: number;
  tenureScore: number;
  consistencyScore: number;
  axisWeights: Record<Axis, number>;
  reviewsByAxis: Record<Axis, number>;
};

export type ReviewForWeighting = {
  id: string;
  reviewerId: string;
  visitedOn: Date;
  scores: Partial<Record<Axis, number>>;
};

export const SCORING_CONSTANTS = {
  RECENCY_HALF_LIFE_DAYS: 540,
  COMPLETENESS_FULL_THRESHOLD: 3,
  COMPLETENESS_PARTIAL_MULTIPLIER: 0.7,
  STATUS_BASE_WEIGHT: { beaned: 3.0, invited: 1.0, active: 0.5 },
  AXIS_COUNT_SATURATION: 20,
  AXIS_COUNT_MAX_MULTIPLIER: 1.5,
  TENURE_MONTHS_WEIGHT: 0.5,
  TENURE_COUNT_WEIGHT: 0.5,
  TENURE_MONTHS_SATURATION: 12,
  TENURE_COUNT_SATURATION: 50,
  PRIOR_SCORE_BY_AXIS: { overall: 6.0, coffee: 6.0, vibe: 6.0 },
  PRIOR_STRENGTH: 2.0,                 // how much evidence to leave `forming`
  SETTLED_CONFIDENCE_THRESHOLD: 0.75,  // confidence for full precision/authority
};

export function computeReviewWeight(
  reviewer: ReviewerState,
  review: ReviewForWeighting,
  axis: Axis,
  now: Date
): number;

export function computeReviewerAxisWeight(
  reviewer: { status: ReviewerState['status']; createdAt: Date },
  reviewsInAxis: number,
  validationsPositive: number,  // default 0 until validations ship
  validationsNegative: number   // default 0 until validations ship
): number;

export function computeReviewerTenure(
  reviewer: { createdAt: Date; reviewCount: number },
  now: Date
): number;

export function computeReviewerConsistency(
  reviewerScores: number[]  // all scores across all reviews/axes
): number;
```

`computeReviewWeight` formula (PRD Workstream D — quality only, co-equal):

```
daysSinceVisit = (now - visitedOn) / 86400000
recency = min(1, Math.exp(-daysSinceVisit / RECENCY_HALF_LIFE_DAYS))
base = Math.min(reviewer.axisWeights[axis] / 3.0, 1.0)
filledAxes = count of keys in review.scores with defined values
completeness = filledAxes >= COMPLETENESS_FULL_THRESHOLD ? 1.0 : COMPLETENESS_PARTIAL_MULTIPLIER

# Equal-weight geometric mean of the QUALITY factors. Each factor has
# identical elasticity (1/m), so no single factor can dominate.
factors = [base, recency, completeness]
if reviewer.status != 'beaned':           # seed anchors bypass these
    factors += [reviewer.tenureScore, reviewer.consistencyScore]
weight = geometricMean(factors)           # 0 if any factor is 0
return clamp(weight, 0, 1)
```

This replaced the previous raw product. Two consequences worth noting:

- **No single factor dominates.** A stale or partial review is dampened but no
  longer driven to ~0 by one factor alone (the geometric mean lifts and
  compresses the factor range upward).
- **Quality only — quantity lives elsewhere.** There is deliberately no
  platform-population or global reviewer-count term here. "One review matters
  more when a venue has few, less when many" is a property of the aggregation
  prior (`influence ≈ wᵢ / (Σw + k)`), keyed to *per-venue* evidence — not of
  per-review weight. Adding a global count here would suppress sparse-but-legit
  venues and swamp the co-equal quality factors.

**Imported public reviews.** `recomputeReviewWeights` multiplies the result
by `review_provenance.import_weight` (authenticity score × 0.85 for inferred
ratings) for imported reviews; member reviews have no provenance row and use
1. The multiplier sits outside `computeReviewWeight` so the pure function and
its golden tests are unchanged. See `docs/public-reviews.md`.

Because the geometric mean raises per-review weights, the effective-weight
floor `MIN_EFFECTIVE_WEIGHT` in `aggregation.ts` was re-derived from `0.01` to
`0.05` (a review must clear ~5% effective weight to enter the posterior).

`computeReviewerAxisWeight` formula:

```
base = STATUS_BASE_WEIGHT[reviewer.status]
countMult = Math.min(reviewsInAxis / AXIS_COUNT_SATURATION, AXIS_COUNT_MAX_MULTIPLIER)
validationRatio = (positive + 1) / (positive + negative + 2)  // Laplace smoothing
weight = base * countMult * (0.5 + validationRatio)
return clamp(weight, 0, 3.0)
```

Validations aren't yet implemented — default `positive=0`, `negative=0` which
yields a neutral ratio. Add a code comment flagging this.

`computeReviewerTenure` formula:

```
monthsActive = (now - createdAt) / (30 * 86400000)
monthsNormalised = Math.min(monthsActive / TENURE_MONTHS_SATURATION, 1.0)
countNormalised = Math.min(reviewCount / TENURE_COUNT_SATURATION, 1.0)
return TENURE_MONTHS_WEIGHT * monthsNormalised + TENURE_COUNT_WEIGHT * countNormalised
```

`computeReviewerConsistency` formula:

- If `reviewerScores.length < 5`, return `0.500` (not enough signal — see
  Section 9a).
- Bucket scores into 5 buckets: `[1-2, 3-4, 5-6, 7-8, 9-10]`.
- Compute entropy of the bucket distribution.
- Normalise by `log2(5) ≈ 2.3219` (max entropy of 5-bucket uniform).
- Return that ratio, clamped to `[0, 1]`.

### File `lib/scoring/aggregation.ts`

```typescript
export type WeightedReview = { score: number; weight: number };

export function aggregateVenueAxis(
  reviews: WeightedReview[],
  priorScore: number,
  priorStrength: number
): { score: number; confidence: number; effectiveN: number; rawCount: number };
```

Implementation:

```
filtered = reviews.filter(r => r.weight > 0.05)
if (filtered.length === 0) return { score: priorScore, confidence: 0, effectiveN: 0, rawCount: 0 }
weightedSum = sum(r.score * r.weight for r in filtered)
weightTotal = sum(r.weight for r in filtered)
posteriorScore = (weightedSum + priorScore * priorStrength) / (weightTotal + priorStrength)
confidence = weightTotal / (weightTotal + priorStrength)
return { score: posteriorScore, confidence, effectiveN: weightTotal, rawCount: filtered.length }
```

## Section 3: Pipeline in `lib/scoring/pipeline.ts`

This module does touch the database — it's the orchestration layer.

```typescript
export async function updateReviewerMetrics(supabase, reviewerIds?: string[]): Promise<{ updated: number }>;
export async function updateReviewerAxisWeights(supabase, reviewerIds?: string[]): Promise<{ updated: number }>;
export async function recomputeReviewWeights(supabase, reviewIds?: string[]): Promise<{ updated: number }>;
export async function recomputeVenueScores(supabase, venueIds?: string[]): Promise<{ updated: number; scoresMoved: number }>;
export async function runFullPipeline(supabase): Promise<PipelineRunReport>;
```

`PipelineRunReport` includes per-step counts, timing, and list of venues
whose overall score changed by `>0.3`.

Sequencing: metrics → axis weights → review weights → venue scores.
Out-of-order execution must raise a clear error.

Idempotency: every step safe to run multiple times. No partial state leakage.

Invocation: Next.js API route at `app/api/scoring/run/route.ts`, POST-only,
protected by `SCORING_CRON_SECRET` env var passed as bearer token. Run
nightly by the Scoring Run workflow (`npm run scoring:run`; see "Pipeline reads"). Not
exposed to user traffic.

Latency-sensitive path: on review insert, do NOT trigger the pipeline.
Instead, add a row to a `scoring_dirty_queue` table marking reviewer and
venue dirty. Nightly job processes the queue. Keeps review submission fast.

## Section 4: Reading scores

Replace the current simple-average aggregation. New helper in
`lib/aggregation.ts` (or wherever the existing aggregation helpers live):

```typescript
export async function getVenueScores(supabase, venueId: string): Promise<{
  axes: Record<Axis, { score: number; confidence: number; reviewCount: number }>;
  displayable: boolean;  // true if confidence on 'overall' > 0.2
}>;
```

Below confidence `0.2`, UI shows "Not yet rated" rather than a misleading
number. Update `app/venues/page.tsx` and `app/venues/[slug]/page.tsx` to read
via this helper. Update sort-by-rating logic to use `score` and filter out
`!displayable` venues from ranked lists.

## Section 5: Transparency — explain endpoint

```typescript
explainVenueScore(supabase, venueId, axis): Promise<{
  displayedScore: number;
  confidence: number;
  totalReviews: number;
  effectiveReviews: number;
  topContributors: Array<{ reviewerDisplayName: string; weightContribution: number; score: number }>;  // top 5
  recencyProfile: { last6Months: number; sixTo18Months: number; older: number };  // % of weight
  priorPull: number;
}>;
```

Surface on venue detail page behind a "How is this calculated?" disclosure.

## Section 6: Simulation harness — `scripts/simulate.ts`

`npm run scoring:simulate -- --config scenarios/example.json` reads JSON
config that overrides `SCORING_CONSTANTS`, runs the pipeline against the
current DB snapshot, outputs a diff report: venues that moved, by how much,
reviewer weight changes, summary stats. Build before any tuning.

Example config:

```json
{
  "description": "Test halving the recency half-life",
  "overrides": { "RECENCY_HALF_LIFE_DAYS": 270 }
}
```

## Section 7: Testing requirements

Tests in `__tests__/scoring/`.

Pure function unit tests (Vitest):

- `weights.test.ts`: tabulated input/output pairs for every function. Edge
  cases: zero reviews, visit date = now, 10-year-old reviews, all-zero
  weights, malformed axis values.
- `aggregation.test.ts`: zero-review case returns prior; one-review case
  pulled strongly toward prior; many-review case converges on weighted mean;
  all-zero-weight case returns prior.

Property-based tests (fast-check):

- Review weight always in `[0, 1]`.
- Venue score always in `[1, 10]`.
- Confidence always in `[0, 1]`.
- Adding a review can't decrease venue confidence.
- Adding identical reviews asymptotically pulls score toward that score's
  value.

Golden dataset regression test:

- `__tests__/scoring/golden.test.ts` loads 50 venues × 500 reviews × 30
  reviewers fixture.
- Asserts specific scores within `±0.05` tolerance.
- PRs changing these values require conscious fixture update with PR comment
  explaining why.

Pipeline integration tests:

- Against test Supabase instance, not mocked.
- Idempotency: running full pipeline twice produces identical results.
- Ordering: running steps out of order produces clear error.

## Section 8: Rollout sequence

Each PR updates `AGENTS.md` and `docs/scoring.md`.

- **PR 1** (merged): Schema migration only. Empty tables. No app behaviour
  change.
- **PR 2** (merged): Pure functions in `lib/scoring/weights.ts` and
  `lib/scoring/aggregation.ts` with unit, property-based (`fast-check`), and
  golden-fixture test coverage in `__tests__/scoring/`. No DB integration.
- **PR 3** (merged): Pipeline implementation (`lib/scoring/pipeline.ts`), API
  route (`POST /api/scoring/run` with `SCORING_CRON_SECRET` bearer auth),
  `npm run scoring:run` / `npm run scoring:backfill` CLIs, and a
  `scoring_dirty_queue` table populated by a trigger on `public.reviews`.
  Run backfill in staging first, inspect output, then production. App still
  reads from old aggregation.
- **PR 4** (merged): Switch read path to `venue_axis_scores`. Behind feature flag
  `SCORING_USE_WEIGHTED`. Compare for a week. Keep old aggregation code
  intact under flag — do not clean up in this PR.
- **PR 5** (merged): Remove feature flag and old aggregation. Add explain UI.
- **PR 6**: Simulation harness.

## Section 9: Non-negotiables

- No external API calls or DB access in `lib/scoring/weights.ts` or
  `lib/scoring/aggregation.ts`. Pure functions only.
- No rounding in intermediate computations. Round only at display time: 1
  decimal for scores, 2 for confidence.
- All scoring constants in `SCORING_CONSTANTS`. No magic numbers elsewhere.
- Pipeline must be idempotent. Partial runs re-runnable safely.
- `venue_axis_scores` is write-only from the scoring pipeline.
- RLS policies for new tables in the same migration as the table DDL.

## Section 9a: Decisions locked in

- Reviewer status is SQL-managed: `status text not null default 'active'
  check (status in ('beaned', 'invited', 'active'))` on `reviewers`.
  Promotion to `beaned` via SQL, no admin UI.
- New reviewer consistency default is `0.500`. Reviewers with fewer than 5
  scored values across their review history receive this default from
  `computeReviewerConsistency`, independent of tenure.
- Simulation harness ships in PR 6. No tuning of `SCORING_CONSTANTS` is
  permitted in PRs 1-5. If tuning becomes necessary mid-rollout, pull the
  harness forward — do not tune blind.
- **Beaned reviewer anchor treatment** (added PR 4): beaned reviewers bypass
  the new-account penalties so a single beaned review can anchor an otherwise
  empty venue. Specifically: (a) `computeReviewerAxisWeight` skips the
  count-based saturation for beaned reviewers once `reviewsInAxis >= 1`, and
  (b) `computeReviewWeight` uses `1.0` in place of `tenureScore` and
  `consistencyScore` for beaned reviewers. Recency and completeness still
  apply. `PRIOR_STRENGTH` was lowered from `5.0` to `3.0` so one beaned
  review (weight ≈ 1.0) produces `confidence ≈ 0.25 > 0.2` and displays in
  the UI. It was lowered again, to `2.0` (December 2026), so a single
  imported public review at `import_weight` ≈ 0.57–0.7 also clears the 0.2
  display threshold (`0.57 / 2.57 ≈ 0.22`). Non-beaned reviewers are unaffected by these bypasses.

## Section 10: Deliberate omissions at MVP

- No reviewer validation table (helpful/disagree). Weighting formula has
  placeholder defaulting to neutral.
- No chain vs independent handling. UK third-wave split is less stark than
  Japanese restaurant platforms — revisit with real data.
- No recency-bucketed separate analytics. The explain endpoint surfaces
  bucket percentages for transparency only.

## Section 11: Interaction with the bucketed ranking system + two-axis collapse

The Phase 1 ranking migration (`docs/ranking.md`) makes `rating_overall` a
derived smallint computed from `(bucket, rank_position, bucket_size)`
rather than a slider value. The Phase 1 two-axis migration
(`20260428000000_two_axis_collapse.sql`) drops the six-axis sliders and
replaces them with `rating_coffee_5` / `rating_vibe_5`. Notes for this
pipeline:

1. **`rating_overall` is no longer a free-form 1-10 input.** For a given
   reviewer the value within a bucket is constrained to a 4-wide band
   (pilgrimage 7–10, detour 4–7, convenience 1–4). The pipeline's `overall`
   axis input therefore loses some resolution at single-bucket granularity.
2. **Coffee and vibe axes read 1-5 columns scaled to 1-10.** The pipeline
   reads `rating_coffee_5` / `rating_vibe_5` and multiplies by 2 (so the
   value range becomes 2-10). The aggregate clamps to `[1, 10]` at write
   time. Priors stay at 6.0 — the same midpoint they were on the 1-10
   slider scale.
3. **Old `'experience'` rows are deleted by the two-axis migration** in
   `reviewer_axis_weights`, `review_weights`, and `venue_axis_scores`. The
   axis CHECK constraints are tightened to `('overall', 'coffee', 'vibe')`
   (path (a) from the brief). The next pipeline run after the migration
   populates fresh `'vibe'` rows.
4. **Low-N confidence at the venue level.** If a venue has only 1–2 reviews
   in a single user's pilgrimage bucket, the per-bucket band-mapping
   forces `rating_overall` to the top of the band (10 for `bucket_size = 1`,
   9 or 10 for `bucket_size = 2`), which combined with a high beaned-reviewer
   weight may inflate the venue's posterior score relative to the prior.
   The Bayesian prior at 6.0 with `PRIOR_STRENGTH = 2.0` pulls a single
   weight-1 review at score 10 to a posterior of `(10 + 6×2) / (1 + 2) ≈ 7.3`,
   so the displayed score remains conservative; but the loss of slider
   resolution does mean the top of the band gets used more often than the
   slider previously allowed. **This is documented rather than fixed**:
   addressing it would likely involve interpolating within the band based
   on `rank_position` rather than `round()`-ing the linear formula, and is
   out of scope for the bucketed-ranking PR.

## Section 11: Dual-Population Behaviour (Simulation)

The Bramford simulation (`simulation/`) introduces synthetic reviewers and
reviews into the same database. The pipeline treats both populations uniformly
with one exception:

### What the pipeline does (unchanged)

Steps 1–4 run on **all** reviewers — real and synthetic. Synthetic reviewers
have `status = 'active'` so their base credibility weight is `0.5` (not the
`3.0` anchor given to `beaned` reviewers). After writing 20+ reviews their
axis weight saturates at `0.5 × 1.5 = 0.75`. Bramford venue scores are
therefore populated via the standard pipeline without any special casing.

### What is filtered

**Display-time population prior only.** `lib/scoring/population-prior.ts`
exports `fetchRealReviewerWeightPrior()`, which queries `reviewer_axis_weights`
with `reviewers.is_synthetic = false`. This function is the sole source of
the `populationPrior` argument to `applyColdStartSmoothing()` for new real
users. Synthetic reviewers don't contaminate the "what does a typical human
credibility weight look like" baseline.

### Invariant

Real-city leaderboards are 100% real reviews. Synthetic reviewers can only
post against `is_fictional = true` venues — enforced by a gate in
`submitRankedReview` (`app/venues/[slug]/review/actions.ts`) that checks
the venue's `is_fictional` flag before accepting the submission.

### Recovery after schema change

If a migration makes old synthetic reviews invalid (e.g., an axis is renamed),
truncate all rows where `is_synthetic = true` in `reviews`, `review_weights`,
and `venue_axis_scores` for Bramford venues, then re-run
`npm run simulation:bootstrap`.

## Section 12: Maturity & portrayal (confidence-aware display)

The score is computed exactly as above; this layer governs how *settled* it is
and therefore how it may be shown (PRD "Confidence-Aware Quality Portrayal &
Weighting Separation", Workstreams A–C).

### Maturity state

`lib/scoring-display.ts → deriveMaturity({ displayable, confidence })` is the
single source of truth (no component recomputes it):

| State         | Condition                                           |
|---------------|-----------------------------------------------------|
| `forming`     | not `displayable` (not enough trusted reviews yet)  |
| `provisional` | `displayable` and `confidence < SETTLED_CONFIDENCE_THRESHOLD` |
| `settled`     | `confidence ≥ SETTLED_CONFIDENCE_THRESHOLD`         |

`maturity` is attached to `OverallScoreSummary`, `VenueScores`, `RankedVenue`,
and `VenueScoreExplanation`, so leaderboard, venue page, and profile all read
one value. At cohort scale most venues sit in `forming`/`provisional` — that is
the default surface, by design.

### Display precision scales with confidence

`getScoreDisplay(score, maturity)` (you cannot render a decimal you haven't
earned):

- `forming` → no number; "Not enough trusted reviews yet."
- `provisional` → clean whole number (e.g. `7`). **Never a decimal**, and
  never an approximate notation (`~`, `≈`, ranges) — uncertainty is carried
  by the `Provisional` tag and the muted typographic treatment, not by
  fuzzing the number.
- `settled` → one decimal (e.g. `8.4`). The decimal is earned; gaining it
  is the provisional→settled moment.

Typographic authority mirrors maturity via `.score-value[data-maturity=…]` in
`app/globals.css` (provisional reads lighter; settled at full weight) — tones
stay on the existing semantic tokens.

### Input vs output legibility

The leaderboard is framed as the community's converged estimate; "Your List" is
framed as personal input (a ranking, not a verdict). Personal-input numbers use
a quieter typographic role than the community-output score so the two layers
are never conflated.

## Section 13: The responsiveness ↔ stability dial (Marcus-tunable)

| Constant                       | Default | Controls                                              |
|--------------------------------|---------|------------------------------------------------------|
| `PRIOR_STRENGTH` (k)           | `2.0`   | Evidence needed to leave `forming`; higher = stabler |
| `SETTLED_CONFIDENCE_THRESHOLD` | `0.75`  | Confidence for full precision + full authority       |
| `RECENCY_HALF_LIFE_DAYS`       | `540`   | Recency vs convergence balance                       |

Lower thresholds/`k` = early reviews count harder (responsive, swingable);
higher = demands more evidence (stable, slower). Ship with defaults.

## Section 14: Seed trusted palates (Option A)

At launch the model can't yet identify good palates, so a hand-picked seed set
is crowned `beaned` (the anchor tier) so their reviews anchor scores from day
one. Mechanism: `lib/scoring/seed-palates.ts` (an auditable registry — each
entry records *why*) applied via `npm run scoring:seed-palates`. The selection
**rule** is Marcus's values call (see `docs/seed-palates.md`); the code ships the
mechanism only. Seed status is transitional — measured credibility (Section 15)
should take over as data accrues.

## Section 15: Instrumentation to validate principle 1 (Workstream F — planned)

Principle 1 ("credible palates exist and are identifiable") is the riskiest
assumption and has no ground truth for subjective taste, so it must be
falsifiable cheaply with the cohort:

- **Predictive validity:** when a venue transitions `provisional → settled`,
  log per early reviewer the gap between their original score and the settled
  score; aggregate into a per-reviewer calibration metric.
- **Inter-rater agreement:** periodically compare agreement among trusted
  reviewers against a random-pair baseline.

Storage is internal analytics, service-role only (no new authenticated
surface); a simple admin view suffices. This is deferred to a follow-up: it
needs new tables + a service-role report, which should land as its own migration
and admin surface rather than riding this portrayal/weighting change.
