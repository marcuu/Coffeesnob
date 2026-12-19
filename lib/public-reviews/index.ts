// Assembles the canonical import plan from the checked-in dataset.

import { readFileSync } from "node:fs";
import { join } from "node:path";

import { CANDIDATE_REVIEWS, NEW_VENUES } from "./dataset";
import { buildImportPlan, type ImportPlan } from "./plan";
import { PUBLIC_SOURCES } from "./sources";

/** Date the current dataset was researched and assessed. */
export const ASSESSED_ON = "2026-12-19";

/** Venue slugs inserted by supabase/seed.sql (first quoted value of each venue tuple). */
export function seedVenueSlugs(seedSql: string): string[] {
  const venuesSection = seedSql.slice(
    seedSql.indexOf("insert into public.venues"),
    seedSql.indexOf("insert into public.reviews"),
  );
  return [...venuesSection.matchAll(/\(\s*'([a-z0-9-]+)',\s*'/g)].map((m) => m[1]);
}

export function loadImportPlan(repoRoot: string): ImportPlan {
  const seedSql = readFileSync(join(repoRoot, "supabase/seed.sql"), "utf8");
  return buildImportPlan({
    candidates: CANDIDATE_REVIEWS,
    sources: PUBLIC_SOURCES,
    newVenues: NEW_VENUES,
    existingVenueSlugs: seedVenueSlugs(seedSql),
    assessedOn: ASSESSED_ON,
  });
}
