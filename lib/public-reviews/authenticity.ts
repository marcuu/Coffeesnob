// Authenticity assessment for imported public reviews.
//
// Pure, deterministic, explainable. Every imported review carries an
// `AuthenticityEvidence` record describing what we could actually verify
// about it; `assessAuthenticity` turns that into a 0-1 score, a verdict and a
// list of signed signals so the reasoning is auditable in
// docs/public-reviews-audit.md.
//
// "Authenticity" here means: is this a genuine, independent, first-hand
// review of *this* venue by an identifiable reviewer, and did we observe it
// ourselves? It deliberately does NOT include freshness — the scoring
// pipeline already decays old reviews via recency — or whether we agree with
// the verdict. See docs/public-reviews.md.

export type AuthorKind =
  | "publication" // editorial outlet with named staff (Time Out, The Infatuation, Which?)
  | "named_blogger" // individually identifiable long-running blogger
  | "pseudonymous_creator" // consistent public persona, real name withheld
  | "anonymous"; // no stable identity (one-off user review, unsigned page)

export type TrackRecord = "extensive" | "established" | "limited" | "unknown";

export type Provenance =
  | "verbatim_caption" // we saw the exact title/caption text attached to the URL
  | "owner_screenshot" // exact text seen in a screenshot of the source's own post, supplied by the project owner; not at a linkable URL
  | "indexed_page" // URL confirmed in a search index with matching page content
  | "secondhand_summary" // claim only seen via a third party's summary
  | "unverified"; // could not confirm the review exists at all

export type Specificity = "high" | "medium" | "low";
export type RoasterCheck = "match" | "mismatch" | "not_stated";
export type VenueMatch = "exact" | "branch_unverified" | "mismatch";
export type ConflictOfInterest = "none" | "disclosed" | "undisclosed";
export type Consistency = "consistent" | "conflicting";

export type AuthenticityEvidence = {
  authorKind: AuthorKind;
  trackRecord: TrackRecord;
  provenance: Provenance;
  /** Independent outlets reporting the same verdict on the same venue. */
  corroboration: number;
  /** Concrete, checkable detail: drinks, roaster, layout, staff, prices. */
  specificity: Specificity;
  /** Roaster named in the review vs. the venue record's `roasters`. */
  roasterCheck: RoasterCheck;
  venueMatch: VenueMatch;
  conflictOfInterest: ConflictOfInterest;
  /** Do the review's own facts (dates, address, founding) agree with other sources? */
  consistency: Consistency;
};

export type AuthenticityVerdict = "verified" | "probable" | "uncertain" | "rejected";

export type AuthenticitySignal = {
  key: string;
  /** Contribution to the final score (already weighted). */
  delta: number;
  note: string;
};

export type AuthenticityAssessment = {
  score: number; // 0-1, 3dp
  verdict: AuthenticityVerdict;
  signals: AuthenticitySignal[];
  /** Hard gate that forced a rejection, if any. */
  gate: string | null;
};

export const AUTHENTICITY_WEIGHTS = {
  identity: 0.2,
  provenance: 0.25,
  corroboration: 0.1,
  specificity: 0.15,
  venueFidelity: 0.15,
  independence: 0.15,
} as const;

export const VERDICT_THRESHOLDS = {
  verified: 0.85,
  probable: 0.65,
  uncertain: 0.45,
} as const;

const IDENTITY: Record<AuthorKind, number> = {
  publication: 1,
  named_blogger: 0.9,
  pseudonymous_creator: 0.75,
  anonymous: 0.3,
};
const TRACK_RECORD_ADJ: Record<TrackRecord, number> = {
  extensive: 0,
  established: -0.05,
  limited: -0.15,
  unknown: -0.3,
};
const PROVENANCE: Record<Provenance, number> = {
  verbatim_caption: 1,
  owner_screenshot: 0.9,
  indexed_page: 0.85,
  secondhand_summary: 0.4,
  unverified: 0,
};
const SPECIFICITY: Record<Specificity, number> = { high: 1, medium: 0.7, low: 0.35 };
const VENUE_MATCH: Record<VenueMatch, number> = {
  exact: 1,
  branch_unverified: 0.5,
  mismatch: 0,
};
const ROASTER_MULT: Record<RoasterCheck, number> = {
  match: 1,
  not_stated: 1,
  // Guest roasters rotate, so a mismatch is a soft flag, not a rejection.
  mismatch: 0.8,
};
const INDEPENDENCE: Record<ConflictOfInterest, number> = {
  none: 1,
  disclosed: 0.6,
  undisclosed: 0.1,
};
const CONFLICTING_PENALTY = 0.15;
const UNDISCLOSED_COI_CAP = 0.35;

const clamp01 = (x: number) => Math.min(1, Math.max(0, x));
const round3 = (x: number) => Math.round(x * 1000) / 1000;

export function verdictFor(score: number): AuthenticityVerdict {
  if (score >= VERDICT_THRESHOLDS.verified) return "verified";
  if (score >= VERDICT_THRESHOLDS.probable) return "probable";
  if (score >= VERDICT_THRESHOLDS.uncertain) return "uncertain";
  return "rejected";
}

export function assessAuthenticity(e: AuthenticityEvidence): AuthenticityAssessment {
  const W = AUTHENTICITY_WEIGHTS;
  const signals: AuthenticitySignal[] = [];
  const push = (key: string, raw: number, weight: number, note: string) => {
    signals.push({ key, delta: round3(clamp01(raw) * weight), note });
  };

  push(
    "identity",
    IDENTITY[e.authorKind] + TRACK_RECORD_ADJ[e.trackRecord],
    W.identity,
    `${e.authorKind.replace(/_/g, " ")}, ${e.trackRecord} track record`,
  );
  push("provenance", PROVENANCE[e.provenance], W.provenance, e.provenance.replace(/_/g, " "));
  push(
    "corroboration",
    0.4 + 0.3 * Math.max(0, e.corroboration),
    W.corroboration,
    `${e.corroboration} independent corroborating source${e.corroboration === 1 ? "" : "s"}`,
  );
  push("specificity", SPECIFICITY[e.specificity], W.specificity, `${e.specificity} specificity`);
  push(
    "venue_fidelity",
    VENUE_MATCH[e.venueMatch] * ROASTER_MULT[e.roasterCheck],
    W.venueFidelity,
    `venue ${e.venueMatch.replace(/_/g, " ")}; roaster ${e.roasterCheck.replace(/_/g, " ")}`,
  );
  push(
    "independence",
    INDEPENDENCE[e.conflictOfInterest],
    W.independence,
    `conflict of interest: ${e.conflictOfInterest}`,
  );

  let score = signals.reduce((s, x) => s + x.delta, 0);

  if (e.consistency === "conflicting") {
    score -= CONFLICTING_PENALTY;
    signals.push({
      key: "consistency",
      delta: -CONFLICTING_PENALTY,
      note: "facts conflict with other sources",
    });
  }

  let gate: string | null = null;
  if (e.provenance === "unverified") gate = "review could not be confirmed to exist";
  else if (e.authorKind === "anonymous" && e.trackRecord === "unknown") {
    gate = "no identifiable, accountable author";
  } else if (e.venueMatch === "mismatch") gate = "review is not about this venue";
  else if (e.conflictOfInterest === "undisclosed") {
    score = Math.min(score, UNDISCLOSED_COI_CAP);
    gate = "undisclosed commercial conflict of interest";
  }

  score = round3(clamp01(score));
  const verdict: AuthenticityVerdict = gate ? "rejected" : verdictFor(score);
  return { score: gate ? Math.min(score, UNDISCLOSED_COI_CAP) : score, verdict, signals, gate };
}

export type RatingBasis = "explicit" | "inferred" | "none";

const RATING_BASIS_MULT: Record<RatingBasis, number> = {
  explicit: 1,
  // We translated prose sentiment into a bucket ourselves; trust it less.
  inferred: 0.85,
  none: 0,
};

/**
 * Multiplier applied to an imported review's per-axis weight in the scoring
 * pipeline. Member reviews have no provenance row and use 1.
 */
export function importWeightMultiplier(
  assessment: Pick<AuthenticityAssessment, "score" | "verdict">,
  ratingBasis: RatingBasis,
): number {
  if (assessment.verdict === "rejected") return 0;
  return round3(clamp01(assessment.score * RATING_BASIS_MULT[ratingBasis]));
}

/**
 * TikTok video IDs embed the post time: the top 32 bits are Unix seconds.
 * Used to date captions we can see in a search index but cannot open.
 */
export function tiktokPostedOn(videoId: string): string {
  const seconds = Number(BigInt(videoId) >> 32n);
  return new Date(seconds * 1000).toISOString().slice(0, 10);
}
