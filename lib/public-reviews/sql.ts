// Formats an ImportPlan as an idempotent SQL seed file
// (supabase/seeds/public_reviews.sql). Re-running it updates rows in place,
// keyed by review_provenance.import_key. Pure string building, no DB access.

import { HOSTED_FALLBACK_VENUES, HOSTED_VENUE_ALIASES } from "./hosted";
import type { ImportPlan } from "./plan";

export const SOURCE_EMAIL_DOMAIN = "public-sources.internal.caffiends.app";
export const IMPORTER_EMAIL = `importer@${SOURCE_EMAIL_DOMAIN}`;

export function sourceEmail(sourceId: string): string {
  return `${sourceId}@${SOURCE_EMAIL_DOMAIN}`;
}

export function sqlLiteral(v: string | number | null | undefined): string {
  if (v === null || v === undefined) return "null";
  if (typeof v === "number") {
    if (!Number.isFinite(v)) throw new Error(`non-finite number in SQL: ${v}`);
    return String(v);
  }
  return `'${v.replace(/'/g, "''")}'`;
}

const textArray = (xs: readonly string[]) =>
  xs.length === 0 ? "array[]::text[]" : `array[${xs.map(sqlLiteral).join(", ")}]::text[]`;

const HEADER = `-- GENERATED FILE: do not edit by hand.
-- Source: lib/public-reviews/{dataset,sources,authenticity,plan,sql}.ts
-- Regenerate with: npm run public-reviews:generate
--
-- Imports researched public reviews (Flat White Frank, Brian's Coffee Spot,
-- Time Out and others) as attributed reviews from per-source reviewer
-- accounts, each with a review_provenance row holding the authenticity
-- assessment. See docs/public-reviews.md and docs/public-reviews-audit.md.
--
-- Idempotent: safe to run repeatedly and against a database that already
-- has these rows. Reviews whose venue slug is missing are skipped with a
-- NOTICE rather than failing. Where the hosted database knows a venue by
-- another slug (lib/public-reviews/hosted.ts), that venue is used and no
-- duplicate is created.
`;

const HELPERS = `
create or replace function public._public_import_account(
  p_email text,
  p_display_name text,
  p_bio text,
  p_profile_url text,
  p_is_source boolean
) returns uuid
language plpgsql
as $$
declare
  v_id uuid;
begin
  select id into v_id from auth.users where email = p_email;
  if v_id is null then
    v_id := gen_random_uuid();
    -- No password and no identity: these accounts can never sign in, and
    -- they are deliberately not added to allowed_users.
    insert into auth.users (
      instance_id, id, aud, role, email, encrypted_password,
      email_confirmed_at, raw_app_meta_data, raw_user_meta_data,
      created_at, updated_at, confirmation_token, email_change,
      email_change_token_new, recovery_token
    ) values (
      '00000000-0000-0000-0000-000000000000', v_id, 'authenticated',
      'authenticated', p_email, '', now(),
      '{"provider":"email","providers":["email"]}'::jsonb,
      jsonb_build_object('public_review_source', p_is_source),
      now(), now(), '', '', '', ''
    );
  end if;

  update public.reviewers
     set display_name = p_display_name,
         bio = p_bio,
         is_external_source = p_is_source,
         external_profile_url = p_profile_url,
         -- Sources are pre-vetted anchors (docs/public-reviews.md): beaned
         -- skips the new-account tenure/consistency penalties.
         status = case when p_is_source then 'beaned' else 'active' end
   where id = v_id;

  return v_id;
end;
$$;

create or replace function public._public_import_review(
  p_import_key text,
  p_reviewer_email text,
  p_venue_slug text,
  p_venue_alias text,
  p_visited_on date,
  p_bucket public.review_bucket,
  p_rank_position int,
  p_rating_overall smallint,
  p_coffee_5 smallint,
  p_vibe_5 smallint,
  p_body text,
  p_source_id text,
  p_source_name text,
  p_source_url text,
  p_source_observed text,
  p_source_rating text,
  p_rating_basis text,
  p_authenticity_score numeric,
  p_authenticity_verdict text,
  p_authenticity_signals jsonb,
  p_import_weight numeric,
  p_assessed_on date,
  p_notes text
) returns text
language plpgsql
as $$
declare
  v_venue uuid;
  v_reviewer uuid;
  v_review uuid;
begin
  if p_venue_alias is not null then
    select id into v_venue from public.venues where slug = p_venue_alias;
  end if;
  if v_venue is null then
    select id into v_venue from public.venues where slug = p_venue_slug;
  end if;
  if v_venue is null then
    raise notice 'public review import: skipping %, venue % not found', p_import_key, p_venue_slug;
    return 'skipped';
  end if;

  select id into v_reviewer from auth.users where email = p_reviewer_email;
  if v_reviewer is null then
    raise exception 'public review import: source account % missing', p_reviewer_email;
  end if;

  select review_id into v_review
    from public.review_provenance
   where import_key = p_import_key;

  if v_review is null then
    insert into public.reviews (
      venue_id, reviewer_id, rating_overall, rating_coffee_5, rating_vibe_5,
      bucket, rank_position, body, visited_on
    ) values (
      v_venue, v_reviewer, p_rating_overall, p_coffee_5, p_vibe_5,
      p_bucket, p_rank_position, p_body, p_visited_on
    )
    on conflict (venue_id, reviewer_id, visited_on) do update
      set rating_coffee_5 = excluded.rating_coffee_5,
          rating_vibe_5 = excluded.rating_vibe_5,
          bucket = excluded.bucket,
          rank_position = excluded.rank_position,
          body = excluded.body
    returning id into v_review;
  else
    update public.reviews
       set venue_id = v_venue,
           rating_coffee_5 = p_coffee_5,
           rating_vibe_5 = p_vibe_5,
           bucket = p_bucket,
           rank_position = p_rank_position,
           body = p_body,
           visited_on = p_visited_on
     where id = v_review;
  end if;

  insert into public.review_provenance (
    review_id, import_key, source_id, source_name, source_url,
    source_observed, source_published_on, source_rating, rating_basis,
    authenticity_score, authenticity_verdict, authenticity_signals,
    import_weight, assessed_on, notes
  ) values (
    v_review, p_import_key, p_source_id, p_source_name, p_source_url,
    p_source_observed, p_visited_on, p_source_rating, p_rating_basis,
    p_authenticity_score, p_authenticity_verdict, p_authenticity_signals,
    p_import_weight, p_assessed_on, p_notes
  )
  on conflict (review_id) do update
    set import_key = excluded.import_key,
        source_id = excluded.source_id,
        source_name = excluded.source_name,
        source_url = excluded.source_url,
        source_observed = excluded.source_observed,
        source_published_on = excluded.source_published_on,
        source_rating = excluded.source_rating,
        rating_basis = excluded.rating_basis,
        authenticity_score = excluded.authenticity_score,
        authenticity_verdict = excluded.authenticity_verdict,
        authenticity_signals = excluded.authenticity_signals,
        import_weight = excluded.import_weight,
        assessed_on = excluded.assessed_on,
        notes = excluded.notes;

  return 'ok';
end;
$$;
`;

export function renderImportSql(plan: ImportPlan): string {
  const out: string[] = [HEADER, HELPERS];

  out.push("-- Accounts ------------------------------------------------------------------");
  out.push(
    `select public._public_import_account(${sqlLiteral(IMPORTER_EMAIL)}, 'Caffiends public-review import', 'System account that owns venues added by the public-review import.', null, false);`,
  );
  for (const s of plan.sources) {
    out.push(
      `select public._public_import_account(${[
        sqlLiteral(sourceEmail(s.id)),
        sqlLiteral(s.displayName),
        sqlLiteral(`${s.bio} Imported public reviews; not a Caffiends member.`),
        sqlLiteral(s.profileUrl),
        "true",
      ].join(", ")});`,
    );
  }

  out.push("");
  out.push("-- Venues referenced by imports that the base seed (or hosted DB) lacks ------");
  const used = new Set(plan.imports.map((r) => r.venueSlug));
  const fallback = HOSTED_FALLBACK_VENUES.filter((v) => used.has(v.slug)).map((v) => ({
    ...v,
    notes: `${v.notes} Added by the public-review import.`,
  }));
  for (const v of [...plan.venues, ...fallback]) {
    const alias = HOSTED_VENUE_ALIASES[v.slug];
    const notExists = alias
      ? ` and not exists (select 1 from public.venues where slug = ${sqlLiteral(alias)})`
      : "";
    out.push(
      `insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select ${[
        sqlLiteral(v.slug),
        sqlLiteral(v.name),
        sqlLiteral(v.address_line1),
        sqlLiteral(v.city),
        sqlLiteral(v.postcode),
        textArray(v.roasters),
        textArray(v.brew_methods),
        sqlLiteral(v.notes),
      ].join(", ")}, u.id
  from auth.users u where u.email = ${sqlLiteral(IMPORTER_EMAIL)}${notExists}
on conflict (slug) do nothing;`,
    );
  }

  out.push("");
  out.push("-- Reviews + provenance -----------------------------------------------------");
  out.push("begin;");
  out.push("set constraints public.reviews_reviewer_bucket_rank_unique deferred;");
  for (const r of plan.imports) {
    const c = r.candidate;
    const args = [
      sqlLiteral(c.key),
      sqlLiteral(sourceEmail(r.source.id)),
      sqlLiteral(r.venueSlug),
      sqlLiteral(HOSTED_VENUE_ALIASES[r.venueSlug] ?? null),
      `${sqlLiteral(c.publishedOn)}::date`,
      `${sqlLiteral(r.bucket)}::public.review_bucket`,
      sqlLiteral(r.rankPosition),
      `${sqlLiteral(r.ratingOverall)}::smallint`,
      `${sqlLiteral(r.coffee5)}::smallint`,
      `${sqlLiteral(r.vibe5)}::smallint`,
      sqlLiteral(r.body),
      sqlLiteral(r.source.id),
      sqlLiteral(r.source.displayName),
      sqlLiteral(c.url),
      sqlLiteral(c.observed),
      sqlLiteral(r.sourceRating),
      sqlLiteral(r.ratingBasis),
      sqlLiteral(r.assessment.score),
      sqlLiteral(r.assessment.verdict),
      `${sqlLiteral(JSON.stringify(r.assessment.signals))}::jsonb`,
      sqlLiteral(r.importWeight),
      `${sqlLiteral(plan.assessedOn)}::date`,
      sqlLiteral(c.notes ?? null),
    ];
    out.push(`select public._public_import_review(\n  ${args.join(",\n  ")}\n);`);
  }
  out.push("commit;");

  out.push("");
  out.push("drop function public._public_import_review(text, text, text, text, date, public.review_bucket, int, smallint, smallint, smallint, text, text, text, text, text, text, text, numeric, text, jsonb, numeric, date, text);");
  out.push("drop function public._public_import_account(text, text, text, text, boolean);");
  out.push("");
  return out.join("\n");
}
