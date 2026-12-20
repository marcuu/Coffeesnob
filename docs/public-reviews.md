# Public review import

Caffiends launches with very few member reviews. To give venues a starting
signal, we seed **published public reviews**: coffee bloggers, magazines and
creators such as Flat White Frank. Each one is attributed, paraphrased, linked
to its original, and given an **authenticity assessment** that decides
whether it is imported and how much it counts in venue scores.

- Per-candidate results: [public-reviews-audit.md](./public-reviews-audit.md) (generated)
- Data: `lib/public-reviews/dataset.ts` (types, base venues and the original candidates), per-city files in `lib/public-reviews/data/` (London, Manchester, Bristol, Scotland, North & Midlands, Regions, plus `coverage.ts` for thinly covered hosted venues, `flat-white-frank.ts` for owner-relayed Flat White Frank scores and `flat-white-frank-boards.ts` for his ranked city boards; merged via `data/index.ts`), `lib/public-reviews/sources.ts` (sources)
- Logic: `lib/public-reviews/authenticity.ts`, `plan.ts`, `sql.ts`, `audit.ts`
- Output: `supabase/seeds/public_reviews.sql` (generated, runs on `npm run db:reset`)
- Schema: `supabase/migrations/20261219000000_public_review_provenance.sql`

## How imported reviews are stored

Each source becomes one reviewer account (`reviewers.is_external_source =
true`, `external_profile_url` set) with an internal, non-deliverable email,
no password and no identity. These accounts cannot sign in and are not added
to `allowed_users`. Their reviews are ordinary `reviews` rows, so they use
the bucket/rank model and the scoring pipeline unchanged.

Every imported review has exactly one `review_provenance` row:

| Column | Meaning |
|---|---|
| `import_key` | Stable dataset key; the seed upserts on it |
| `source_url`, `source_name`, `source_id` | Where the review came from |
| `source_observed` | What we actually saw: a verbatim caption/headline or the short excerpt a search index returned |
| `source_rating` | The source's own rating as published (`4/5 stars`, `7.8/10`), if any |
| `rating_basis` | `explicit` (the source gave a rating or superlative) or `inferred` (we read the bucket from prose) |
| `authenticity_score`, `authenticity_verdict`, `authenticity_signals` | Output of `assessAuthenticity` |
| `import_weight` | Multiplier applied to the review's weight in the scoring pipeline |

Member reviews have no provenance row. On venue pages, imported reviews show
a **Public review · Verified / Probable / Unconfirmed source** badge, a link
to the original, and a short note explaining that less certain imports count
for less.

### Rating translation

Sources rate in different ways (stars, scores out of 10, prose, "best so
far"). Each candidate records an `implied10` (1-10), which picks the bucket
with the same thresholds the pairwise-ranking backfill used: ≥ 7 pilgrimage,
≥ 4 detour, otherwise convenience. Within each (source, bucket), reviews are
ranked by `implied10`, best first, with ties broken by key. The displayed
`rating_overall` then comes from the usual `compute_rating_overall(bucket,
rank, bucket_size)`, so it reflects the source's *relative* ordering in our
model. The source's own rating is kept verbatim in `source_rating`.

`coffee5` and `vibe5` are set from what the source says. When a source does
not assess one axis, the candidate's `notes` say so and a neutral 3 is used
(chain anchors use 2). A source must speak to coffee quality to be imported
at all.

## Authenticity assessment

"Authenticity" means: is this a genuine, independent, first-hand review of
*this* venue by an identifiable reviewer, and did we observe it ourselves?
It deliberately excludes freshness (the pipeline's recency decay already
discounts old reviews) and whether we agree with the verdict.

`assessAuthenticity(evidence)` is pure and deterministic. It sums six
weighted components (0-1 each) and returns the score, a verdict and signed
signals:

| Component | Weight | Inputs |
|---|---|---|
| identity | 0.20 | author kind (publication 1, named blogger 0.9, pseudonymous creator 0.75, anonymous 0.3) adjusted by track record |
| provenance | 0.25 | verbatim caption 1, owner-supplied screenshot 0.9, indexed page 0.85, second-hand summary 0.4, unverified 0 |
| corroboration | 0.10 | independent outlets reporting the same verdict |
| specificity | 0.15 | concrete, checkable detail (drinks, roaster, layout, prices) |
| venue fidelity | 0.15 | exact venue 1, branch unverified 0.5; × 0.8 when the named roaster contradicts the venue record (guest roasters rotate, so this is soft) |
| independence | 0.15 | no conflict 1, disclosed commercial context 0.6, undisclosed 0.1 |

A **conflicting** flag (the review's facts disagree with other sources)
subtracts 0.15.

Hard gates force **rejected** whatever the score:

- the review could not be confirmed to exist (`unverified`)
- the review is about a different branch or isn't a venue review (`venueMatch: mismatch`)
- an undisclosed commercial conflict of interest, such as a competing roaster reviewing a rival
- no identifiable, accountable author (anonymous one-liners, aggregator summaries)

Verdicts: **verified** ≥ 0.85, **probable** ≥ 0.65, **uncertain** ≥ 0.45,
otherwise **rejected**.

### Decision and weight

- `rejected` → not imported.
- No observable verdict (`rating.basis = "none"`) or venue not listed → **held**: recorded in the audit, not imported.
- Otherwise **imported**, with `import_weight = score × (1 for explicit, 0.85 for inferred ratings)`.

`recomputeReviewWeights` multiplies each imported review's per-axis weight by
`import_weight`. Two more rules keep imports from being near-zero:

- Source accounts are **`beaned`** (the pre-vetted anchor tier, see
  [seed-palates.md](./seed-palates.md)), so the new-account tenure and
  consistency penalties don't apply. The seed sets this on every run. Their
  profile shows the "Trusted contributor" label.
- Imported reviews get a **recency floor** of
  `SCORING_CONSTANTS.IMPORT_RECENCY_FLOOR` (0.25), so a years-old guide entry
  still counts. Member reviews have no floor.

The weight is then `import_weight × geomean(1, max(recency, 0.25), 1)`.
That's about 0.49 on average across the current imports, against about 0.85
for member reviews. Tune the floor, or move a source back to `active`, to
shift that balance.

## Coverage (December 2026)

594 candidates from 89 sources: **566 imported** (332 verified, 213 probable,
21 uncertain), 14 held, 14 rejected. Imports cover 198 venues, 176 of them
added by the import (`NEW_VENUES`), across 27 UK towns and cities. The
largest contributors are European Coffee Trip, Brian's Coffee Spot, Time
Out, Best Coffee Guide, Double Skinny Macchiato, the World's 100 Best
Coffee Shops UK list, Sprudge, The Infatuation and Harden's.

A second December 2026 pass (`data/coverage.ts`) added 196 imports aimed at
hosted venues with little or no coverage. Its venue slugs match the hosted
database's own slugs, so they need no alias. It found two dataset venues
reported closed since import (Grindsmith Deansgate, Mrs Atha's Leeds); no
new reviews were added for them, and their earlier imports are unchanged.

`data/flat-white-frank.ts` holds 21 Flat White Frank scores out of 10
relayed by the project owner in two batches, across Cardiff, Birmingham,
London, Manchester and Sheffield (18 of them for venues new to the dataset).
The relayed Rosslyn and Federal scores now live in the boards file below,
under the same import keys. His posts are not search-indexed, so these use
`secondhand_summary` provenance and link to his profile; that keeps them at
probable or uncertain with an import weight of about 0.57–0.70. Replace the
URL and date and raise the provenance to `verbatim_caption` once a post is
located. Lift Coffee Shoreditch's address and some postcodes (Donald's,
Common Origin) are outward-code only or unconfirmed. Where the relayed name
left the branch open (Workshop, Donald's, "WatchHouse
Clapham" mapped to Northcote Road, "Spread on the Common" mapped to Lavender
Hill), the review is `branch_unverified`. The Coffee Bar Collective's two
relayed scores (8.5, 8.7) are recorded once at their mean.

`data/flat-white-frank-boards.ts` holds 50 scores from four Flat White
Frank Instagram story boards ("Top Flat Whites Leeds", "Top 10 London"
pages 1–2, "Top 10 Manchester", all "as of August 26" 2026), read from
screenshots the project owner supplied. Each board shows his most recent
score for a shop. They use the `owner_screenshot` provenance (0.9: the
exact text was seen, but not at a linkable URL), link to his profile and
are dated to the story, so they import as probable at weight about 0.77
(0.69 for Nostos "Westminster", mapped to St James's as
`branch_unverified`). Kapow and Sonder were scored for their decaf flat
whites. The boards add 28 venues new to the dataset and supersede the
earlier held or caption-based entries for Nostos Battersea, Riffs,
Grapefruit and Prufrock, plus the relayed Rosslyn and Federal scores,
keeping those import keys so live rows update rather than duplicate.

The audit lists the full breakdown.

### Rating conventions

When a source gives no score, `implied10` follows a fixed convention so the
same kind of evidence lands in the same place:

| Evidence | `implied10` |
|---|---|
| Time Out stars: 3/5, 4/5, 5/5 | 6, 8, 9.5 (explicit) |
| Infatuation or other numeric scores | the score, rescaled (explicit) |
| Inclusion in a curated best-of or specialty guide (European Coffee Trip city guides, Sprudge, Londonist, Leeds List, ...) | 8 |
| Named best in an area or city ("best in Sheffield", Harden's "best in the area" survey quote) | 8.5–9 |
| Top 20 of Batch's UK top 100; Telegraph top 10; national top-44 list | 8.5 |
| Rest of Batch's top 100 | 8 |
| Brian's Coffee Spot write-up (the blog only features places it recommends) | 7.5 |
| Brian's Coffee Spot award winner | 8 |
| Best Coffee Guide listing | 7–7.5 |
| Ranked in a city list with specific praise (Time Out city lists, flat-white rankings, survey winners) | 8.5–9 |
| Positive prose with specific praise of the coffee | 7.5–8 |

Guide-inclusion entries are marked `specificity: "low"` because the listing
alone says little about the cup. Where a source names a multi-branch brand
without the branch, the entry is `venueMatch: "branch_unverified"`, which
halves its venue-fidelity component. Generally one review per source per
venue. Venues that sources report as closed are not added.

## Research method and its limits (December 2026)

- Research used web search only. The research environment could not open
  pages on most hosts: TikTok, Instagram and most news sites were blocked.
  Every candidate's `observed` field therefore records exactly what was
  visible (a caption from the search index, or an excerpt the index returned
  for that URL). Nothing was imported from claims we could not tie to a URL.
- **Flat White Frank** posts on TikTok/Instagram. Captions name the venue and
  roaster but usually not the verdict. Four reviews have a verdict visible in
  the caption or in press interviews (Nostos, Riffs, Grapefruit, Greytone)
  and are imported. Nine more are **held**: the visit is confirmed, but the
  verdict is in the video. Watch them, fill in `rating`/`coffee5`/`vibe5`, and
  regenerate. Post dates come from the TikTok video ID (`tiktokPostedOn`);
  the method is checked against a caption that names Christmas Eve.
- Summaries are our own paraphrases. We quote at most a few words.
- Some listing pages show no publication date. Those candidates use a
  placeholder date, noted in `notes`. It affects only recency decay.
- User-review platforms (Trustpilot, Foursquare, Google, aggregators) were
  evaluated but fall to the anonymous-author gate. Bean reviews and
  competitor-published reviews are rejected too.

### Venue data issues found during research

The import does not change existing venues, but the research turned up
these discrepancies in `supabase/seed.sql`, recorded in candidate notes:

- `origin-charlotte-street` says 65 Charlotte Street (W1T); Origin's flagship is 65 Charlotte Road, Shoreditch (EC2A).
- `workshop-marylebone` says 75 Wigmore Street; Workshop moved from there to Barrett Street.
- `hatch-cardiff` (Hard Lines, 57 Castle Arcade): that unit is Coffee Barker, which serves Hard Lines beans. Hard Lines' own counters were in Castle Emporium and Central Market.
- `round-hill-bath` describes a weekday cafe; sources say the roastery is closed to the public, with a market stall instead.
- `square-mile-bethnal-green`: sources say Square Mile has no cafe of its own.
- `takk-northern-quarter`, `north-tea-power-mcr`, `department-leather-lane` are listed as closed by some sources.
- Roaster mismatches vs. reviews (Takk, Small St, Brew Lab, Curators).
- `brew-lab-edinburgh`: recent sources report Origin taking over the Brew Lab site in 2024.
- `workshop-marylebone`: newer listings mark the Marylebone café as closed.

## Adding or updating reviews

1. Add a candidate to the city file in `lib/public-reviews/data/` with the
   `review()` helper (`data/helpers.ts`): the URL, what you observed, a
   paraphrased `summary`, the `rating` (`inferred(…)` / `explicit(…)`) and
   axes, and only the `evidence` fields that differ from `DEFAULT_EVIDENCE`.
   Add the source to `sources.ts` if it is new, and the venue to that file's
   `venues` with `venue()` if it is not seeded yet. Venue `brew_methods`
   must come from `BREW_METHODS` (a test checks this, and slug uniqueness).
2. `npm run public-reviews:generate` rewrites the seed SQL and the audit.
3. `npm test` checks the dataset and that the generated files are in sync.
4. Locally, `npm run db:reset` applies it. For a hosted project, run
   `supabase/seeds/public_reviews.sql` in the SQL editor after the migration.
   It is idempotent and skips (with a NOTICE) any review whose venue slug
   doesn't exist there.

## Hosted (production) database

The hosted database's venues were created separately and use different
slugs for many of the same cafés (`prufrock-coffee-leather-lane` vs the
dataset's `prufrock-coffee`). `lib/public-reviews/hosted.ts` holds:

- `HOSTED_VENUE_ALIASES`: dataset slug → hosted slug for the *same branch*
  (checked by address). The seed prefers the hosted venue when it exists and
  skips inserting the dataset venue, so no duplicate is created. Different
  branches of one brand (Fortitude York Place vs Hamilton Place, General
  Merchants Ormeau Road vs Upper Newtownards Road, Missing Bean Turl Street
  vs the roastery) stay separate venues.
- `HOSTED_FALLBACK_VENUES`: open base-seed venues the hosted database lacks
  (Small Street, Machina, Tamper, Curators). Locally they are no-ops.

Reviews for base-seed venues that are closed, chains, or have known record
problems (Brew Lab, North Tea Power, Workshop Marylebone, Pret, Caffè Nero)
are skipped on the hosted database.

When new venues appear on the hosted site, add aliases before re-running the
seed. Applied to production on 2026-12-19: migration
`public_review_provenance`, then the seed. The seed added 78 venues and
293 reviews from 59 source accounts (9 skipped as above). The scoring
pipeline was then run (Scoring Run workflow), scoring all venues and draining
the queue. The first run gave imports an average weight of ≈0.14 (as `active`
accounts with heavy recency decay). Sources were then made `beaned` and the
import recency floor added, and scoring was run again.

Removing a candidate from the dataset does not delete an already-imported
row. Delete it by `import_key`:
`delete from reviews where id = (select review_id from review_provenance where import_key = '…');`
