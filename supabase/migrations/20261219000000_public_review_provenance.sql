-- Public review imports: provenance + authenticity assessment.
--
-- Researched public reviews (bloggers, magazines, creators such as Flat White
-- Frank) are imported as ordinary reviews written by per-source reviewer
-- accounts, so they flow through the bucket/rank model and the scoring
-- pipeline unchanged. Each imported review gets exactly one
-- review_provenance row recording where it came from, what we observed, and
-- the authenticity assessment from lib/public-reviews/authenticity.ts.
--
-- Member-written reviews have no provenance row. The scoring pipeline
-- multiplies an imported review's per-axis weight by import_weight.
-- See docs/public-reviews.md. All changes are additive.

alter table public.reviewers
  add column if not exists is_external_source boolean not null default false,
  add column if not exists external_profile_url text;

create index if not exists reviewers_is_external_source_idx
  on public.reviewers (is_external_source);

create table if not exists public.review_provenance (
  review_id            uuid primary key references public.reviews(id) on delete cascade,
  -- Stable dataset key (lib/public-reviews/dataset.ts); the seed upserts on it.
  import_key           text not null unique,
  source_id            text not null,
  source_name          text not null,
  source_url           text not null check (source_url like 'https://%'),
  -- Verbatim caption/headline or the short excerpt we actually saw.
  source_observed      text not null,
  source_published_on  date,
  -- The source's own rating as published ("4/5 stars", "7.8/10"), if any.
  source_rating        text,
  rating_basis         text not null check (rating_basis in ('explicit', 'inferred')),
  authenticity_score   numeric(4, 3) not null check (authenticity_score between 0 and 1),
  authenticity_verdict text not null
    check (authenticity_verdict in ('verified', 'probable', 'uncertain')),
  authenticity_signals jsonb not null default '[]'::jsonb,
  -- Multiplier applied to this review's weight by the scoring pipeline.
  import_weight        numeric(4, 3) not null check (import_weight between 0 and 1),
  assessed_on          date not null,
  notes                text,
  created_at           timestamptz not null default now()
);

create index if not exists review_provenance_source_idx
  on public.review_provenance (source_id);

alter table public.review_provenance enable row level security;

-- Same visibility as reviews. Writes are service-role / seed only.
drop policy if exists "review_provenance_select" on public.review_provenance;
create policy "review_provenance_select"
  on public.review_provenance for select
  to authenticated
  using (public.is_allowed_email());
