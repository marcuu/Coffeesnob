// Regenerates the public-review seed SQL and its authenticity audit from
// lib/public-reviews/dataset.ts. Run with: npm run public-reviews:generate
//
// Outputs (both checked in; a test fails if they drift from the dataset):
//   supabase/seeds/public_reviews.sql  — idempotent; runs on `npm run db:reset`
//   docs/public-reviews-audit.md       — per-candidate verdicts and signals

import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

import { loadImportPlan } from "../lib/public-reviews";
import { renderAudit } from "../lib/public-reviews/audit";
import { renderImportSql } from "../lib/public-reviews/sql";

const root = join(__dirname, "..");
const plan = loadImportPlan(root);

const outputs: Array<[string, string]> = [
  ["supabase/seeds/public_reviews.sql", renderImportSql(plan)],
  ["docs/public-reviews-audit.md", renderAudit(plan)],
];
for (const [rel, body] of outputs) {
  const p = join(root, rel);
  mkdirSync(dirname(p), { recursive: true });
  writeFileSync(p, body);
  console.log(`wrote ${rel}`);
}

const count = (s: string) => plan.assessed.filter((a) => a.status === s).length;
console.log(
  `${plan.assessed.length} candidates: ${count("imported")} imported, ${count("held")} held, ${count("rejected")} rejected`,
);
