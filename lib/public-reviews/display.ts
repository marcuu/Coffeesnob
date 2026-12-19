// Display helpers for imported public reviews on venue pages.

import type { AuthenticityVerdict } from "./authenticity";

export type ReviewProvenanceSummary = {
  source_name: string;
  source_url: string;
  source_rating: string | null;
  authenticity_verdict: Exclude<AuthenticityVerdict, "rejected">;
  authenticity_score: number;
};

/**
 * PostgREST embeds a 1:1 child as an object, but older clients and some
 * query shapes return a single-element array. Normalise to object | null.
 */
export function normaliseProvenance(
  raw: ReviewProvenanceSummary | ReviewProvenanceSummary[] | null | undefined,
): ReviewProvenanceSummary | null {
  if (!raw) return null;
  if (Array.isArray(raw)) return raw[0] ?? null;
  return raw;
}

const VERDICT_LABEL: Record<ReviewProvenanceSummary["authenticity_verdict"], string> = {
  verified: "Verified source",
  probable: "Probable source",
  uncertain: "Unconfirmed source",
};

export function verdictLabel(v: ReviewProvenanceSummary["authenticity_verdict"]): string {
  return VERDICT_LABEL[v];
}

export function provenanceTooltip(p: ReviewProvenanceSummary): string {
  const rating = p.source_rating ? ` Original rating: ${p.source_rating}.` : "";
  return (
    `Imported from ${p.source_name} and paraphrased by Caffiends.${rating} ` +
    `Authenticity ${p.authenticity_verdict} (${Number(p.authenticity_score).toFixed(2)}); ` +
    "imported reviews count for less in venue scores the less certain we are of them."
  );
}
