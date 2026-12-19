-- GENERATED FILE: do not edit by hand.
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
-- NOTICE rather than failing.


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
         status = 'active'
   where id = v_id;

  return v_id;
end;
$$;

create or replace function public._public_import_review(
  p_import_key text,
  p_reviewer_email text,
  p_venue_slug text,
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
  select id into v_venue from public.venues where slug = p_venue_slug;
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

-- Accounts ------------------------------------------------------------------
select public._public_import_account('importer@public-sources.internal.caffiends.app', 'Caffiends public-review import', 'System account that owns venues added by the public-review import.', null, false);
select public._public_import_account('flat-white-frank@public-sources.internal.caffiends.app', 'Flat White Frank', 'Pseudonymous UK creator reviewing flat whites since late 2024; ex-barista and roastery worker. 300+ flat whites reviewed per Jan 2026 press coverage. Imported public reviews; not a Caffiends member.', 'https://www.tiktok.com/@flatwhitefrank', true);
select public._public_import_account('brians-coffee-spot@public-sources.internal.caffiends.app', 'Brian''s Coffee Spot', 'Long-running UK speciality coffee blog (since 2012) with detailed write-ups and periodic revisits. Imported public reviews; not a Caffiends member.', 'https://www.brian-coffee-spot.com/', true);
select public._public_import_account('time-out@public-sources.internal.caffiends.app', 'Time Out', 'City listings and reviews magazine; star ratings out of 5 where published. Imported public reviews; not a Caffiends member.', 'https://www.timeout.com/london/restaurants', true);
select public._public_import_account('the-infatuation@public-sources.internal.caffiends.app', 'The Infatuation', 'Restaurant and cafe guide; scores out of 10. Imported public reviews; not a Caffiends member.', 'https://www.theinfatuation.com/london', true);
select public._public_import_account('best-coffee-guide@public-sources.internal.caffiends.app', 'Best Coffee Guide', 'UK speciality coffee directory with editor''s picks. Imported public reviews; not a Caffiends member.', 'https://www.bestcoffee.guide/', true);
select public._public_import_account('bristol247@public-sources.internal.caffiends.app', 'Bristol247', 'Bristol city magazine covering cafes and food. Imported public reviews; not a Caffiends member.', 'https://www.bristol247.com/food-and-drink/', true);
select public._public_import_account('the-list@public-sources.internal.caffiends.app', 'The List', 'Scottish listings magazine. Imported public reviews; not a Caffiends member.', 'https://list.co.uk/', true);
select public._public_import_account('the-nudge@public-sources.internal.caffiends.app', 'The Nudge', 'London food and going-out guide. Imported public reviews; not a Caffiends member.', 'https://thenudge.com/', true);
select public._public_import_account('which@public-sources.internal.caffiends.app', 'Which?', 'UK consumer organisation; ran blind expert taste tests of high-street coffee chains. Imported public reviews; not a Caffiends member.', 'https://www.which.co.uk/', true);
select public._public_import_account('hatton-garden-london@public-sources.internal.caffiends.app', 'Hatton Garden London', 'Business-district marketing site listing local food and drink. Imported public reviews; not a Caffiends member.', 'https://hatton-garden.london/', true);

-- Venues referenced by imports that the base seed does not include ----------
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'nostos-battersea', 'Nostos Coffee', '10a Battersea Park Road', 'London', 'SW8 4FF', array[]::text[], array['espresso', 'filter']::text[], 'Small bar beside Battersea Park station, known for its freeze-distilled milk flat white. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'riffs-fulham', 'Riffs', '5A Normand Road', 'London', 'W14 9PT', array['Tanat']::text[], array['espresso']::text[], 'Brothers-run neighbourhood coffee spot in Fulham. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'grapefruit-sale', 'Grapefruit Coffee', '2 School Road', 'Sale', 'M33 7XY', array['The Native Coffee Company']::text[], array['espresso']::text[], 'Canal-side coffee shop by Sale Metrolink with rotating guest roasters. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'greytone-bristol', 'Greytone Coffee', 'Unit A, Dean Street', 'Bristol', 'BS2 8SF', array['Standout']::text[], array['espresso', 'filter']::text[], 'St Pauls cafe from the Greytone roastery team. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;

-- Reviews + provenance -----------------------------------------------------
begin;
set constraints public.reviews_reviewer_bucket_rank_unique deferred;
select public._public_import_review(
  'b247-small-st-2014',
  'bristol247@public-sources.internal.caffiends.app',
  'small-street-bristol',
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Reviewed in 2014 as serving some of the best coffee in Bristol.

Paraphrased from Bristol247 (Local magazine, Jan 2014).',
  'bristol247',
  'Bristol247',
  'https://www.bristol247.com/food-and-drink/cafes/small-street-espresso/',
  '2014 review saying it now serves some of the best coffee in the city.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Month not visible; 2014-01-01 placeholder.'
);
select public._public_import_review(
  'bcg-kaffeine',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Great coffee and more seating options than the size suggests.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/kaffeine',
  'Notes a range of seating and great coffee at 66 Great Titchfield Street.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Placeholder date.'
);
select public._public_import_review(
  'bcg-prufrock',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'An editor''s pick. The skill behind the Leather Lane bar is singled out as exceptional.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/cafe/prufrock-coffee-on-leather-lane',
  'Editor''s Pick; calls the talent and skill behind the Leather Lane bar extraordinary.',
  'Editor''s Pick',
  'explicit',
  0.758,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"},{"key":"consistency","delta":-0.15,"note":"facts conflict with other sources"}]'::jsonb,
  0.758,
  '2026-12-19'::date,
  'Page carries a ''Temporarily Closed'' label that other sources do not. Placeholder date.'
);
select public._public_import_review(
  'bcs-brew-lab-2019',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'brew-lab-edinburgh',
  '2019-07-03'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Revisited several times since 2012. After Union Hand-roasted took over, the blog found the South College Street shop just as lovely as before, still heavy on filter.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2019).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2019/07/03/brew-lab-update-2',
  'Third visit since 2012; 2018 revisit covered the takeover by Union Hand-roasted; 2019 update says the shop was as lovely as ever.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.12,"note":"venue exact; roaster mismatch"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  'Venue record lists Has Bean; review era is Union Hand-roasted. A 2024 Edinburgh Evening News piece says Origin has since taken the site over.'
);
select public._public_import_review(
  'bcs-curators-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'curators-fenchurch',
  '2016-02-17'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Compact City corner cafe on Cullum Street serving mainly takeaway to office workers. A few tables outside by the passage to Leadenhall Market; weekdays only.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/02/17/curators-coffee-studio',
  'Small corner cafe on Cullum Street opened March 2012; mostly office takeaway trade, closed weekends, outdoor tables by a covered passage toward Leadenhall Market.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  'A newer guide says Curators now serves SEND Coffee; venue record lists Nude and Workshop.'
);
select public._public_import_review(
  'bcs-full-court-press-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  '2015-10-07'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  8::smallint,
  4::smallint,
  3::smallint,
  'One of the cafes that made Broad Street a Bristol coffee strip, revisited two years after opening and still worth the trip.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/10/07/full-court-press-update',
  '2013 original called it the latest addition to Broad Street''s coffee scene; 2015 update revisits with a refreshed gallery.',
  null,
  'inferred',
  0.636,
  'uncertain',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"},{"key":"consistency","delta":-0.15,"note":"facts conflict with other sources"}]'::jsonb,
  0.541,
  '2026-12-19'::date,
  'Opening year conflicts between sources (2012 per Time Out, 2013 per Bristol247).'
);
select public._public_import_review(
  'bcs-machina-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  '2014-07-14'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Small Brougham Place shop that doubles as an equipment showroom: a handful of tables, a counter and shelves of brewing kit. Serious about espresso.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/07/14/machina-espresso',
  'Small shop set back on a wide pavement on Brougham Place, a few tables, counter and equipment displays; business began as an equipment supplier and started roasting in 2017.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  'Postcode differs across sources (EH3 9JU vs EH3 9HW).'
);
select public._public_import_review(
  'bcs-north-star-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'north-star-leeds',
  '2017-08-31'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'North Star''s own shop at Leeds Dock: bright, tall and glass-fronted, with the roastery''s coffee on the bar and a small general store (eggs, sourdough). Benches outside, though no table service out there.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/08/31/north-star-coffee-shop/',
  'Describes a bright, high-ceilinged, glass-fronted shop that opened after the roastery moved to Leeds Dock, doubling as a general store (eggs, sourdough); outdoor benches but no table service outside.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-north-tea-power-2013',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'north-tea-power-mcr',
  '2013-02-14'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Northern Quarter cafe on a raised colonnade off Tib Street, equally serious about coffee and loose-leaf tea (20-plus teas). Both rated highly.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2013).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2013/02/14/north-tea-power',
  'Locates the cafe on an elevated colonnade on Tib Street; rates both the coffee and the 20+ loose-leaf teas highly.',
  null,
  'inferred',
  0.883,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.751,
  '2026-12-19'::date,
  'Creative Tourist lists the venue as permanently closed.'
);
select public._public_import_review(
  'bcs-origin-charlotte-road-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'origin-charlotte-street',
  '2016-01-07'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Origin''s flagship cafe, designed to show off the roaster''s full range, with carefully specified filter recipes alongside espresso.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/01/07/origin-charlotte-road',
  'Calls the Charlotte Road cafe very much a flagship built to showcase Origin''s range; mentions a 300ml, roughly five-minute filter recipe.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  'Review is of 65 Charlotte Road, Shoreditch (EC2A). Venue record says 65 Charlotte Street, Fitzrovia (W1T); Origin''s flagship is Charlotte Road, so the record likely conflates the two.'
);
select public._public_import_review(
  'bcs-prufrock-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  '2014-03-27'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A big, uncluttered room on Leather Lane built around a serious coffee bar, closely tied to Square Mile (which later took the business over). A London reference point for speciality coffee.

Paraphrased from Brian''s Coffee Spot (Blog, Mar 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/03/27/prufrock-coffee',
  'Write-up describing a large, simply laid-out space on Leather Lane; a 2022 follow-up notes Square Mile, long closely linked, took over the business.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-small-st-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'small-street-bristol',
  '2017-04-05'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  5::smallint,
  'Tiny espresso bar that punches well above its size: Clifton Coffee plus guests, and a room good enough to be shortlisted for the blog''s best physical space award in 2017.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/04/05/small-st-espresso-update-2',
  'Update after changes to the cafe; runner-up for the blog''s 2017 Best Physical Space award; roaster listed as Clifton Coffee plus guests.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.12,"note":"venue exact; roaster mismatch"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  'Venue record lists Round Hill and Workshop; review lists Clifton plus guests.'
);
select public._public_import_review(
  'bcs-takk-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'takk-northern-quarter',
  '2015-01-12'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Unassuming Northern Quarter shop up a few stone steps, with Clifton Coffee on espresso, a window bar and benches. Visited twice in 2014; the pastries got a mention too.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/01/12/takk',
  'Visits in August and November 2014; unassuming storefront up three stone steps; Clifton Coffee Roasters espresso; tables, window bar and benches; cinnamon Danish.',
  null,
  'inferred',
  0.853,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.12,"note":"venue exact; roaster mismatch"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.725,
  '2026-12-19'::date,
  'Venue record lists Coffee Collective and Workshop; review era was Clifton. Creative Tourist lists 6 Tariff Street as closed, with ASAP Coffee now on the site.'
);
select public._public_import_review(
  'bcs-tamper-sellers-wheel-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'tamper-sellers-wheel',
  '2015-08-20'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Tamper''s larger Sheffield site in a former silversmiths'' works on Arundel Street. Strong on breakfast (runner-up for the blog''s 2015 best breakfast award) with good coffee to match.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/08/20/tamper-coffee-sellers-wheel/',
  'Breakfast visit to Sellers Wheel on Arundel Street the day after the original Westfield Terrace shop; Tamper was runner-up for the blog''s 2015 Best Breakfast award.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-workshop-marylebone-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'workshop-marylebone',
  '2017-03-30'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Workshop''s relocated Marylebone coffee bar, a short walk from the original Wigmore Street site. House-roasted coffee in a smaller, more polished room.

Paraphrased from Brian''s Coffee Spot (Blog, Mar 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/03/30/workshop-coffee-marylebone',
  'Review of Workshop''s Marylebone branch after it moved from Wigmore Street to the St Christopher''s Place / Barrett Street area.',
  null,
  'inferred',
  0.793,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.674,
  '2026-12-19'::date,
  'Venue record still gives 75 Wigmore Street; Workshop''s own blog says that site moved to 1 Barrett Street, and Time Out marks a Workshop Co listing closed in 2019. Venue address needs checking.'
);
select public._public_import_review(
  'fwf-grapefruit-sale',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'grapefruit-sale',
  '2025-05-08'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Flat white on a guest roast from The Native Coffee Company (Texas), drunk on the canal bridge outside. Called it very good, one of his stronger verdicts outside London.

Paraphrased from Flat White Frank (TikTok / Instagram, May 2025).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank/video/7502110726836735254',
  'Caption: "MAN DOWNS VERY GOOD FLAT WHITE ON BRIDGE NEXT TO WEDDING 📍 Grapefruit (Sale, MCR 🇬🇧) ☕️ The Native Coffee Company (Texas, USA 🇺🇸)"',
  null,
  'inferred',
  0.845,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.718,
  '2026-12-19'::date,
  'Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-greytone-bristol',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'greytone-bristol',
  '2024-12-16'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Flat white on Standout Coffee beans. Enthusiastic: the kind of cup he says he could keep drinking forever.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2024).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank/video/7449108874189212960',
  'Caption: "Oh I could do this forever 📍 Greytone Coffee (Bristol) ☕️ @Standout Coffee"',
  null,
  'inferred',
  0.793,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.674,
  '2026-12-19'::date,
  'Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-nostos-battersea',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'nostos-battersea',
  '2026-01-31'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Named Nostos his best flat white anywhere so far, ahead of everything he had tried across the UK and New Zealand. Praised a boozy, fruity bean and singled out the milk (Nostos'' freeze-distilled milk) as the standout. Expensive at around £8, and a small space better suited to takeaway.

Paraphrased from Flat White Frank (TikTok / Instagram, Jan 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.1news.co.nz/2026/01/31/hunt-for-the-worlds-best-flat-white-leads-to-new-zealand/',
  'Press interviews (1News, RNZ/ODT, That''s Life) report his best flat white so far is at Nostos in Battersea; he called the bean very boozy and fruity and said the milk blew his socks off. Price reported at £8.',
  'Best flat white so far (stated in Jan 2026 interviews)',
  'explicit',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.913,
  '2026-12-19'::date,
  'Vibe not assessed by the source; neutral 3 recorded. Seating note comes from other guides.'
);
select public._public_import_review(
  'fwf-riffs-fulham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'riffs-fulham',
  '2026-01-06'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Flat white on Tanat (Paris) beans. Short verdict: a good spot run by good people, with good coffee. Positive without the superlatives he saves for his favourites.

Paraphrased from Flat White Frank (TikTok / Instagram, Jan 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank/video/7592195211850190102',
  'Caption: "Good spot, good lads, good coffee 📍 Riffs (Fulham, London 🇬🇧) ☕️ Tanat (Paris 🇫🇷)"',
  null,
  'inferred',
  0.845,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.718,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'hgl-prufrock',
  'hatton-garden-london@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Buzzing with Leather Lane''s weekday market crowd, calm at weekends.

Paraphrased from Hatton Garden London (District guide, Jan 2020).',
  'hatton-garden-london',
  'Hatton Garden London',
  'https://hatton-garden.london/eat/prufrock',
  'Busy cafe full of Leather Lane''s weekday bustle and a very relaxed space at weekends.',
  null,
  'inferred',
  0.746,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.09,"note":"conflict of interest: disclosed"}]'::jsonb,
  0.634,
  '2026-12-19'::date,
  'District marketing site promoting local businesses.'
);
select public._public_import_review(
  'inf-caravan-kings-cross',
  'the-infatuation@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Scored 7.8 out of 10 by The Infatuation.

Paraphrased from The Infatuation (Restaurant guide, Jan 2018).',
  'the-infatuation',
  'The Infatuation',
  'https://theinfatuation.com/london/reviews/caravan-kings-cross',
  'Score 7.8 shown; review text not visible.',
  '7.8/10',
  'explicit',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.836,
  '2026-12-19'::date,
  'Axis split not visible; both set to 4 from the overall score. Placeholder date.'
);
select public._public_import_review(
  'inf-prufrock',
  'the-infatuation@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'One of London''s best for a long time, on both counts: the coffee and the space you drink it in.

Paraphrased from The Infatuation (Restaurant guide, Jan 2018).',
  'the-infatuation',
  'The Infatuation',
  'https://theinfatuation.com/london/reviews/prufrock-coffee',
  'Says Prufrock has long been one of London''s best, for the coffee and for the room you drink it in.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'list-machina-brougham',
  'the-list@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  3::smallint,
  'Picked as one of Edinburgh''s specialist coffee shops: a haven for serious coffee drinkers and kit obsessives.

Paraphrased from The List (Magazine, Jan 2016).',
  'the-list',
  'The List',
  'https://list.co.uk/news/5-specialist-coffee-shops-in-edinburgh-46676',
  'Calls the Brougham Place shop a haven for serious coffee drinkers and gear enthusiasts.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Placeholder date.'
);
select public._public_import_review(
  'nudge-ozone',
  'the-nudge@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Credited as one of the cafes that started London''s third-wave scene, with its own roastery on site.

Paraphrased from The Nudge (Magazine, Jan 2019).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/london-restaurants/ozone-coffee-roasters-cafe/',
  'Places the cafe at the vanguard of London''s third-wave coffee shops.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Placeholder date.'
);
select public._public_import_review(
  'to-caravan-kings-cross',
  'time-out@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'The house Caravan blend is handled well, from a textbook espresso to a neatly poured flat white, and the terrace over Granary Square''s fountains adds to it.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://timeout.com/london/restaurants/caravan-kings-cross',
  'Excerpt: the fruity Caravan blend is perfectly brewed, whether as a textbook espresso or an expertly feathered flat white; setting over Granary Square''s fountains is a further plus.',
  null,
  'inferred',
  0.933,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.793,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-high-street-flat-whites-pret',
  'time-out@public-sources.internal.caffiends.app',
  'pret-a-manger-victoria',
  '2025-02-04'::date,
  'convenience'::public.review_bucket,
  1000,
  4::smallint,
  2::smallint,
  2::smallint,
  'In Time Out''s side-by-side tasting of high-street flat whites, Pret''s tied for the most bitter cup on test.

Paraphrased from Time Out (Magazine, Feb 2025).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/news/strong-weak-bitter-sweet-time-outs-ultimate-guide-to-londons-high-street-flat-whites-020425',
  'Time Out''s coffee lead tasted London high-street flat whites on strong-weak and bitter-sweet axes; Pret and Greggs tied for bitterest.',
  null,
  'inferred',
  0.783,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.666,
  '2026-12-19'::date,
  'Chain-level test, branch not stated. Vibe not assessed; set low to match the anchor role.'
);
select public._public_import_review(
  'to-monmouth-borough',
  'time-out@public-sources.internal.caffiends.app',
  'monmouth-borough',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Four stars. Coffee ranked among the best in London; the Borough room is simple, with comfortable enough seating and a queue that comes with the territory.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/monmouth-coffee-company',
  '4/5 stars, Recommended. Rates the coffee among London''s best; seating simple but comfortable.',
  '4/5 stars',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; 2016-01-01 is a placeholder for an undated listing.'
);
select public._public_import_review(
  'to-nude-hanbury',
  'time-out@public-sources.internal.caffiends.app',
  'nude-spitalfields',
  '2016-01-01'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  3::smallint,
  4::smallint,
  'House espresso runs dark and not especially sweet, so milk drinks are the better order. The long, narrow room is attractive and gets packed at weekends, but stays good-humoured and well run.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/nude-espresso',
  'Espresso blend is dark-roasted and short on sweetness, so milk drinks are the order; long narrow ground-floor room gets crowded at weekends, but good-natured and well run.',
  null,
  'inferred',
  0.933,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.793,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-ozone-leonard-street',
  'time-out@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Popular with the Old Street office crowd. Only real gripe: coffee can lose heat between bar and table in the split-level room. Otherwise hard to fault.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/ozone-coffee',
  'Short listing: a big hit with Silicon Roundabout office workers; drinks from the basement roastery can cool on the way down; otherwise little to complain about.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-prufrock',
  'time-out@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Four stars. A spacious, bright room; there is brunch, but coffee is the point.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/prufrock-coffee-1',
  '4/5 stars; spacious, light and bright cafe that serves brunch but specialises in coffee.',
  '4/5 stars',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-small-st-bristol',
  'time-out@public-sources.internal.caffiends.app',
  'small-street-bristol',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  4::smallint,
  5::smallint,
  'On Time Out''s list of Bristol''s best coffee shops; a tiny, very cosy room.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/bristol/restaurants/small-st-espresso',
  'Included in Time Out''s best Bristol coffee shops; described as the epitome of cosy.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'which-nero-taste-test',
  'which@public-sources.internal.caffiends.app',
  'caffe-nero-bond-street',
  '2013-01-01'::date,
  'convenience'::public.review_bucket,
  1000,
  4::smallint,
  3::smallint,
  3::smallint,
  'Came top among high-street chains in a Which? expert taste test, winning on both Americano and cappuccino; the only Americano where the taster could place the bean''s origin.

Paraphrased from Which? (Consumer testing, Jan 2013).',
  'which',
  'Which?',
  'https://bakeryinfo.co.uk/news/caffe-nero-comes-out-top-for-coffee/617926.article',
  'Which? expert taste test: Caffè Nero topped both the Americano and cappuccino categories; its Americano was the only one where bean origin could be identified.',
  null,
  'inferred',
  0.813,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.691,
  '2026-12-19'::date,
  'Reported via trade press; chain-level test. Vibe not assessed; neutral 3.'
);
select public._public_import_review(
  'which-pret-taste-test',
  'which@public-sources.internal.caffiends.app',
  'pret-a-manger-victoria',
  '2013-01-01'::date,
  'convenience'::public.review_bucket,
  2000,
  3::smallint,
  2::smallint,
  2::smallint,
  'Finished bottom of the same Which? chain taste test: both its Americano and cappuccino were marked as fails. Pret called it a one-off test.

Paraphrased from Which? (Consumer testing, Jan 2013).',
  'which',
  'Which?',
  'https://craftguildofchefs.org/news/pret-manger-named-worst-coffee-shop-high-street-according-expert',
  'Same Which? test: Pret''s Americano scored 3 and its cappuccino 4, both failing; Pret replied that it was a single test.',
  'Americano 3, cappuccino 4 (fail)',
  'explicit',
  0.813,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.813,
  '2026-12-19'::date,
  'Reported via trade press; chain-level test. Vibe not assessed; set low to match the anchor role.'
);
commit;

drop function public._public_import_review(text, text, text, date, public.review_bucket, int, smallint, smallint, smallint, text, text, text, text, text, text, text, numeric, text, jsonb, numeric, date, text);
drop function public._public_import_account(text, text, text, text, boolean);
