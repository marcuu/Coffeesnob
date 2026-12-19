// Builders for the per-city candidate files. They fill in the evidence
// defaults that fit most guide/blog entries so each record states only what
// differs. Every default is still assessed by `assessAuthenticity`.

import type { CandidateEvidence, CandidateRating, CandidateReview, NewVenue } from "../dataset";

export const DEFAULT_EVIDENCE: CandidateEvidence = {
  provenance: "indexed_page",
  corroboration: 0,
  specificity: "medium",
  roasterCheck: "not_stated",
  venueMatch: "exact",
  conflictOfInterest: "none",
  consistency: "consistent",
};

export type ReviewInput = Omit<CandidateReview, "evidence" | "rating"> & {
  rating: CandidateRating;
  evidence?: Partial<CandidateEvidence>;
};

export function review(input: ReviewInput): CandidateReview {
  return { ...input, evidence: { ...DEFAULT_EVIDENCE, ...input.evidence } };
}

/** Inferred rating shorthand. */
export function inferred(implied10: number, rationale: string): CandidateRating {
  return { basis: "inferred", implied10, rationale };
}

/** Explicit rating shorthand. */
export function explicit(sourceRating: string, implied10: number): CandidateRating {
  return { basis: "explicit", sourceRating, implied10 };
}

export function venue(v: Omit<NewVenue, "notes"> & { notes?: string }): NewVenue {
  return {
    ...v,
    notes: v.notes ? `${v.notes} Added by the public-review import.` : "Added by the public-review import.",
  };
}

export type CityData = { venues: NewVenue[]; candidates: CandidateReview[] };

export const BCS_UK_2026_URL =
  "https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126";

/** Best Coffee Shops UK 2026 list entry, as reported by Time Out. */
export function bcsUk2026(
  slug: string,
  label: string,
  summary: string,
  opts: { url?: string; coffee5?: number; vibe5?: number } = {},
): CandidateReview {
  return review({
    key: `bcsuk26-${slug}`,
    sourceId: "best-coffee-shops-uk",
    venueSlug: slug,
    venueLabel: label,
    url: opts.url ?? BCS_UK_2026_URL,
    publishedOn: "2026-01-21",
    observed: `Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names ${label}.`,
    summary,
    rating: inferred(8.5, "Selected for a curated national top-44 list."),
    coffee5: opts.coffee5 ?? 5,
    vibe5: opts.vibe5 ?? 4,
    evidence: { corroboration: 1, specificity: "low" },
  });
}
