// Domain types matching supabase/migration.sql.
// Keep this file in sync with the SQL schema; prefer generating types from
// the Supabase CLI once the project is connected.

export type BrewMethod =
  | "espresso"
  | "filter"
  | "pour_over"
  | "batch_brew"
  | "aeropress"
  | "cold_brew";

export interface Reviewer {
  id: string;
  display_name: string;
  username: string | null;
  avatar_url: string | null;
  bio: string | null;
  home_city: string | null;
  status: "beaned" | "invited" | "active";
  review_count: number;
  venues_reviewed_count: number;
  first_review_at: string | null;
  last_review_at: string | null;
  seen_ranking_onboarding_at: string | null;
  /** True for per-source accounts that hold imported public reviews. */
  is_external_source?: boolean;
  external_profile_url?: string | null;
  created_at: string;
  updated_at: string;
}

export interface Venue {
  id: string;
  slug: string;
  name: string;
  address_line1: string;
  address_line2: string | null;
  city: string;
  postcode: string;
  country: string;
  latitude: number | null;
  longitude: number | null;
  website: string | null;
  instagram: string | null;
  roasters: string[];
  brew_methods: BrewMethod[];
  has_decaf: boolean | null;
  has_plant_milk: boolean | null;
  notes: string | null;
  photo_url: string | null;
  created_by: string;
  created_at: string;
  updated_at: string;
}

export type ReviewBucket = "pilgrimage" | "detour" | "convenience";

export interface Review {
  id: string;
  venue_id: string;
  reviewer_id: string;
  rating_overall: number;
  rating_coffee_5: number;
  rating_vibe_5: number;
  bucket: ReviewBucket;
  rank_position: number;
  body: string;
  visited_on: string;
  is_synthetic?: boolean;
  created_at: string;
  updated_at: string;
}

// One row per imported public review (docs/public-reviews.md). Member
// reviews have none.
export interface ReviewProvenance {
  review_id: string;
  import_key: string;
  source_id: string;
  source_name: string;
  source_url: string;
  source_observed: string;
  source_published_on: string | null;
  source_rating: string | null;
  rating_basis: "explicit" | "inferred";
  authenticity_score: number;
  authenticity_verdict: "verified" | "probable" | "uncertain";
  authenticity_signals: Array<{ key: string; delta: number; note: string }>;
  import_weight: number;
  assessed_on: string;
  notes: string | null;
  created_at: string;
}

export interface ReviewComparison {
  id: string;
  reviewer_id: string;
  winning_review_id: string | null;
  losing_review_id: string | null;
  result: "better" | "worse" | "same";
  created_at: string;
}

// One entry per comparison made during a tournament. Captured client-side and
// replayed server-side on submit so the persistence layer can validate the
// claimed rank position. step_index is 0-based and monotonic within a
// tournament; against_review_id is the existing review the new venue was
// compared against at that step.
export type ComparisonHistory = Array<{
  against_review_id: string;
  result: "better" | "worse" | "same";
  step_index: number;
}>;

export type RatingAxis =
  | "rating_overall"
  | "rating_coffee_5"
  | "rating_vibe_5";

export const RATING_AXES: readonly RatingAxis[] = [
  "rating_overall",
  "rating_coffee_5",
  "rating_vibe_5",
] as const;
