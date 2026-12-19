// Turns the researched candidate list into an import plan: authenticity
// verdicts, import/hold/reject decisions, and the bucket/rank/rating values
// each imported review will carry. Pure — the SQL and audit generators
// (lib/public-reviews/sql.ts, audit.ts) only format this plan.

import type { ReviewBucket } from "@/lib/types";
import { computeRatingOverall } from "@/lib/ranking/binary-tournament";
import {
  assessAuthenticity,
  importWeightMultiplier,
  type AuthenticityAssessment,
  type RatingBasis,
} from "./authenticity";
import type { CandidateReview, NewVenue } from "./dataset";
import type { PublicSource } from "./sources";

export type CandidateStatus = "imported" | "held" | "rejected";

export type AssessedCandidate = {
  candidate: CandidateReview;
  source: PublicSource;
  assessment: AuthenticityAssessment;
  status: CandidateStatus;
  reason: string;
  importWeight: number;
};

export type PlannedImport = AssessedCandidate & {
  status: "imported";
  venueSlug: string;
  bucket: ReviewBucket;
  rankPosition: number;
  ratingOverall: number;
  coffee5: number;
  vibe5: number;
  ratingBasis: Exclude<RatingBasis, "none">;
  sourceRating: string | null;
  body: string;
};

export type ImportPlan = {
  assessedOn: string;
  assessed: AssessedCandidate[];
  imports: PlannedImport[];
  sources: PublicSource[];
  venues: NewVenue[];
};

/** Same thresholds the pairwise-ranking backfill used for rating_overall. */
export function bucketForImplied(implied10: number): ReviewBucket {
  if (implied10 >= 7) return "pilgrimage";
  if (implied10 >= 4) return "detour";
  return "convenience";
}

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

export function formatBody(c: CandidateReview, source: PublicSource): string {
  const [y, m] = c.publishedOn.split("-");
  const when = `${MONTHS[Number(m) - 1]} ${y}`;
  return `${c.summary}\n\nParaphrased from ${source.displayName} (${source.platform}, ${when}).`;
}

function decide(
  c: CandidateReview,
  a: AuthenticityAssessment,
  knownVenues: Set<string>,
): { status: CandidateStatus; reason: string } {
  if (a.verdict === "rejected") {
    return { status: "rejected", reason: a.gate ?? `authenticity ${a.score} below threshold` };
  }
  if (c.rating.basis === "none") return { status: "held", reason: c.rating.reason };
  if (!c.venueSlug) return { status: "held", reason: "venue not listed" };
  if (!knownVenues.has(c.venueSlug)) {
    return { status: "held", reason: `venue slug '${c.venueSlug}' not in seed or NEW_VENUES` };
  }
  return { status: "imported", reason: `authenticity ${a.verdict}` };
}

export function validateCandidates(candidates: readonly CandidateReview[]): string[] {
  const errors: string[] = [];
  const keys = new Set<string>();
  for (const c of candidates) {
    if (keys.has(c.key)) errors.push(`duplicate key ${c.key}`);
    keys.add(c.key);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(c.publishedOn)) errors.push(`${c.key}: bad publishedOn`);
    if (!/^https:\/\//.test(c.url)) errors.push(`${c.key}: url must be https`);
    if (!c.observed.trim()) errors.push(`${c.key}: observed is required`);
    if (c.rating.basis !== "none") {
      const { implied10 } = c.rating;
      if (!(implied10 >= 1 && implied10 <= 10)) errors.push(`${c.key}: implied10 out of range`);
      for (const [name, v] of [["coffee5", c.coffee5], ["vibe5", c.vibe5]] as const) {
        if (!Number.isInteger(v) || (v as number) < 1 || (v as number) > 5) {
          errors.push(`${c.key}: ${name} must be an integer 1-5`);
        }
      }
    }
  }
  return errors;
}

export function buildImportPlan(input: {
  candidates: readonly CandidateReview[];
  sources: readonly PublicSource[];
  newVenues: readonly NewVenue[];
  existingVenueSlugs: readonly string[];
  assessedOn: string;
}): ImportPlan {
  const errors = validateCandidates(input.candidates);
  if (errors.length) throw new Error(`Invalid public review candidates:\n${errors.join("\n")}`);

  const sourceMap = new Map(input.sources.map((s) => [s.id, s]));
  const knownVenues = new Set([...input.existingVenueSlugs, ...input.newVenues.map((v) => v.slug)]);

  const assessed: AssessedCandidate[] = input.candidates.map((c) => {
    const source = sourceMap.get(c.sourceId);
    if (!source) throw new Error(`${c.key}: unknown source ${c.sourceId}`);
    const assessment = assessAuthenticity({
      authorKind: source.authorKind,
      trackRecord: source.trackRecord,
      ...c.evidence,
    });
    const { status, reason } = decide(c, assessment, knownVenues);
    const importWeight =
      status === "imported" ? importWeightMultiplier(assessment, c.rating.basis) : 0;
    return { candidate: c, source, assessment, status, reason, importWeight };
  });

  // Rank within each (source, bucket) by implied score, best first. Ties
  // break on key so the plan is deterministic.
  const groups = new Map<string, AssessedCandidate[]>();
  for (const a of assessed) {
    if (a.status !== "imported" || a.candidate.rating.basis === "none") continue;
    const bucket = bucketForImplied(a.candidate.rating.implied10);
    const g = `${a.source.id}|${bucket}`;
    groups.set(g, [...(groups.get(g) ?? []), a]);
  }

  const imports: PlannedImport[] = [];
  const seenVisit = new Set<string>();
  for (const [g, members] of groups) {
    const bucket = g.split("|")[1] as ReviewBucket;
    const implied = (a: AssessedCandidate) =>
      a.candidate.rating.basis === "none" ? 0 : a.candidate.rating.implied10;
    members.sort((x, y) => implied(y) - implied(x) || x.candidate.key.localeCompare(y.candidate.key));
    members.forEach((a, i) => {
      const c = a.candidate;
      if (c.rating.basis === "none" || !c.venueSlug) return;
      const visit = `${c.venueSlug}|${a.source.id}|${c.publishedOn}`;
      if (seenVisit.has(visit)) {
        throw new Error(`${c.key}: duplicate (venue, source, date) ${visit}`);
      }
      seenVisit.add(visit);
      imports.push({
        ...a,
        status: "imported",
        venueSlug: c.venueSlug,
        bucket,
        rankPosition: (i + 1) * 1000,
        ratingOverall: computeRatingOverall(bucket, i + 1, members.length),
        coffee5: c.coffee5!,
        vibe5: c.vibe5!,
        ratingBasis: c.rating.basis,
        sourceRating: c.rating.basis === "explicit" ? c.rating.sourceRating : null,
        body: formatBody(c, a.source),
      });
    });
  }
  imports.sort((x, y) => x.candidate.key.localeCompare(y.candidate.key));

  const usedSources = new Set(imports.map((i) => i.source.id));
  const usedVenues = new Set(imports.map((i) => i.venueSlug));
  return {
    assessedOn: input.assessedOn,
    assessed,
    imports,
    sources: input.sources.filter((s) => usedSources.has(s.id)),
    venues: input.newVenues.filter((v) => usedVenues.has(v.slug)),
  };
}
