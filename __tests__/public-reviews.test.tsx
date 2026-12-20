import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

import {
  assessAuthenticity,
  importWeightMultiplier,
  tiktokPostedOn,
  verdictFor,
  type AuthenticityEvidence,
} from "@/lib/public-reviews/authenticity";
import { renderAudit } from "@/lib/public-reviews/audit";
import { HOSTED_FALLBACK_VENUES, HOSTED_VENUE_ALIASES } from "@/lib/public-reviews/hosted";
import { CANDIDATE_REVIEWS, NEW_VENUES } from "@/lib/public-reviews/dataset";
import { normaliseProvenance, provenanceTooltip, verdictLabel } from "@/lib/public-reviews/display";
import { loadImportPlan, seedVenueSlugs } from "@/lib/public-reviews";
import { bucketForImplied, buildImportPlan, validateCandidates } from "@/lib/public-reviews/plan";
import { PUBLIC_SOURCES } from "@/lib/public-reviews/sources";
import { renderImportSql, sourceEmail, sqlLiteral } from "@/lib/public-reviews/sql";
import { BREW_METHODS } from "@/lib/validators";

const ROOT = join(__dirname, "..");

const strong: AuthenticityEvidence = {
  authorKind: "publication",
  trackRecord: "extensive",
  provenance: "indexed_page",
  corroboration: 2,
  specificity: "high",
  roasterCheck: "match",
  venueMatch: "exact",
  conflictOfInterest: "none",
  consistency: "consistent",
};

describe("tiktokPostedOn", () => {
  it("decodes the post date from a TikTok video id", () => {
    // Caption of this video is "It was christmas eve babe".
    expect(tiktokPostedOn("7452043873041255713")).toBe("2024-12-24");
  });
});

describe("assessAuthenticity", () => {
  it("rates a corroborated, specific publication review as verified", () => {
    const a = assessAuthenticity(strong);
    expect(a.verdict).toBe("verified");
    expect(a.gate).toBeNull();
    expect(a.score).toBeGreaterThanOrEqual(0.85);
  });

  it("score is the sum of its signal deltas when no gate applies", () => {
    const a = assessAuthenticity({ ...strong, consistency: "conflicting", specificity: "low" });
    const sum = a.signals.reduce((s, x) => s + x.delta, 0);
    expect(a.score).toBeCloseTo(sum, 3);
    expect(a.signals.some((s) => s.key === "consistency" && s.delta < 0)).toBe(true);
  });

  it.each<[Partial<AuthenticityEvidence>, string]>([
    [{ provenance: "unverified" }, "could not be confirmed"],
    [{ venueMatch: "mismatch" }, "not about this venue"],
    [{ conflictOfInterest: "undisclosed" }, "conflict of interest"],
    [{ authorKind: "anonymous", trackRecord: "unknown" }, "accountable author"],
  ])("hard-gates %o", (patch, gateText) => {
    const a = assessAuthenticity({ ...strong, ...patch });
    expect(a.verdict).toBe("rejected");
    expect(a.gate).toContain(gateText);
    expect(a.score).toBeLessThan(0.45);
  });

  it("treats a roaster mismatch as a soft penalty, not a rejection", () => {
    const a = assessAuthenticity({ ...strong, roasterCheck: "mismatch" });
    const b = assessAuthenticity(strong);
    expect(a.verdict).not.toBe("rejected");
    expect(a.score).toBeLessThan(b.score);
  });

  it("ranks verbatim captions above second-hand summaries", () => {
    const verbatim = assessAuthenticity({ ...strong, provenance: "verbatim_caption" });
    const secondhand = assessAuthenticity({ ...strong, provenance: "secondhand_summary" });
    expect(verbatim.score).toBeGreaterThan(secondhand.score);
  });

  it("places owner-supplied screenshots between verbatim captions and second-hand summaries", () => {
    const score = (provenance: AuthenticityEvidence["provenance"]) =>
      assessAuthenticity({ ...strong, provenance }).score;
    expect(score("owner_screenshot")).toBeLessThan(score("verbatim_caption"));
    expect(score("owner_screenshot")).toBeGreaterThan(score("indexed_page"));
    expect(score("owner_screenshot")).toBeGreaterThan(score("secondhand_summary"));
  });

  it("maps scores to verdict bands", () => {
    expect(verdictFor(0.9)).toBe("verified");
    expect(verdictFor(0.7)).toBe("probable");
    expect(verdictFor(0.5)).toBe("uncertain");
    expect(verdictFor(0.2)).toBe("rejected");
  });
});

describe("importWeightMultiplier", () => {
  it("is zero for rejected reviews and discounts inferred ratings", () => {
    expect(importWeightMultiplier({ score: 0.9, verdict: "rejected" }, "explicit")).toBe(0);
    expect(importWeightMultiplier({ score: 0.9, verdict: "verified" }, "explicit")).toBe(0.9);
    expect(importWeightMultiplier({ score: 0.9, verdict: "verified" }, "inferred")).toBeCloseTo(0.765, 3);
    expect(importWeightMultiplier({ score: 0.9, verdict: "verified" }, "none")).toBe(0);
  });
});

describe("bucketForImplied", () => {
  it("uses the same thresholds as the pairwise-ranking backfill", () => {
    expect(bucketForImplied(10)).toBe("pilgrimage");
    expect(bucketForImplied(7)).toBe("pilgrimage");
    expect(bucketForImplied(6.9)).toBe("detour");
    expect(bucketForImplied(4)).toBe("detour");
    expect(bucketForImplied(3.9)).toBe("convenience");
  });
});

describe("dataset", () => {
  it("passes validation", () => {
    expect(validateCandidates(CANDIDATE_REVIEWS)).toEqual([]);
  });

  it("references only registered sources", () => {
    const ids = new Set(PUBLIC_SOURCES.map((s) => s.id));
    for (const c of CANDIDATE_REVIEWS) expect(ids.has(c.sourceId)).toBe(true);
  });

  it("gives new venues unique slugs that match the venue schema", () => {
    const slugs = NEW_VENUES.map((v) => v.slug);
    expect(new Set(slugs).size).toBe(slugs.length);
    const allowed = new Set<string>(BREW_METHODS);
    for (const v of NEW_VENUES) {
      for (const m of v.brew_methods) expect(allowed.has(m), `${v.slug}: ${m}`).toBe(true);
      expect(v.slug).toMatch(/^[a-z0-9]+(?:-[a-z0-9]+)*$/);
    }
  });

  it("catches malformed candidates", () => {
    const bad = { ...CANDIDATE_REVIEWS[0], coffee5: 7, url: "http://x" };
    const errors = validateCandidates([bad, bad]);
    expect(errors.some((e) => e.includes("duplicate key"))).toBe(true);
    expect(errors.some((e) => e.includes("coffee5"))).toBe(true);
    expect(errors.some((e) => e.includes("https"))).toBe(true);
  });
});

describe("import plan", () => {
  const plan = loadImportPlan(ROOT);

  it("reads venue slugs out of the base seed", () => {
    const slugs = seedVenueSlugs(readFileSync(join(ROOT, "supabase/seed.sql"), "utf8"));
    expect(slugs).toContain("prufrock-coffee");
    expect(slugs).toContain("caffe-nero-bond-street");
    expect(slugs.length).toBeGreaterThanOrEqual(30);
  });

  it("imports a meaningful number of reviews and never imports a rejected one", () => {
    expect(plan.imports.length).toBeGreaterThanOrEqual(30);
    for (const i of plan.imports) {
      expect(i.assessment.verdict).not.toBe("rejected");
      expect(i.importWeight).toBeGreaterThan(0);
      expect(i.importWeight).toBeLessThanOrEqual(1);
    }
  });

  it("holds every candidate without an observable verdict", () => {
    for (const a of plan.assessed) {
      if (a.candidate.rating.basis === "none") expect(a.status).not.toBe("imported");
    }
  });

  it("includes Flat White Frank reviews", () => {
    expect(plan.imports.filter((i) => i.source.id === "flat-white-frank").length).toBeGreaterThan(0);
  });

  it("assigns unique rank positions per (source, bucket) and in-band ratings", () => {
    const seen = new Set<string>();
    const band = { pilgrimage: [7, 10], detour: [4, 7], convenience: [1, 4] } as const;
    for (const i of plan.imports) {
      const k = `${i.source.id}|${i.bucket}|${i.rankPosition}`;
      expect(seen.has(k)).toBe(false);
      seen.add(k);
      const [lo, hi] = band[i.bucket];
      expect(i.ratingOverall).toBeGreaterThanOrEqual(lo);
      expect(i.ratingOverall).toBeLessThanOrEqual(hi);
    }
  });

  it("preserves each source's own ordering within a bucket", () => {
    const groups = new Map<string, typeof plan.imports>();
    for (const i of plan.imports) {
      const k = `${i.source.id}|${i.bucket}`;
      groups.set(k, [...(groups.get(k) ?? []), i]);
    }
    for (const g of groups.values()) {
      const byRank = [...g].sort((a, b) => a.rankPosition - b.rankPosition);
      const implied = byRank.map((i) =>
        i.candidate.rating.basis === "none" ? 0 : i.candidate.rating.implied10,
      );
      expect(implied).toEqual([...implied].sort((a, b) => b - a));
    }
  });

  it("attributes every imported body to its source", () => {
    for (const i of plan.imports) {
      expect(i.candidate.summary.trim().length).toBeGreaterThan(20);
      expect(i.body).toContain(`Paraphrased from ${i.source.displayName}`);
      expect(i.body.length).toBeLessThanOrEqual(5000);
    }
  });

  it("only creates venues that an import uses, and creates all that are needed", () => {
    const used = new Set(plan.imports.map((i) => i.venueSlug));
    for (const v of plan.venues) expect(used.has(v.slug)).toBe(true);
    const newSlugs = new Set(NEW_VENUES.map((v) => v.slug));
    for (const slug of used) {
      if (newSlugs.has(slug)) expect(plan.venues.some((v) => v.slug === slug)).toBe(true);
    }
  });

  it("rejects a review whose venue is missing from the database", () => {
    const p = buildImportPlan({
      candidates: CANDIDATE_REVIEWS,
      sources: PUBLIC_SOURCES,
      newVenues: [],
      existingVenueSlugs: [],
      assessedOn: "2026-12-19",
    });
    expect(p.imports).toEqual([]);
  });
});

describe("generated files", () => {
  const plan = loadImportPlan(ROOT);

  it("supabase/seeds/public_reviews.sql is in sync with the dataset", () => {
    const onDisk = readFileSync(join(ROOT, "supabase/seeds/public_reviews.sql"), "utf8");
    expect(onDisk).toBe(renderImportSql(plan));
  });

  it("docs/public-reviews-audit.md is in sync with the dataset", () => {
    const onDisk = readFileSync(join(ROOT, "docs/public-reviews-audit.md"), "utf8");
    expect(onDisk).toBe(renderAudit(plan));
  });

  it("is wired into supabase db reset", () => {
    const config = readFileSync(join(ROOT, "supabase/config.toml"), "utf8");
    expect(config).toContain("./seeds/public_reviews.sql");
  });

  it("calls the import helper once per imported review, inside a transaction", () => {
    const sql = renderImportSql(plan);
    expect(sql.match(/select public\._public_import_review\(/g)?.length).toBe(plan.imports.length);
    expect(sql).toContain("set constraints public.reviews_reviewer_bucket_rank_unique deferred;");
    expect(sql).toContain(sourceEmail("flat-white-frank"));
  });

  it("makes source accounts beaned and the importer account active", () => {
    const sql = renderImportSql(plan);
    expect(sql).toContain("status = case when p_is_source then 'beaned' else 'active' end");
  });
});

describe("hosted database mapping", () => {
  const plan = loadImportPlan(ROOT);
  const used = new Set(plan.imports.map((r) => r.venueSlug));
  const sql = renderImportSql(plan);

  it("only aliases venues that imports use, one hosted slug each", () => {
    for (const slug of Object.keys(HOSTED_VENUE_ALIASES)) expect(used.has(slug), slug).toBe(true);
    const targets = Object.values(HOSTED_VENUE_ALIASES);
    expect(new Set(targets).size).toBe(targets.length);
  });

  it("passes the alias to the import helper and skips inserting an aliased venue", () => {
    expect(sql).toContain("'sweven-north-street',\n  'sweven-bristol',");
    expect(sql).toMatch(/'sweven-north-street', [^\n]*\n[^\n]*not exists \(select 1 from public\.venues where slug = 'sweven-bristol'\)/);
    expect(sql).toContain("'full-court-press-bristol',\n  null,");
  });

  it("inserts fallback venues as no-ops where the base seed has them", () => {
    const seed = new Set(seedVenueSlugs(readFileSync(join(ROOT, "supabase/seed.sql"), "utf8")));
    for (const v of HOSTED_FALLBACK_VENUES) {
      expect(seed.has(v.slug), v.slug).toBe(true);
      expect(sql).toContain(`insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)\nselect '${v.slug}'`);
    }
  });
});

describe("sqlLiteral", () => {
  it("escapes quotes and renders null", () => {
    expect(sqlLiteral("Brian's")).toBe("'Brian''s'");
    expect(sqlLiteral(null)).toBe("null");
    expect(sqlLiteral(0.5)).toBe("0.5");
    expect(() => sqlLiteral(Number.NaN)).toThrow();
  });
});

describe("display helpers", () => {
  const p = {
    source_name: "Time Out",
    source_url: "https://www.timeout.com/x",
    source_rating: "4/5 stars",
    authenticity_verdict: "verified" as const,
    authenticity_score: 0.918,
  };

  it("normalises object, array and null embeds", () => {
    expect(normaliseProvenance(p)).toBe(p);
    expect(normaliseProvenance([p])).toBe(p);
    expect(normaliseProvenance([])).toBeNull();
    expect(normaliseProvenance(null)).toBeNull();
  });

  it("labels verdicts and explains the weighting", () => {
    expect(verdictLabel("uncertain")).toBe("Unconfirmed source");
    expect(provenanceTooltip(p)).toContain("Original rating: 4/5 stars");
    expect(provenanceTooltip(p)).toContain("0.92");
  });
});

describe("ImportedReviewBadge", () => {
  it("renders the verdict badge and a source link", async () => {
    const { render, screen } = await import("@testing-library/react");
    const { ImportedReviewBadge, ImportedReviewSource } = await import(
      "@/components/public-reviews/ImportedReviewBadge"
    );
    const p = {
      source_name: "Brian's Coffee Spot",
      source_url: "https://www.brian-coffee-spot.com/x",
      source_rating: null,
      authenticity_verdict: "probable" as const,
      authenticity_score: 0.79,
    };
    render(
      <>
        <ImportedReviewBadge provenance={p} />
        <ImportedReviewSource provenance={p} />
      </>,
    );
    expect(screen.getByText(/Public review · Probable source/)).toBeInTheDocument();
    const link = screen.getByRole("link", { name: /Original at Brian's Coffee Spot/ });
    expect(link).toHaveAttribute("href", p.source_url);
    expect(link).toHaveAttribute("rel", expect.stringContaining("noopener"));
  });
});
