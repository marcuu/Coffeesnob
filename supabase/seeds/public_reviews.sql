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
-- NOTICE rather than failing. Where the hosted database knows a venue by
-- another slug (lib/public-reviews/hosted.ts), that venue is used and no
-- duplicate is created.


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
select public._public_import_account('double-skinny-macchiato@public-sources.internal.caffiends.app', 'Double Skinny Macchiato', 'London coffee and brunch blog. Imported public reviews; not a Caffiends member.', 'https://www.doubleskinnymacchiato.com/', true);
select public._public_import_account('the-coffee-vine@public-sources.internal.caffiends.app', 'The Coffee Vine', 'Travelling speciality coffee blog. Imported public reviews; not a Caffiends member.', 'https://thecoffeevine.com/', true);
select public._public_import_account('balance-journal@public-sources.internal.caffiends.app', 'Balance Journal', 'Blog published by a competing coffee roaster. Imported public reviews; not a Caffiends member.', 'https://balancecoffee.co.uk/blogs/blog', true);
select public._public_import_account('batch-coffee-club@public-sources.internal.caffiends.app', 'Batch Coffee Club', 'Coffee subscription retailer reviewing roasters'' beans. Imported public reviews; not a Caffiends member.', 'https://batchcoffee.co.uk/', true);
select public._public_import_account('best-coffee-shops-uk@public-sources.internal.caffiends.app', 'Best Coffee Shops UK (World''s 100 Best Coffee Shops)', 'Annual ranking by the organisers of the World''s 100 Best Coffee Shops; we cite the 2026 UK list as reported by Time Out. Imported public reviews; not a Caffiends member.', 'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126', true);
select public._public_import_account('thatsup@public-sources.internal.caffiends.app', 'Thatsup', 'Editorial city guide for London with short venue write-ups and themed lists. Imported public reviews; not a Caffiends member.', 'https://thatsup.co.uk/london/', true);
select public._public_import_account('wheatless-wanderlust@public-sources.internal.caffiends.app', 'Wheatless Wanderlust', 'Named travel blogger with city coffee guides built from personal visits. Imported public reviews; not a Caffiends member.', 'https://wheatlesswanderlust.com/', true);
select public._public_import_account('homegirl-london@public-sources.internal.caffiends.app', 'Homegirl London', 'Long-running London lifestyle blog with first-hand café visits. Imported public reviews; not a Caffiends member.', 'https://homegirllondon.com/', true);
select public._public_import_account('the-islington-edit@public-sources.internal.caffiends.app', 'The Islington Edit', 'Local Islington newsletter; we cite its reader-survey coffee edition. Imported public reviews; not a Caffiends member.', 'https://theislingtonedit.substack.com/', true);
select public._public_import_account('manchesters-finest@public-sources.internal.caffiends.app', 'Manchester''s Finest', 'Manchester food and drink guide with editorial venue write-ups. Imported public reviews; not a Caffiends member.', 'https://www.manchestersfinest.com/', true);
select public._public_import_account('confidentials@public-sources.internal.caffiends.app', 'Confidentials', 'Northern food and drink magazine; reviews scored out of 20. Imported public reviews; not a Caffiends member.', 'https://confidentials.com/manchester', true);
select public._public_import_account('manchester-wire@public-sources.internal.caffiends.app', 'Manchester Wire', 'Manchester listings and guides site. Imported public reviews; not a Caffiends member.', 'https://manchesterwire.co.uk/', true);
select public._public_import_account('the-skinny@public-sources.internal.caffiends.app', 'The Skinny', 'Independent culture and food magazine covering Scotland and the North of England. Imported public reviews; not a Caffiends member.', 'https://www.theskinny.co.uk/food-and-drink', true);
select public._public_import_account('creative-tourist@public-sources.internal.caffiends.app', 'Creative Tourist', 'Manchester and Liverpool culture guide with venue write-ups. Imported public reviews; not a Caffiends member.', 'https://www.creativetourist.com/', true);
select public._public_import_account('taste-of-manchester@public-sources.internal.caffiends.app', 'Taste of Manchester', 'Long-running independent Manchester food blog. Imported public reviews; not a Caffiends member.', 'https://tasteofmanchester.com/', true);
select public._public_import_account('hardens@public-sources.internal.caffiends.app', 'Harden''s', 'Survey-driven UK restaurant guide with editorial summaries. Imported public reviews; not a Caffiends member.', 'https://www.hardens.com/', true);
select public._public_import_account('urban75@public-sources.internal.caffiends.app', 'urban75', 'Long-running independent London site; venue reviews by its named editor. Imported public reviews; not a Caffiends member.', 'https://www.urban75.org/blog/', true);
select public._public_import_account('london-eater@public-sources.internal.caffiends.app', 'London Eater', 'Long-running London food blog. Imported public reviews; not a Caffiends member.', 'https://londoneater.com/', true);
select public._public_import_account('worlds-100-best@public-sources.internal.caffiends.app', 'World''s 100 Best Coffee Shops', 'Global coffee shop ranking; we cite the 2026 edition as reported by Time Out. Imported public reviews; not a Caffiends member.', 'https://www.timeout.com/uk/news/two-uk-coffee-shops-best-cafes-in-the-world-2026-021726', true);
select public._public_import_account('sprudge@public-sources.internal.caffiends.app', 'Sprudge', 'Specialty coffee news and features site with named writers. Imported public reviews; not a Caffiends member.', 'https://sprudge.com/', true);
select public._public_import_account('living-north@public-sources.internal.caffiends.app', 'Living North', 'Regional lifestyle magazine for the North of England. Imported public reviews; not a Caffiends member.', 'https://www.livingnorth.com/', true);
select public._public_import_account('foodie-explorers@public-sources.internal.caffiends.app', 'Foodie Explorers', 'Scottish food and travel blog with first-hand visits. Imported public reviews; not a Caffiends member.', 'https://foodieexplorers.co.uk/', true);
select public._public_import_account('bristol-bites@public-sources.internal.caffiends.app', 'Bristol Bites', 'Bristol food blog with named reviewers. Imported public reviews; not a Caffiends member.', 'https://www.bristolbites.co.uk/', true);
select public._public_import_account('edinburgh-reporter@public-sources.internal.caffiends.app', 'The Edinburgh Reporter', 'Independent Edinburgh news site; its ''Capital Coffee'' column reviews city cafés. Imported public reviews; not a Caffiends member.', 'https://theedinburghreporter.co.uk/', true);
select public._public_import_account('broughton-spurtle@public-sources.internal.caffiends.app', 'The Broughton Spurtle', 'Volunteer-run neighbourhood paper for Broughton, Edinburgh. Imported public reviews; not a Caffiends member.', 'https://broughtonspurtle.org.uk/', true);
select public._public_import_account('visitscotland@public-sources.internal.caffiends.app', 'VisitScotland', 'National tourism board''s editorial guides. Imported public reviews; not a Caffiends member.', 'https://www.visitscotland.com/', true);
select public._public_import_account('leeds-beckett-student-blog@public-sources.internal.caffiends.app', 'Leeds Beckett Student Blog Squad', 'Named student writers on Leeds Beckett University''s official blog. Imported public reviews; not a Caffiends member.', 'https://www.leedsbeckett.ac.uk/blogs/student-blog-squad/', true);
select public._public_import_account('the-city-lane@public-sources.internal.caffiends.app', 'The City Lane', 'London food and lifestyle blog with first-hand venue reviews. Imported public reviews; not a Caffiends member.', 'https://thecitylane.com/', true);
select public._public_import_account('travel-gourmet@public-sources.internal.caffiends.app', 'Travel Gourmet', 'Long-running food and travel blog by a named writer. Imported public reviews; not a Caffiends member.', 'https://travel-gourmet.com/', true);
select public._public_import_account('princesspresso@public-sources.internal.caffiends.app', 'Princesspresso', 'Personal London coffee blog. Imported public reviews; not a Caffiends member.', 'https://princesspresso.squarespace.com/', true);
select public._public_import_account('sothebys-realty-journal@public-sources.internal.caffiends.app', 'Sotheby''s Realty Journal', 'Neighbourhood guides published by an estate agency; no stated tie to the venues. Imported public reviews; not a Caffiends member.', 'https://sothebysrealty.co.uk/the-journal/', true);
select public._public_import_account('squaremeal@public-sources.internal.caffiends.app', 'SquareMeal', 'UK restaurant guide with editorial reviews (distinct from its user reviews). Imported public reviews; not a Caffiends member.', 'https://www.squaremeal.co.uk/', true);
select public._public_import_account('civilian-glasgow@public-sources.internal.caffiends.app', 'Civilian', 'Glasgow culture and food magazine. Imported public reviews; not a Caffiends member.', 'https://civilianglobal.com/', true);
select public._public_import_account('cambridge-network@public-sources.internal.caffiends.app', 'Cambridge Network', 'Cambridge business network''s news site. Imported public reviews; not a Caffiends member.', 'https://www.cambridgenetwork.co.uk/', true);
select public._public_import_account('leftlion@public-sources.internal.caffiends.app', 'LeftLion', 'Nottingham culture magazine with venue listings and reviews. Imported public reviews; not a Caffiends member.', 'https://www.leftlion.co.uk/', true);
select public._public_import_account('european-coffee-trip@public-sources.internal.caffiends.app', 'European Coffee Trip', 'Specialty-coffee guide listing cafés across Europe. Imported public reviews; not a Caffiends member.', 'https://europeancoffeetrip.com/', true);
select public._public_import_account('irish-times@public-sources.internal.caffiends.app', 'The Irish Times', 'National Irish newspaper with restaurant reviews. Imported public reviews; not a Caffiends member.', 'https://www.irishtimes.com/', true);
select public._public_import_account('bristol-post@public-sources.internal.caffiends.app', 'Bristol Post', 'Regional daily newspaper covering Bristol food and drink. Imported public reviews; not a Caffiends member.', 'https://www.bristolpost.co.uk/', true);
select public._public_import_account('leeds-list@public-sources.internal.caffiends.app', 'Leeds-List', 'Leeds food, drink and culture guide. Imported public reviews; not a Caffiends member.', 'https://leeds-list.com/', true);
select public._public_import_account('visit-cardiff@public-sources.internal.caffiends.app', 'Visit Cardiff', 'Official Cardiff tourism site with venue write-ups. Imported public reviews; not a Caffiends member.', 'https://www.visitcardiff.com/', true);
select public._public_import_account('cherwell@public-sources.internal.caffiends.app', 'Cherwell', 'Oxford student newspaper with café reviews. Imported public reviews; not a Caffiends member.', 'https://cherwell.org/', true);
select public._public_import_account('barista-magazine@public-sources.internal.caffiends.app', 'Barista Magazine', 'Coffee trade magazine with city café guides. Imported public reviews; not a Caffiends member.', 'https://www.baristamagazine.com/', true);
select public._public_import_account('delicious-magazine@public-sources.internal.caffiends.app', 'delicious. magazine', 'UK food magazine with city eating guides. Imported public reviews; not a Caffiends member.', 'https://www.deliciousmagazine.co.uk/', true);
select public._public_import_account('the-telegraph@public-sources.internal.caffiends.app', 'The Telegraph', 'National UK newspaper with food and drink critics. Imported public reviews; not a Caffiends member.', 'https://www.telegraph.co.uk/', true);
select public._public_import_account('londonist@public-sources.internal.caffiends.app', 'Londonist', 'London city guide covering food and drink. Imported public reviews; not a Caffiends member.', 'https://londonist.com/', true);
select public._public_import_account('the-mancunion@public-sources.internal.caffiends.app', 'The Mancunion', 'University of Manchester student newspaper; ran a coffee column. Imported public reviews; not a Caffiends member.', 'https://mancunion.com/', true);
select public._public_import_account('yorkmix@public-sources.internal.caffiends.app', 'YorkMix', 'York news and lifestyle site. Imported public reviews; not a Caffiends member.', 'https://yorkmix.com/', true);
select public._public_import_account('ireland-com@public-sources.internal.caffiends.app', 'Ireland.com (Tourism Ireland)', 'Tourism Ireland''s official guide, with food and drink features. Imported public reviews; not a Caffiends member.', 'https://www.ireland.com/', true);
select public._public_import_account('varsity@public-sources.internal.caffiends.app', 'Varsity', 'Cambridge student newspaper with café reviews. Imported public reviews; not a Caffiends member.', 'https://www.varsity.co.uk/', true);
select public._public_import_account('the-tab@public-sources.internal.caffiends.app', 'The Tab', 'Student news site with city-by-city food and drink features. Imported public reviews; not a Caffiends member.', 'https://thetab.com/', true);
select public._public_import_account('hot-dinners@public-sources.internal.caffiends.app', 'Hot Dinners', 'London restaurant and café news site. Imported public reviews; not a Caffiends member.', 'https://www.hot-dinners.com/', true);
select public._public_import_account('best-in-ireland@public-sources.internal.caffiends.app', 'Best in Ireland', 'Irish guide site rounding up cafés, restaurants and attractions by area. Imported public reviews; not a Caffiends member.', 'https://www.bestinireland.com/', true);
select public._public_import_account('qub-student-blog@public-sources.internal.caffiends.app', 'Queen''s University Belfast student blog', 'Signed posts by Queen''s University Belfast students about life in the city. Imported public reviews; not a Caffiends member.', 'https://www.qub.ac.uk/student-blog/', true);
select public._public_import_account('dishcult@public-sources.internal.caffiends.app', 'Dishcult', 'Belfast and Northern Ireland restaurant and café guide. Imported public reviews; not a Caffiends member.', 'https://dishcult.com/', true);
select public._public_import_account('mckennas-guides@public-sources.internal.caffiends.app', 'McKennas'' Guides', 'Long-running Irish food guide by John and Sally McKenna, covering the island of Ireland. Imported public reviews; not a Caffiends member.', 'https://mckennas.guides.ie/', true);
select public._public_import_account('culture-trip@public-sources.internal.caffiends.app', 'Culture Trip', 'Travel publication with city guides written by local contributors. Imported public reviews; not a Caffiends member.', 'https://theculturetrip.com/', true);
select public._public_import_account('the-hari@public-sources.internal.caffiends.app', 'The Hari', 'Neighbourhood guides published by The Hari hotel in Belgravia. Imported public reviews; not a Caffiends member.', 'https://www.thehari.com/', true);
select public._public_import_account('tnt-magazine@public-sources.internal.caffiends.app', 'TNT Magazine', 'London magazine for travellers and expats, with signed venue reviews. Imported public reviews; not a Caffiends member.', 'https://www.tntmagazine.com/', true);
select public._public_import_account('cool-places@public-sources.internal.caffiends.app', 'Cool Places', 'UK travel and venue guide. Imported public reviews; not a Caffiends member.', 'https://coolplaces.co.uk/', true);
select public._public_import_account('york-vision@public-sources.internal.caffiends.app', 'York Vision', 'University of York student newspaper with signed food reviews. Imported public reviews; not a Caffiends member.', 'https://www.yorkvision.co.uk/', true);
select public._public_import_account('sca-news@public-sources.internal.caffiends.app', 'SCA News (Specialty Coffee Association)', 'Specialty Coffee Association''s news magazine; signed features on coffee scenes. Imported public reviews; not a Caffiends member.', 'https://sca.coffee/sca-news', true);
select public._public_import_account('visit-leicester@public-sources.internal.caffiends.app', 'Visit Leicester', 'Leicester''s official visitor guide. Imported public reviews; not a Caffiends member.', 'https://visitleicester.info/', true);
select public._public_import_account('daily-info@public-sources.internal.caffiends.app', 'Daily Info', 'Long-running Oxford listings and reviews site. Imported public reviews; not a Caffiends member.', 'https://dailyinfo.co.uk/', true);
select public._public_import_account('visit-wales@public-sources.internal.caffiends.app', 'Visit Wales', 'The Welsh Government''s official tourism site. Imported public reviews; not a Caffiends member.', 'https://www.visitwales.com/', true);
select public._public_import_account('visit-birmingham@public-sources.internal.caffiends.app', 'Visit Birmingham', 'Birmingham''s official visitor guide. Imported public reviews; not a Caffiends member.', 'https://visitbirmingham.com/', true);
select public._public_import_account('counteract@public-sources.internal.caffiends.app', 'Counteract', 'Birmingham culture and lifestyle magazine. Imported public reviews; not a Caffiends member.', 'https://counteract.co/', true);
select public._public_import_account('birmingham-post@public-sources.internal.caffiends.app', 'Birmingham Post', 'Birmingham business and city newspaper. Imported public reviews; not a Caffiends member.', 'https://www.birminghampost.co.uk/', true);
select public._public_import_account('visit-glasgow@public-sources.internal.caffiends.app', 'Visit Glasgow', 'Glasgow''s official visitor guide. Imported public reviews; not a Caffiends member.', 'https://www.visitglasgow.com/', true);
select public._public_import_account('clapham-nub-news@public-sources.internal.caffiends.app', 'Clapham Nub News', 'Hyperlocal Clapham news site; runs the signed ''Clapham Caffeine Chronicles'' coffee column. Imported public reviews; not a Caffiends member.', 'https://clapham.nub.news/', true);
select public._public_import_account('time-and-leisure@public-sources.internal.caffiends.app', 'Time & Leisure', 'South-west London lifestyle magazine. Imported public reviews; not a Caffiends member.', 'https://www.timeandleisure.co.uk/', true);
select public._public_import_account('luxury-london@public-sources.internal.caffiends.app', 'Luxury London', 'London luxury lifestyle magazine with signed food and drink guides. Imported public reviews; not a Caffiends member.', 'https://luxurylondon.co.uk/', true);
select public._public_import_account('forever-edinburgh@public-sources.internal.caffiends.app', 'Forever Edinburgh', 'Official visitor guide for Edinburgh; curated food and drink recommendations. Imported public reviews; not a Caffiends member.', 'https://edinburgh.org/', true);

-- Venues referenced by imports that the base seed (or hosted DB) lacks ------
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
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'greytone-coffee-bristol')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'special-guests-marylebone', 'Special Guests', '8 Aybrook Street', 'London', 'W1U 4AW', array[]::text[], array['espresso', 'filter']::text[], 'Marylebone multi-roaster bar run by a UK Barista Championship competitor. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'calico-waterloo', 'Calico Coffee', 'Unit C, 101 Lower Marsh', 'London', 'SE1 7AB', array[]::text[], array['espresso', 'filter']::text[], 'Small Lower Marsh café with a large retail shelf of guest roasters. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'moonstruck-stockwell', 'Moonstruck Cafe', '153 South Lambeth Road', 'London', 'SW8 1XN', array['Plot']::text[], array['espresso']::text[], 'Neighbourhood café near Stockwell; pastries from Toklas Bakery. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'catalyst-grays-inn-road', 'Catalyst', '48 Gray''s Inn Road', 'London', 'WC1X 8LT', array['Catalyst']::text[], array['espresso', 'pour_over', 'batch_brew']::text[], 'Café with an in-house roaster in the basement, visible through a glass floor. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'catalyst-coffee-holborn')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'formative-st-james', 'Formative Coffee', '4 Butler Place', 'London', 'SW1H 0QD', array['Formative']::text[], array['espresso', 'filter']::text[], 'Off Victoria Street; home of 2023 UK Barista Champion Ian Kissick, roasting its own coffee. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'nagare-spitalfields', 'Nagare Coffee', '40 Brushfield Street', 'London', 'E1 6AG', array[]::text[], array['espresso', 'filter']::text[], 'Design-led multi-roaster café opposite Spitalfields Market, opened January 2023. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'profile-highbury', 'Profile Coffee', '1b Highbury Park', 'London', 'N5 1QJ', array['La Cabra']::text[], array['espresso', 'filter']::text[], 'Highbury multi-roaster café; La Cabra as house roaster. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'saint-nine-southwark', 'Saint Nine Coffee', '67 Southwark Street', 'London', 'SE1 0HX', array[]::text[], array['espresso']::text[], 'Wedge-shaped corner café near Tate Modern. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'scenery-southwark', 'Scenery', '171 Union Street', 'London', 'SE1 0LN', array['Scenery']::text[], array['espresso', 'filter']::text[], 'Roastery café inside the Jerwood Space. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'specialty-cafetiere-hackney', 'Specialty Cafetière', '389 Hackney Road', 'London', 'E2 8PP', array['Specialty Cafetière']::text[], array['espresso', 'filter']::text[], 'Micro-roastery café on Hackney Road with a Saturday cupping club. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'carbon-kopi-barons-court', 'Carbon Kopi', '11 Margravine Road', 'London', 'W6 8LS', array[]::text[], array['espresso']::text[], 'Neighbourhood café by Barons Court station; a second shop is in Fulham. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'store-street-espresso', 'Store Street Espresso', '40 Store Street', 'London', 'WC1E 7DB', array[]::text[], array['espresso', 'filter']::text[], 'Bloomsbury espresso bar; a second branch is on Tavistock Place. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'store-street-espresso-bloomsbury')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'attendant-fitzrovia', 'Attendant', '27A Foley Street', 'London', 'W1W 6DY', array['Attendant']::text[], array['espresso', 'filter']::text[], 'Café in a converted Victorian men''s lavatory. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'attendant-coffee-fitzrovia')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bar-italia-soho', 'Bar Italia', '22 Frith Street', 'London', 'W1D 4RF', array[]::text[], array['espresso']::text[], 'Soho Italian espresso bar open since 1949, with its vintage Gaggia and largely original decor. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'flat-white-soho', 'Flat White', '17 Berwick Street', 'London', 'W1F 0PT', array['Dark Arts']::text[], array['espresso']::text[], 'Soho café that helped bring Antipodean coffee culture to London when it opened in 2005. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kiss-the-hippo-richmond', 'Kiss the Hippo', '21 Sheen Road', 'Richmond', 'TW9 1AD', array['Kiss the Hippo']::text[], array['espresso', 'filter']::text[], 'Roaster''s Richmond café; moved from George Street in 2022. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'monmouth-covent-garden', 'Monmouth Coffee', '27 Monmouth Street', 'London', 'WC2H 9EU', array['Monmouth']::text[], array['espresso', 'filter']::text[], 'Monmouth''s original 1978 shop: beans at the front, a tiny café behind. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'monmouth-coffee-covent-garden')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'federation-brixton', 'Federation Coffee', 'Units 77-78, Brixton Village Market, Coldharbour Lane', 'London', 'SW9 8PS', array['Curve']::text[], array['espresso', 'filter']::text[], 'Brixton Village coffee bar; moved from Unit 46 to Units 77-78. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'federation-coffee-brixton')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'briki-exmouth-market', 'Briki', '67 Exmouth Market', 'London', 'EC1R 4QL', array[]::text[], array['espresso']::text[], 'Greek café-deli known for briki-brewed Greek coffee and freddos. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'brickwood-clapham', 'Brickwood Coffee & Bread', '16 Clapham Common South Side', 'London', 'SW4 7AB', array[]::text[], array['espresso']::text[], 'Australian-style café on the corner of Clapham Common. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'brickwood-coffee-clapham')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'saint-espresso-angel', 'Saint Espresso', 'Angel House, 26 Pentonville Road', 'London', 'N1 9HJ', array['Saint Espresso']::text[], array['espresso', 'filter']::text[], 'Corner café by Angel station from the team behind Leyas. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'gibsons-penton-street', 'Gibson''s', '24 Penton Street', 'London', 'N1 9PS', array[]::text[], array['espresso']::text[], 'Small Australian-style café, about seven seats. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'watchhouse-bermondsey-street', 'WatchHouse Bermondsey Street', '199 Bermondsey Street', 'London', 'SE1 3UW', array['WatchHouse']::text[], array['espresso', 'batch_brew']::text[], 'The original WatchHouse, in a 19th-century graveyard watch house. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'rosslyn-queen-victoria-street', 'Rosslyn Coffee', '78 Queen Victoria Street', 'London', 'EC4N 4SJ', array[]::text[], array['espresso', 'filter']::text[], 'Small wedge-shaped City café near Mansion House. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'rosslyn-coffee-queen-victoria')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'dropshot-wimbledon-park', 'DropShot Coffee', '281 Wimbledon Park Road', 'London', 'SW19 6NW', array[]::text[], array['espresso']::text[], 'Neighbourhood specialty café in Southfields/Wimbledon Park. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'qima-cafe-warren-street', 'Qima Cafe', '21 Warren Street', 'London', 'W1T 5LT', array['Qima']::text[], array['espresso', 'pour_over']::text[], 'Yemeni-coffee specialist café with patisserie. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lane-eight-clapham', 'Lane Eight Coffee', '6 The Pavement', 'London', 'SW4 0HY', array[]::text[], array['espresso', 'filter']::text[], 'Minimalist café opposite Clapham Common, opened 2021. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'rua-holloway-road', 'Rua Coffee Bar', 'Railway Arch 1, 303 Holloway Road', 'London', 'N7 8HS', array[]::text[], array['espresso', 'filter']::text[], 'Roomy railway-arch café behind Holloway Road station. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'batch-baby-de-beauvoir', 'Batch Baby', 'Rose Lipman Building, 43 De Beauvoir Road', 'London', 'N1 5SF', array[]::text[], array['espresso', 'batch_brew', 'filter']::text[], 'Community-minded multi-roaster café near Haggerston. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'nola-peckham', 'Nola', '224 Rye Lane', 'London', 'SE15 4NL', array['Bailies']::text[], array['espresso', 'pour_over', 'cold_brew']::text[], 'Peckham café run by a local couple. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'zero-to-one-widegate-street', 'ZeroToOne Coffee', '19 Widegate Street', 'London', 'E1 7HP', array['ZeroToOne']::text[], array['espresso', 'filter']::text[], 'Roaster-café specialising in Vietnamese specialty coffee. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'nostos-st-james', 'Nostos Coffee St James''s', '6 Orchard Place', 'London', 'SW1H 0BF', array[]::text[], array['espresso', 'filter']::text[], 'Second Nostos café, near St James''s Park. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bad-coffee-hackney-wick', 'Bad Coffee', 'Unit 9, Prince Edward Road', 'London', 'E9 5LX', array['Bad Coffee']::text[], array['espresso', 'filter']::text[], 'Female-led micro-roastery and espresso bar in Hackney Wick. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'esters-stoke-newington', 'Esters', '55 Kynaston Road', 'London', 'N16 0EB', array['Hasbean']::text[], array['espresso', 'filter']::text[], 'Stoke Newington café famous for brunch; walk-ins only. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'browns-of-brockley', 'Browns of Brockley', '5 Coulgate Street', 'London', 'SE4 2RW', array[]::text[], array['espresso', 'filter']::text[], 'Light, airy café by Brockley station with guest roasters, since 2009. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'the-wren-queen-victoria-street', 'The Wren Coffee', 'St Nicholas Cole Abbey, 114 Queen Victoria Street', 'London', 'EC4V 4BJ', array['Workshop']::text[], array['espresso', 'pour_over']::text[], 'Café inside a Wren church near St Paul''s. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'omotesando-koffee-fitzrovia', 'Omotesando Koffee', 'Rathbone Square, 8 Newman Street', 'London', 'W1T 1PB', array['Omotesando Koffee']::text[], array['espresso']::text[], 'First European branch of the Tokyo coffee brand, opened 2018. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'siop-shop-manchester', 'Siop Shop', '53 Tib Street', 'Manchester', 'M4 1LS', array['Dark Woods']::text[], array['espresso', 'filter']::text[], 'Welsh-inspired Northern Quarter café from the Blawd doughnut bakers; Dark Woods plus guests. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'idle-hands-manchester', 'Idle Hands', 'Ground Floor, 35 Dale Street', 'Manchester', 'M1 2HF', array[]::text[], array['espresso', 'pour_over']::text[], 'Northern Quarter café known for rotating guest coffees and sweet pies; began as a pop-up near Piccadilly. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'ancoats-coffee-co', 'Ancoats Coffee Co', 'Unit 9, Royal Mills, 17 Redhill Street', 'Manchester', 'M4 5BA', array['Ancoats Coffee Co']::text[], array['espresso', 'filter']::text[], 'Roastery café in a converted Ancoats mill; one 2026 guide marks it temporarily closed. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'ezra-gil-hilton-street', 'Ezra & Gil', '20 Hilton Street', 'Manchester', 'M1 1FR', array['Union']::text[], array['espresso', 'pour_over']::text[], 'Large Northern Quarter brunch café; a second branch is on Peter Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'trove-levenshulme', 'Trove', '1032 Stockport Road', 'Manchester', 'M19 3WX', array['Has Bean']::text[], array['espresso']::text[], 'Levenshulme bakery-café; a sister site is in Ancoats. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'just-between-friends-tib-street', 'Just Between Friends', '56 Tib Street', 'Manchester', 'M4 1LG', array[]::text[], array['espresso', 'filter']::text[], 'Multi-roaster Northern Quarter café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'just-between-friends-manchester')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'grindsmith-deansgate', 'Grindsmith Deansgate', '231-233 Deansgate', 'Manchester', 'M3 4EN', array[]::text[], array['espresso', 'filter']::text[], 'Larger Grindsmith café that grew from a crowd-funded pod. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'foundation-lever-street', 'Foundation Coffee House', 'Sevendale House, Lever Street', 'Manchester', 'M1 1JB', array[]::text[], array['espresso', 'filter']::text[], 'Very large Northern Quarter coffee house. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'federal-nicholas-croft', 'Federal Cafe & Bar', '9 Nicholas Croft', 'Manchester', 'M4 1EY', array[]::text[], array['espresso']::text[], 'Antipodean-style Northern Quarter café, busy at brunch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'little-victories-bristol', 'Little Victories', '7 Gaol Ferry Steps, Wapping Wharf', 'Bristol', 'BS1 6WE', array['Clifton']::text[], array['espresso', 'filter']::text[], 'Wapping Wharf sister café to Small Street Espresso. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'sweven-north-street', 'Sweven Coffee', '12 North Street', 'Bristol', 'BS3 1HT', array[]::text[], array['espresso', 'filter']::text[], 'Bedminster specialty café with rotating roasts and home-baked cakes. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'sweven-bristol')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'wogan-clement-street', 'Wogan Coffee Roastery & Brew Bar', '2-11 Clement Street', 'Bristol', 'BS2 9EQ', array['Wogan']::text[], array['espresso', 'filter']::text[], 'Family roaster founded 1970, brew bar at the roastery. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'dareshack-wine-street', 'Dareshack', 'Vintry Building, Wine Street', 'Bristol', 'BS1 2BD', array['Triple Co']::text[], array['espresso']::text[], 'Large coffee bar and concept space; Triple Dare house blend. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'fortitude-york-place', 'Fortitude Coffee', '3C York Place', 'Edinburgh', 'EH1 3EB', array['Fortitude']::text[], array['espresso', 'filter']::text[], 'Up a short flight of steps on York Place; branches in Stockbridge and Newington. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lowdown-george-street', 'Lowdown Coffee', '40 George Street', 'Edinburgh', 'EH2 2LE', array[]::text[], array['espresso', 'filter']::text[], 'Basement café reached via a narrow courtyard off George Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'lowdown-edinburgh')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'artisan-roast-broughton', 'Artisan Roast', '57 Broughton Street', 'Edinburgh', 'EH1 3RJ', array['Artisan Roast']::text[], array['espresso', 'filter']::text[], 'One of Edinburgh''s first speciality roaster-cafés. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'laboratorio-espresso-glasgow', 'Laboratorio Espresso', '93 West Nile Street', 'Glasgow', 'G1 2SH', array[]::text[], array['espresso', 'filter']::text[], 'City-centre espresso bar on West Nile Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kember-jones-glasgow', 'Kember & Jones', '134 Byres Road', 'Glasgow', 'G12 8TD', array['Kember & Jones']::text[], array['espresso']::text[], 'West End café-bakery with its own espresso blend. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'papercup-glasgow', 'Papercup Coffee Company', '603 Great Western Road', 'Glasgow', 'G12 8HX', array['Papercup']::text[], array['espresso', 'filter']::text[], 'West End roaster-café; the roastery is nearby on Belmont Lane. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'cottonrake-bakery-glasgow', 'Cottonrake Bakery', '497 Great Western Road', 'Glasgow', 'G12 8HL', array[]::text[], array['espresso']::text[], 'Small West End bakery-café, mostly takeaway. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'milkman-cockburn-street', 'The Milkman', '7 Cockburn Street', 'Edinburgh', 'EH1 1BP', array[]::text[], array['espresso', 'filter']::text[], 'Old Town café with rotating Scottish roasters. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'cairngorm-melville-place', 'Cairngorm Coffee Melville Place', '1 Melville Place', 'Edinburgh', 'EH3 7PR', array['Cairngorm']::text[], array['espresso', 'filter']::text[], 'Bright West End corner café of the Cairngorm roaster. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'cairngorm-coffee-melville-street')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'laynes-espresso-leeds', 'Laynes Espresso', '16 New Station Street', 'Leeds', 'LS1 5DL', array['Square Mile']::text[], array['espresso', 'filter']::text[], 'A minute from Leeds station; serving speciality coffee since 2011. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'laynes-espresso')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'mrs-athas-leeds', 'Mrs Atha''s', '18 Central Road', 'Leeds', 'LS1 6DE', array[]::text[], array['espresso']::text[], 'Independent coffee shop off Briggate known for all-day breakfasts. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'six-eight-kafe-millennium-point', '6/8 Kafé', 'Millennium Point, Curzon Street', 'Birmingham', 'B4 7XG', array['Has Bean']::text[], array['espresso', 'filter']::text[], 'The surviving 6/8 Kafé; the original Temple Row shop closed in 2017. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bold-street-coffee-liverpool', 'Bold Street Coffee', '89 Bold Street', 'Liverpool', 'L1 4HF', array[]::text[], array['espresso', 'filter']::text[], 'Liverpool city-centre specialty café, open since 2010. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select '92-degrees-hardman-street', '92 Degrees', '24 Hardman Street', 'Liverpool', 'L1 9AX', array['92 Degrees']::text[], array['espresso', 'filter']::text[], 'Roaster-café at the corner of Hardman and Hope Streets. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'steam-yard-sheffield', 'Steam Yard', 'Unit 1-2 Aberdeen Court, 97 Division Street', 'Sheffield', 'S1 4GE', array['Square Mile']::text[], array['espresso', 'filter']::text[], 'Division Street café; house espresso now Square Mile''s Red Brick. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'hot-numbers-gwydir-street', 'Hot Numbers', 'Unit 6, Dales Brewery, Gwydir Street', 'Cambridge', 'CB1 2LJ', array['Hot Numbers']::text[], array['espresso', 'filter']::text[], 'Roaster-café in a former brewery, with live music. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'cartwheel-nottingham', 'Cartwheel Café & Roastery', '16 Low Pavement', 'Nottingham', 'NG1 7DL', array['Cartwheel']::text[], array['espresso', 'filter']::text[], 'Nottingham''s first café to roast on site. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'uncommon-ground-cardiff', 'Uncommon Ground Coffee Roastery', '10-12 Royal Arcade', 'Cardiff', 'CF10 1AE', array['Uncommon Ground']::text[], array['espresso', 'filter']::text[], 'Brothers-run roaster-café in Cardiff''s Royal Arcade. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'coffee-culture-york', 'Coffee Culture', '41 Goodramgate', 'York', 'YO1 7LS', array['York Coffee Emporium']::text[], array['espresso']::text[], 'Multi-floor café in a Grade I-listed medieval building. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'crosby-coffee-lark-lane', 'Crosby Coffee Lark Lane', '62 Lark Lane', 'Liverpool', 'L17 8UU', array['Crosby Coffee']::text[], array['espresso', 'filter']::text[], 'Second shop of the Crosby roaster. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kapow-thorntons-arcade', 'Kapow Coffee Thornton''s Arcade', '15 Thornton''s Arcade', 'Leeds', 'LS1 6LQ', array[]::text[], array['espresso', 'filter']::text[], 'Arcade branch of Kapow, serving since 2013. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'sibling-roath', 'Sibling', '39 Lochaber Street', 'Cardiff', 'CF24 3LS', array[]::text[], array['espresso']::text[], 'Coffee shop by day, wine bar by night, run by siblings. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'sibling-cardiff')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'hard-lines-central-market', 'Hard Lines Central Market', '23-25 Central Market', 'Cardiff', 'CF10 1AU', array['Hard Lines']::text[], array['espresso']::text[], 'Market stall of the Cardiff roaster. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'faculty-birmingham', 'Faculty', '14 Piccadilly Arcade', 'Birmingham', 'B2 4HD', array['Square Mile']::text[], array['espresso', 'filter']::text[], 'Coffee-focused café opened 2014 by Geoff Lam. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'faculty-coffee-birmingham')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'yorks-stephenson-street', 'Yorks Café & Coffee Roasters', '29 Stephenson Street', 'Birmingham', 'B2 4BH', array['Yorks']::text[], array['espresso', 'batch_brew']::text[], 'Roaster-café by New Street station. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'old-crown-coffee-club', 'Old Crown Coffee Club', '188 High Street, Deritend', 'Birmingham', 'B12 0LD', array[]::text[], array['espresso']::text[], 'Cottage-style coffee hut beside Birmingham''s oldest pub. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'waylands-yard-worcester', 'Wayland''s Yard', '6 Foregate Street', 'Worcester', 'WR1 1DB', array[]::text[], array['espresso', 'filter']::text[], 'Worcester brunch and specialty coffee café; a sister site is in Birmingham. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lagom-newcastle', 'Lagom Coffee Bar', '8 Taylors Court, Monk Street', 'Newcastle upon Tyne', 'NE1 5XD', array[]::text[], array['espresso', 'filter']::text[], 'Scandinavian-leaning coffee bar near Newcastle''s Stephenson Quarter. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'mec-coffee-cardiff', 'Mec Coffee', '130 Crwys Road', 'Cardiff', 'CF24 4NR', array[]::text[], array['espresso', 'filter']::text[], 'Cathays coffee and natural-wine shop; moved from Castle Arcade. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'titch-kilmarnock', 'Titch Coffee House', '57 Titchfield Street', 'Kilmarnock', 'KA1 1QS', array[]::text[], array['espresso']::text[], 'Small Kilmarnock coffee house. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'ottoman-coffeehouse-glasgow', 'Ottoman Coffeehouse', '73 Berkeley Street', 'Glasgow', 'G3 7DX', array[]::text[], array['espresso', 'filter']::text[], 'West End coffeehouse inspired by Istanbul''s coffee houses, founded by two brothers. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'birch-portree', 'Birch', 'Bayfield Road', 'Portree', 'IV51 9EL', array['Birch']::text[], array['espresso', 'filter']::text[], 'Isle of Skye café roasting its own beans since 2021. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'colonna-smalls-bath', 'Colonna & Small''s', '6 Chapel Row', 'Bath', 'BA1 1HN', array['Colonna']::text[], array['espresso', 'filter']::text[], 'Colonna''s original café, opened 2009. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'colonna-and-smalls-bath')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'coffee-at-33-brighton', 'Coffee@33', '33 Trafalgar Street', 'Brighton', 'BN1 4ED', array[]::text[], array['espresso', 'pour_over']::text[], 'One of Brighton''s early specialty cafés. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'espresso-library-cambridge', 'Espresso Library', '210 East Road', 'Cambridge', 'CB1 1BG', array['Coffee Officina']::text[], array['espresso', 'pour_over', 'aeropress']::text[], 'Large coffee-and-cycling café on East Road. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bould-brothers-round-church-street', 'Bould Brothers Coffee', '16 Round Church Street', 'Cambridge', 'CB5 8AD', array[]::text[], array['espresso', 'filter']::text[], 'Opened by two brothers in 2016; house and European guest roasts. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app' and not exists (select 1 from public.venues where slug = 'bould-brothers-coffee-cambridge')
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'missing-bean-turl-street', 'The Missing Bean', '14 Turl Street', 'Oxford', 'OX1 3DQ', array['Missing Bean']::text[], array['espresso']::text[], 'Oxford''s longest-running independent roaster-café, since 2009. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'society-cafe-oxford', 'Society Café', '12-16 St Michael''s Street', 'Oxford', 'OX1 2DU', array[]::text[], array['espresso', 'filter']::text[], 'Airy specialty café just off Cornmarket. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'society-cafe-bath', 'Society Café', 'Kingsmead Square', 'Bath', 'BA1 2AB', array[]::text[], array['espresso', 'filter']::text[], 'Corner café with a large outdoor terrace on Kingsmead Square. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'pink-lane-coffee-newcastle', 'Pink Lane Coffee', '1 Pink Lane', 'Newcastle upon Tyne', 'NE1 5DW', array['Colour Coffee']::text[], array['espresso', 'filter']::text[], 'Opposite Central Station; beans from its own Colour Coffee roastery. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'strangers-pottergate', 'Strangers Coffee House', '21 Pottergate', 'Norwich', 'NR2 1DS', array['Strangers']::text[], array['espresso', 'filter']::text[], 'Central Norwich roaster-café overlooking the lanes. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'two-hundred-degrees-flying-horse-walk', '200 Degrees Flying Horse Walk', '16 Flying Horse Walk', 'Nottingham', 'NG1 2HN', array['200 Degrees']::text[], array['espresso', 'filter']::text[], 'The roaster''s original café, in the Old Flying Horse Inn. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'spring-espresso-fossgate', 'Spring Espresso', '45 Fossgate', 'York', 'YO1 9TF', array['Small Batch']::text[], array['espresso', 'filter']::text[], 'Small, cosy original branch on Fossgate. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'general-merchants-ormeau', 'General Merchants', '361 Ormeau Road', 'Belfast', 'BT7 3GL', array[]::text[], array['espresso']::text[], 'Neighbourhood café and brunch spot on the Ormeau Road. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'origin-harbour-head-porthleven', 'Origin Coffee Harbour Head', 'Harbour Head', 'Porthleven', 'TR13 9JY', array['Origin']::text[], array['espresso', 'filter']::text[], 'Origin''s harbourside café in its Cornish home town. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'established-coffee-belfast', 'Established Coffee', '54 Hill Street', 'Belfast', 'BT1 2LD', array['3FE']::text[], array['espresso', 'filter']::text[], 'Cathedral Quarter specialty café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'output-espresso-belfast', 'Output Espresso', '479 Lisburn Road', 'Belfast', 'BT7 1NH', array[]::text[], array['espresso']::text[], 'Lisburn Road coffee and brunch café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'neighbourhood-cafe-belfast', 'Neighbourhood Cafe', '67 Donegall Street', 'Belfast', 'BT1 2QH', array[]::text[], array['espresso', 'filter', 'pour_over']::text[], 'Cathedral Quarter café; moved to its current Donegall Street home in 2025. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kaffe-o-belfast', 'Kaffe-o', '73 Botanic Avenue', 'Belfast', 'BT7 1JL', array[]::text[], array['espresso']::text[], 'Nordic-style café, one of a small Belfast group. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'the-espresso-room-bloomsbury', 'The Espresso Room', '31-35 Great Ormond Street', 'London', 'WC1N 3HZ', array[]::text[], array['espresso', 'batch_brew']::text[], 'Long-running tiny espresso bar opposite Great Ormond Street Hospital. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'workshop-coffee-belgravia', 'Workshop Coffee', '22 Eccleston Street', 'London', 'SW1W 9LT', array['Workshop']::text[], array['espresso', 'pour_over', 'cold_brew']::text[], 'Workshop Café & Academy, opened February 2026. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lantana-cafe-fitzrovia', 'Lantana Cafe', '13 Charlotte Place', 'London', 'W1T 1SN', array[]::text[], array['espresso']::text[], 'Australian-run café, open since 2008. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'notes-coffee-covent-garden', 'Notes Coffee Roasters', '31 St Martin''s Lane', 'London', 'WC2N 4ER', array['Notes']::text[], array['espresso', 'filter']::text[], 'Notes'' original café-bar near Trafalgar Square. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'association-coffee-creechurch', 'Association Coffee', '10-12 Creechurch Lane', 'London', 'EC3A 5AY', array[]::text[], array['espresso', 'filter']::text[], 'Backstreet City coffee bar near the Gherkin. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'rosslyn-coffee-london-wall', 'Rosslyn Coffee', '118 London Wall', 'London', 'EC2Y 5JA', array[]::text[], array['espresso', 'batch_brew']::text[], 'Rosslyn''s London Wall branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kaffeine-eastcastle', 'Kaffeine Eastcastle', '15 Eastcastle Street', 'London', 'W1T 3AY', array[]::text[], array['espresso', 'batch_brew']::text[], 'Kaffeine''s second, roomier branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'shoreditch-grind', 'Shoreditch Grind', '213 Old Street', 'London', 'EC1V 9NR', array['Grind']::text[], array['espresso']::text[], 'Grind''s original round building on Old Street roundabout. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'story-coffee-clapham', 'Story Coffee', '115 St John''s Hill', 'London', 'SW11 1SZ', array['Modern Standard']::text[], array['espresso', 'filter']::text[], 'Small Scandinavian-styled café on St John''s Hill. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'la-bottega-milanese-leeds', 'La Bottega Milanese', '2 Bond Court', 'Leeds', 'LS1 2JZ', array['Dark Woods']::text[], array['espresso']::text[], 'Italian-style espresso bar; house coffee co-roasted with Dark Woods. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'fika-north-headingley', 'Fika North', '94 Otley Road', 'Leeds', 'LS6 4BA', array[]::text[], array['espresso']::text[], 'Scandinavian-inspired Headingley café, opened 2019. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'out-of-the-woods-water-lane', 'Out of the Woods', '113 Water Lane', 'Leeds', 'LS11 5WD', array['Dark Woods']::text[], array['espresso', 'filter']::text[], 'Small original branch near Holbeck; a larger sister site is at Granary Wharf. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'le-specialty-york', 'Lè Specialty', '23 Fossgate', 'York', 'YO1 9TA', array['Rounton']::text[], array['espresso', 'filter']::text[], 'Malaysian-influenced specialty café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'new-ground-coffee-oxford', 'New Ground Coffee', '2 Windmill Road', 'Oxford', 'OX3 7BU', array['NewGround']::text[], array['espresso', 'filter']::text[], 'Headington roastery and coffee bar; a social enterprise training ex-offenders. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'the-coffee-obsessive-leicester', 'The Coffee Obsessive', '53 Francis Street', 'Leicester', 'LE2 2BE', array[]::text[], array['espresso', 'filter']::text[], 'Stoneygate specialty café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'the-source-coffee-roasters-edinburgh', 'The Source Coffee Roasters', '4 Spittal Street', 'Edinburgh', 'EH3 9DX', array['The Source']::text[], array['espresso', 'filter']::text[], 'Old Town roaster with a coffee bar. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'rhostio-speciality-coffee-cardiff', 'Rhostio Speciality Coffee', '16C Crwys Road', 'Cardiff', 'CF24 4NJ', array['Rhostio']::text[], array['espresso', 'filter']::text[], 'Small-batch roaster and café in the Waterloo Tea building. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select '108-coffee-house-truro', '108 Coffee House', '109 Kenwyn Street', 'Truro', 'TR1 3DJ', array[]::text[], array['espresso']::text[], 'Independent Truro coffee house. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select '13th-floor-coffee-stoke-newington', '13th Floor Coffee', '11 Stoke Newington Church Street', 'London', 'N16 0UH', array[]::text[], array['espresso']::text[], 'Converted horsebox outside St Mary''s Church, from the End of the Road festival team. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kilnfolk-coffee-sheffield', 'Kilnfolk Coffee', 'Unit 1, Chaucer Yard, 50 Clough Road', 'Sheffield', 'S1 4TB', array[]::text[], array['espresso', 'filter']::text[], 'Specialty café beside the Kilnfolk ceramics studio; drinks served in its own pottery. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'dark-arts-coffee-hackney', 'Dark Arts Coffee', '1-5 Rosina Street', 'London', 'E9 6JH', array['Dark Arts']::text[], array['espresso', 'batch_brew']::text[], 'Dark Arts'' Homerton roastery HQ with a café and take-out espresso bar. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bond-st-coffee-brighton', 'Bond St Coffee', '15 Bond Street', 'Brighton', 'BN1 1RD', array[]::text[], array['espresso']::text[], 'Small North Laine specialty café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'late-belfast', 'LATE', '4 Orangefield Lane', 'Belfast', 'BT5 6BW', array[]::text[], array['espresso', 'pour_over']::text[], 'East Belfast specialty café on the former Guilt Trip site. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'general-merchants-belfast', 'General Merchants', '481 Upper Newtownards Road', 'Belfast', 'BT4 3LL', array['White Star']::text[], array['espresso']::text[], 'East Belfast brunch and coffee café near Stormont; sister to the Ormeau Road site. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'bold-street-coffee-manchester', 'Bold Street Coffee', '53 Cross Street', 'Manchester', 'M2 4JN', array[]::text[], array['espresso', 'filter']::text[], 'Manchester outpost of the Liverpool specialty café. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'fortitude-coffee-hamilton-place', 'Fortitude Coffee', '66 Hamilton Place', 'Edinburgh', 'EH3 5AZ', array['Fortitude']::text[], array['espresso', 'pour_over']::text[], 'Fortitude''s Stockbridge café, opened 2020 on the former Ronde site. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select '1841-glasgow', '1841', '14 Vinicombe Street', 'Glasgow', 'G12 8BG', array[]::text[], array['espresso']::text[], 'West End coffee shop near Byres Road. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'society-cafe-cardiff', 'Society Café', '35 St Mary Street', 'Cardiff', 'CF10 1AD', array['Origin']::text[], array['espresso', 'filter']::text[], 'First Welsh site of the Bath/Oxford Society Café group; Origin house blend plus a rotating guest. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'donalds-cardiff-quay-street', 'Donald''s', '18-19 Quay Street', 'Cardiff', 'CF10', array['Allpress']::text[], array['espresso', 'filter']::text[], 'Coffee-and-pies shop in Castle Quarter; a second Cardiff site is on Trade Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'sofu-coffee-compton-street', 'Sofu Coffee', '68 Compton Street', 'London', 'EC1V 0BN', array[]::text[], array['espresso', 'filter']::text[], 'Clerkenwell/Farringdon cafe with a focus on Chinese roasters. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lift-coffee-shoreditch', 'Lift Coffee Shoreditch', 'Shoreditch', 'London', 'TBC', array['Kiss the Hippo']::text[], array['espresso', 'filter']::text[], 'Shoreditch site of Lift Coffee (Kensington Church Street); exact address not yet confirmed. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'ithaka-coffee-digbeth', 'Ithaka Coffee', 'Custard Factory, Gibb Street', 'Birmingham', 'B9 4AA', array['Ithaka']::text[], array['espresso', 'filter']::text[], 'Roastery and coffee shop in Digbeth. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'hey-brew-espresso-selly-oak', 'Hey Brew Espresso', '552-554 Bristol Road', 'Birmingham', 'B29 6BD', array[]::text[], array['espresso']::text[], 'Selly Oak cafe near the university, opened 2022. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'arcade-coffee-herne-hill', 'Arcade Coffee', 'Arch 276, Milkwood Road', 'London', 'SE24 0EZ', array[]::text[], array['espresso']::text[], 'Railway-arch cafe at Herne Hill station. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'pause-kings-heath', 'Pause', 'Unit 2 Kings Court, 90 High Street', 'Birmingham', 'B14 7JZ', array[]::text[], array['espresso', 'filter']::text[], 'Kings Heath coffee shop and bakery that grew out of a pop-up. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'common-origin-birmingham', 'Common Origin', '35-37 Hurst Street', 'Birmingham', 'B5', array[]::text[], array['espresso']::text[], 'Southside coffee shop on Hurst Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'coffee-bar-collective-temple-row', 'The Coffee Bar Collective', '10 Temple Row', 'Birmingham', 'B2 5HG', array[]::text[], array['espresso', 'filter']::text[], 'City-centre speciality bar by the Great Western Arcade, formerly The Coffee Bar. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'watchhouse-northcote-road', 'WatchHouse Northcote Road', '28 Northcote Road', 'London', 'SW11 1NZ', array['WatchHouse']::text[], array['espresso', 'filter']::text[], 'WatchHouse''s Battersea/Clapham Junction branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'spread-lavender-hill', 'Spread', '170A Lavender Hill', 'London', 'SW11 5TG', array[]::text[], array['espresso']::text[], 'Small early-opening cafe known for its simit. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'cloud-coffee-crookes', 'Cloud Coffee', '227 Crookes', 'Sheffield', 'S10 1TE', array[]::text[], array['espresso', 'filter']::text[], 'Crookes cafe that also sells beans and brewing kit. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'mows-coffee-sheffield', 'Mow''s Coffee', 'Sellers Wheel, 151 Arundel Street', 'Sheffield', 'S1 2NU', array[]::text[], array['espresso', 'filter']::text[], 'Small city-centre coffee bar at Sellers Wheel. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select '2323-coffee-sheffield', '2323 Coffee', '20 Norfolk Row', 'Sheffield', 'S1 2PA', array[]::text[], array['espresso', 'filter']::text[], 'Multi-roaster shop rotating three or four roasts every few weeks. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'foundry-coffee-roasters-neepsend', 'Foundry Coffee Roasters', 'Cutlery Works, 73-101 Neepsend Lane', 'Sheffield', 'S3 8AT', array['Foundry']::text[], array['espresso', 'filter']::text[], 'Roastery cafe at Cutlery Works. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'ta-coffee-crookesmoor', 'TA', '313 Crookesmoor Road', 'Sheffield', 'S10 1BD', array[]::text[], array['espresso']::text[], 'Crookesmoor speciality cafe listed by European Coffee Trip. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'asap-coffee-tariff-street', 'ASAP Coffee', '6 Tariff Street', 'Manchester', 'M1 2FF', array[]::text[], array['espresso', 'filter']::text[], 'Northern Quarter cafe on the former Takk site. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'raw-coffee-mill-hill', 'Raw Coffee', '10 Mill Hill', 'Leeds', 'LS1 5DQ', array['Raw']::text[], array['espresso', 'filter']::text[], 'Speciality shop and roastery near Leeds station. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'livetts-coffee-leeds', 'Livett''s Coffee Shop', '6 St Peter''s Square', 'Leeds', 'LS9 8AH', array[]::text[], array['espresso']::text[], 'Cultural Quarter coffee shop. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'miles-and-co-coffee-kirkgate', 'Miles & Co Coffee', '94 Kirkgate', 'Leeds', 'LS2 7DJ', array[]::text[], array['espresso', 'filter']::text[], 'Moved from Kirkgate Market to Kirkgate. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'sonder-grand-arcade', 'Sonder', '27-28 Grand Arcade', 'Leeds', 'LS1 6PG', array[]::text[], array['espresso']::text[], 'Japanese-retro lifestyle store and cafe. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'colonna-smalls-leather-lane', 'Colonna & Small''s', '96a Leather Lane', 'London', 'EC1N 7TX', array['Colonna']::text[], array['espresso', 'filter']::text[], 'Colonna''s London shop, near Farringdon. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'lodestar-coffee-clapton', 'Lodestar Coffee', '163 Clarence Road', 'London', 'E5 8EE', array[]::text[], array['espresso', 'filter']::text[], 'Lower Clapton coffee shop. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'arabica-spitalfields', '% Arabica Spitalfields Market', '2 Market Street', 'London', 'E1 6DT', array['% Arabica']::text[], array['espresso', 'filter']::text[], 'Spitalfields Market branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'arabica-broadway-market', '% Arabica Broadway Market', '33 Broadway Market', 'London', 'E8 4PH', array['% Arabica']::text[], array['espresso', 'filter']::text[], 'UK flagship of % Arabica. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'nagare-carnaby', 'Nagare Coffee Carnaby', '2 Newburgh Street', 'London', 'W1F 7RD', array[]::text[], array['espresso', 'filter']::text[], 'Nagare''s second site, off Carnaby Street. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'door-coffee-bar-brixton', 'Door Coffee Bar', '244 Ferndale Road', 'London', 'SW9 8FR', array['Volcano', 'Assembly']::text[], array['espresso', 'filter']::text[], 'Brixton bar from Volcano Coffee Works and Assembly. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'allpress-dalston', 'Allpress Espresso Roastery & Cafe', '55 Dalston Lane', 'London', 'E8 2NG', array['Allpress']::text[], array['espresso', 'filter']::text[], 'Allpress''s London roastery cafe. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'running-late-coffee-mare-street', 'Running Late Coffee', '249b Mare Street', 'London', 'E8 3NS', array[]::text[], array['espresso']::text[], 'Takeaway hatch near London Fields, opened 2024. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'paradox-netil-market', 'Paradox Design + Coffee', 'Unit A, Netil Market, 13-23 Westgate Street', 'London', 'E8 3RL', array[]::text[], array['espresso', 'filter']::text[], 'Netil Market kiosk by London Fields. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'leighs-de-beauvoir', 'Leigh''s', 'One and a Half, Ardleigh Road', 'London', 'N1 4HS', array[]::text[], array['espresso']::text[], 'De Beauvoir cafe, opened January 2025. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'grind-spitalfields-market', 'Grind Spitalfields Market', 'Old Spitalfields Market, Commercial Street', 'London', 'E1 6EW', array['Grind']::text[], array['espresso']::text[], 'Takeaway truck inside Old Spitalfields Market. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'colombian-coffee-company-soho', 'The Colombian Coffee Company', '22 Greek Street', 'London', 'W1D 4DY', array['The Colombian Coffee Company']::text[], array['espresso', 'filter']::text[], 'Soho cafe of the Colombian-owned roaster. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'fuckoffee-bermondsey', 'Fuckoffee', '163-167 Bermondsey Street', 'London', 'SE1 3UW', array[]::text[], array['espresso']::text[], 'Long-running Bermondsey Street cafe. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'milk-run-tooting', 'Milk Run', '16-18 Ritherdon Road', 'London', 'SW17 8QD', array[]::text[], array['espresso']::text[], 'Bakery and coffee spin-off of Milk, Balham. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'wolfox-covent-garden', 'Wolfox Speciality Coffee', '19 Monmouth Street', 'London', 'WC2H 9DD', array[]::text[], array['espresso', 'filter']::text[], 'Covent Garden branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'kiss-the-hippo-old-street', 'Kiss the Hippo', '145 City Road', 'London', 'EC1V 1AW', array['Kiss the Hippo']::text[], array['espresso', 'filter']::text[], 'Old Street/Shoreditch branch. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'artista-perfetto-ancoats', 'Artista Perfetto', '130 Oldham Road', 'Manchester', 'M4 6BG', array[]::text[], array['espresso']::text[], 'Small Ancoats coffee shop. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'fort-coffee-deansgate', 'Fort Coffee', '255 Deansgate', 'Manchester', 'M3 4EN', array['Fort']::text[], array['espresso', 'filter']::text[], 'Roastery cafe in Deansgate Mews. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'pulp-coffee-noma', 'Pulp Coffee', 'Sadler''s Yard, Hanover Street', 'Manchester', 'M4 4AH', array[]::text[], array['espresso', 'filter']::text[], 'Pop-up unit in NOMA. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'hikari-koffee-didsbury', 'Hikari Koffee', '2 Albert Hill Street', 'Manchester', 'M20 6RF', array[]::text[], array['espresso']::text[], 'Japanese-inspired kiosk in Didsbury Village. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'allpress-manchester-noma', 'Allpress Espresso', 'Unit 3, Redfern Building, Dantzic Street', 'Manchester', 'M4 4AH', array['Allpress']::text[], array['espresso', 'filter']::text[], 'Allpress''s Manchester cafe and training hub. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'boxx2boxx-northenden', 'Boxx2Boxx Coffee', '399 Palatine Road', 'Manchester', 'M22 4JS', array[]::text[], array['espresso']::text[], 'Northenden cafe. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'pollen-bakery-ancoats', 'Pollen Bakery', 'Cotton Field Wharf, 8 New Union Street', 'Manchester', 'M4 6FQ', array['Hasbean']::text[], array['espresso', 'filter']::text[], 'Bakery and cafe by New Islington Marina. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'mancoco-hewitt-street', 'ManCoCo', 'Arch 85, Hewitt Street', 'Manchester', 'M15 4GB', array['ManCoCo']::text[], array['espresso', 'filter']::text[], 'Roastery and coffee bar in a railway arch behind Deansgate. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'small-street-bristol', 'Small Street Espresso', '23 Small Street', 'Bristol', 'BS1 1DW', array['Round Hill', 'Workshop']::text[], array['espresso', 'filter']::text[], 'Tiny Bristol bar. Espresso-focused. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'machina-edinburgh', 'Machina Espresso', '6 Brougham Place', 'Edinburgh', 'EH3 9HW', array['Machina']::text[], array['espresso', 'filter']::text[], 'Edinburgh roaster + bar. Tight espresso programme. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'tamper-sellers-wheel', 'Tamper Sellers Wheel', '149 Arundel Street', 'Sheffield', 'S1 2NU', array['Workshop']::text[], array['espresso', 'filter', 'pour_over']::text[], 'Kiwi-run Sheffield landmark. Brunch + pour-over. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;
insert into public.venues (slug, name, address_line1, city, postcode, roasters, brew_methods, notes, created_by)
select 'curators-fenchurch', 'Curators Coffee Studio', '9A Cullum Street', 'London', 'EC3M 7JJ', array['Nude', 'Workshop']::text[], array['espresso', 'filter']::text[], 'Tucked-away City studio with rotating roasters. Added by the public-review import.', u.id
  from auth.users u where u.email = 'importer@public-sources.internal.caffiends.app'
on conflict (slug) do nothing;

-- Reviews + provenance -----------------------------------------------------
begin;
set constraints public.reviews_reviewer_bucket_rank_unique deferred;
select public._public_import_review(
  'b247-flat-whites-greytone',
  'bristol247@public-sources.internal.caffiends.app',
  'greytone-bristol',
  'greytone-coffee-bristol',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Bristol''s best flat white.

Paraphrased from Bristol247 (Local magazine, Jan 2024).',
  'bristol247',
  'Bristol247',
  'https://www.bristol247.com/food-and-drink/news-food-and-drink/these-five-best-flat-whites-bristol/',
  'Ranked first in the five best flat whites in Bristol.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'b247-flat-whites-wogan',
  'bristol247@public-sources.internal.caffiends.app',
  'wogan-clement-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  5::smallint,
  4::smallint,
  'The second-best flat white in Bristol.

Paraphrased from Bristol247 (Local magazine, Jan 2024).',
  'bristol247',
  'Bristol247',
  'https://www.bristol247.com/food-and-drink/news-food-and-drink/these-five-best-flat-whites-bristol/',
  'Ranked second in the five best flat whites in Bristol.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'b247-full-court-press-2014',
  'bristol247@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'A near-perfect flat white, technique and craft in balance. A marvellous addition to the city.

Paraphrased from Bristol247 (Local magazine, Jan 2014).',
  'bristol247',
  'Bristol247',
  'https://www.bristol247.com/food-and-drink/cafes/full-court-press/',
  'Review: the flat white a near-perfect balance of technique and craft; a marvellous addition to Bristol''s increasingly sophisticated coffee options.',
  null,
  'inferred',
  0.953,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.81,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'b247-little-victories',
  'bristol247@public-sources.internal.caffiends.app',
  'little-victories-bristol',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Fantastic coffee at one of Bristol''s ten best cafés.

Paraphrased from Bristol247 (Local magazine, Jan 2024).',
  'bristol247',
  'Bristol247',
  'https://www.bristol247.com/food-and-drink/cafes/bristols-10-best-cafes-according-to-our-eatdrink24-7-panellists/',
  'On the EatDrink24/7 panel''s list of Bristol''s 10 best cafés; one panellist singles out the coffee as fantastic.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'b247-small-st-2014',
  'bristol247@public-sources.internal.caffiends.app',
  'small-street-bristol',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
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
  'balance-workshop-belgravia',
  'balance-journal@public-sources.internal.caffiends.app',
  'workshop-coffee-belgravia',
  null,
  '2026-04-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Quieter and more refined than the old Clerkenwell shop, with coffee up to Workshop''s usual standard.

Paraphrased from Balance Journal (Roaster blog, Apr 2026).',
  'balance-journal',
  'Balance Journal',
  'https://balancejournal.co/food-drink/workshop-coffee-review',
  'Review: quieter and more refined than Workshop''s old Clerkenwell space; coffee consistent with the brand''s usual standard; courses for home brewers and trade.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'batch-cambridge-bould-brothers',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'bould-brothers-round-church-street',
  'bould-brothers-coffee-cambridge',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Still a top contender for Cambridge''s best specialty coffee; small, so drink up rather than settle in.

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2024).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://www.batchcoffee.co.uk/stories/best-cafes-cambridge',
  '''The Best Cafes in Cambridge'': still a top contender for the best specialty coffee in Cambridge; the Round Church Street shop is small, so better for coffee than a long laptop session.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'batch-glasgow-papercup',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  5::smallint,
  'A West End fixture that still gets the basics brilliantly right.

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2024).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://batchcoffee.co.uk/stories/the-best-cafes-in-glasgow/',
  '''Tom''s Guide to Glasgow Coffee Shops'': a West End fixture since 2012 and still one of the best examples of a Glasgow café getting the basics brilliantly right; as much a design destination as a coffee shop.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'batch100-2026-crosby',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'crosby-coffee-lark-lane',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Number 20 on a 2026 top-100 of UK coffee shops (branch not named).

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2026).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://batchcoffee.co.uk/stories/best-coffee-shop-uk/',
  '2026 top-100 UK coffee shops (the retailer''s opinion): ''Crosby – Liverpool'' at #20; branch not specified.',
  null,
  'inferred',
  0.781,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.664,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'batch100-2026-laynes',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Number 19 on a 2026 top-100 of UK coffee shops.

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2026).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://batchcoffee.co.uk/stories/best-coffee-shop-uk/',
  '2026 top-100 UK coffee shops (the retailer''s opinion): Laynes Espresso at #19.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'batch100-2026-lowdown',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Number 18 on a 2026 top-100 of UK coffee shops.

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2026).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://batchcoffee.co.uk/stories/best-coffee-shop-uk/',
  '2026 top-100 UK coffee shops (the retailer''s opinion): Lowdown, Edinburgh at #18.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'batch100-2026-yorks',
  'batch-coffee-club@public-sources.internal.caffiends.app',
  'yorks-stephenson-street',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Named on a 2026 top-100 of UK coffee shops (branch not named).

Paraphrased from Batch Coffee Club (Subscription retailer, Jan 2026).',
  'batch-coffee-club',
  'Batch Coffee Club',
  'https://batchcoffee.co.uk/stories/best-coffee-shop-uk/',
  '2026 top-100 UK coffee shops (the retailer''s opinion): ''Yorks – Birmingham''; branch not specified.',
  null,
  'inferred',
  0.751,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.638,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'bb-full-court-press-2015',
  'bristol-bites@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2015-05-06'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Excellent coffee and service; possibly the best of the city''s coffee houses.

Paraphrased from Bristol Bites (Blog, May 2015).',
  'bristol-bites',
  'Bristol Bites',
  'https://www.bristolbites.co.uk/2015/05/06/full-court-press-broad-street-review/',
  'Review (Will Pearce): praises the coffee and the service; among the area''s coffee houses it ''might just be the daddy of them all''.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Dates the Broad Street site to 2013, against Time Out''s 2012; minor.'
);
select public._public_import_review(
  'bcg-108-truro',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  '108-coffee-house-truro',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  31000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Listed in the Best Coffee Guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-108-coffee-house-gb-5114',
  'Café listing in the Best Coffee Guide.',
  null,
  'inferred',
  0.796,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.677,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-92-degrees',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  '92-degrees-hardman-street',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  32000,
  8::smallint,
  4::smallint,
  4::smallint,
  'House-roasted coffee near the cathedrals.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/cafe/92-degrees-coffee-gb-4007',
  'Guide entry: in-house roasted coffee and artisan sandwiches near the city''s two cathedrals, 24 Hardman Street.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-ancoats-coffee',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  9::smallint,
  4::smallint,
  5::smallint,
  'House-roasted coffee in a beautiful converted warehouse, with a small, interesting lunch menu.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-ancoats-coffee-co-gb-4310',
  'Editor''s note: a beautiful converted warehouse; small but interesting food offering suited to a lunchtime stop; beans roasted in house.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-association-creechurch',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'association-coffee-creechurch',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Editor''s pick: coffee among London''s best, welcoming to suits and locals alike.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/association-coffee',
  'Editor''s Pick listing: its baristas make coffee that ranks among the capital''s best; bankers and East Londoners alike feel at home.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-bond-st-coffee',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'bond-st-coffee-brighton',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  33000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed in a curated UK specialty coffee guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-bond-st-coffee-gb-4163',
  'Guide listing for the Bond Street café.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-brew-lab',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'brew-lab-edinburgh',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Bright, experimental brew bar always pushing extraction further.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2018).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/brew-lab-coffee-gb-4390',
  'Editor''s listing: bright spot forever experimenting with how much can be extracted from coffee.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-brickwood-clapham',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'brickwood-clapham',
  'brickwood-coffee-clapham',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The local favourite: a big café on the corner of Clapham Common.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-brickwood-coffee-bread',
  'Editor''s review: the local favourite, a large café on the northeast corner of the Common.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-cairngorm-melville',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'cairngorm-melville-place',
  'cairngorm-coffee-melville-street',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Bright, spacious sibling to the original, and a good place to work over a coffee.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2019).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/cafe/cairngorm-coffee-co-gb-4093',
  'Editor''s review: the Melville Place site is bright, open and spacious next to the cosy original; good for working.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-catalyst',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The in-house roast covers espresso, V60 and batch brew, served by a friendly team.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-catalyst-cafe-gb-2478',
  'Listing: house roast used for both espresso drinks and filter (V60 and batch brew); friendly staff.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-coffee-culture-york',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'coffee-culture-york',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  34000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Local York Emporium coffee on Goodramgate.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-coffee-culture-gb-7994',
  'Guide listing: Goodramgate café serving York Emporium as house roaster.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-curators-cullum-street',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'curators-fenchurch',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Listed in the Best Coffee Guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/curators-coffee-studio',
  'Café listing for Curators Coffee Studio in the Best Coffee Guide.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-dcsa-leather-lane',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'department-leather-lane',
  'department-of-coffee-leather-lane',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  9::smallint,
  4::smallint,
  5::smallint,
  'Some of the friendliest baristas in town, and room to sit and watch Leather Lane go by.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2018).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/department-of-coffee-and-social-affairs',
  'Editor''s review: some of the friendliest baristas in town; plenty of space to sit with a view of the street; exposed brick and stripped floors.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Several listings mark the Leather Lane site permanently closed. Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-esters-tolley',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'esters-stoke-newington',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  5::smallint,
  'A coffee-industry founder''s idea of the perfect local café.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/blogs/people-and-places/coffee-and-interview-with-andrew-tolley',
  'Best Coffee Guide interview with Taylor St Baristas co-founder Andrew Tolley, who calls Esters everything he wants in a local café; also listed in the guide''s brew-bar round-up.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-ezra-gil',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'ezra-gil-hilton-street',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  35000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Union on espresso, plus pour-over and French press options.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/pages/cafe-ezra-and-gil-gb-4312',
  'Listing: Union coffee, with pour-over and French press filters.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-federal-nicholas-croft',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'federal-nicholas-croft',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Relaxed, friendly specialty stop in the Northern Quarter.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-federal-cafe-bar-gb-4313',
  'Guide listing with editor''s note: relaxed space, friendly staff, outdoor seating on a street that can get busy.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-federation-brixton',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'federation-brixton',
  'federation-coffee-brixton',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  5::smallint,
  4::smallint,
  'One of London''s leading coffee destinations, with a strong filter list.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-federation-coffee',
  'Guide listing: Brixton Village Market bar with espresso on a La Marzocco and a strong filter selection, called one of London''s leading coffee destinations.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-flat-white-soho',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'flat-white-soho',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Recently reinvented around Dark Arts coffee, and still a Soho staple.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/pages/cafe-flat-white',
  'Listing: has reinvented itself recently, now serves Dark Arts coffee, and remains a Soho staple.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-formative',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'formative-st-james',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Home of 2023 UK Barista Champion Ian Kissick, serving its own roasts alongside guests in a polished space hidden off Victoria Street.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2024).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-formative-coffee-gb-6174',
  'Listing: tucked away on Butler Place off Victoria Street; home of 2023 UK Barista Champion Ian Kissick; a slick café serving its own and guest coffees in an elevated space.',
  null,
  'inferred',
  0.923,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.785,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-full-court-press',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A staple of the Bristol scene, rotating roasters such as Round Hill and Square Mile.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-full-court-press-gb-4271',
  'Listing: a staple of Bristol''s coffee scene; coffee changed regularly using speciality roasters such as Roundhill and Square Mile.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-general-merchants-east',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'general-merchants-belfast',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  36000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed in a curated UK specialty coffee guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-general-merchants-gb-5811',
  'Guide listing for General Merchants (separate from the guide''s 361 Ormeau Road entry).',
  null,
  'inferred',
  0.721,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.613,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-general-merchants-ormeau',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'general-merchants-ormeau',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  37000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed in a curated UK specialty coffee guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-general-merchants-361-gb-5614',
  'Guide listing for the Ormeau Road café.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-hard-lines-central-market',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'hard-lines-central-market',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Excellent coffee from a team that knows its stuff; mainly takeaway.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-hard-lines-gb-4419',
  'Editor''s review of the Central Market unit: excellent coffee from people who know their stuff; mostly a takeaway space, with seating at a separate stall.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-idle-hands',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed in the Best Coffee Guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2024).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/idle-hands-coffee-gb-5523',
  'Café listing for Idle Hands Coffee, 35 Dale Street, in the Best Coffee Guide.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-just-between-friends',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed in the Best Coffee Guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2024).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-just-between-friends-gb-5135',
  'Café listing for Just Between Friends, 56 Tib Street, in the Best Coffee Guide.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-kaffe-o-botanic',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'kaffe-o-belfast',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  38000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed in a curated UK specialty coffee guide.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-kaffe-o-botanic-avenue-gb-5617',
  'Guide listing for the Botanic Avenue café.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-kaffeine',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  39000,
  7::smallint,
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
  'bcg-kaffeine-eastcastle',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'kaffeine-eastcastle',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Quality coffee and food with real hospitality.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/cafe/kaffeine-eastcastle',
  'Listing praises the hospitality and the quality of coffee and food; notes it was the first London café to pay the London Living Wage.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-kiss-the-hippo-george-street',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'kiss-the-hippo-richmond',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  8::smallint,
  4::smallint,
  4::smallint,
  'On-site roasting and a filter bar across two floors in Richmond.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/kiss-the-hippo-coffee-gb-5893',
  'Guide listing: two-floor Richmond café at 50 George Street roasting on site, with a Kinto filter bar and brunch.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-lantana-original-2008',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'lantana-cafe-fitzrovia',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of London''s pioneering specialty cafés, coffee taken as seriously as food.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/blogs/news/londons-original-speciality-coffeeshops-open-since-2008-or-earlier',
  'Included in the guide''s round-up of London''s original specialty coffee shops: opened 2008 as an all-day café where coffee mattered as much as the food, moving from Monmouth to Square Mile and then Alchemy beans.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-laynes-espresso',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  9::smallint,
  5::smallint,
  3::smallint,
  'A destination for visiting coffee drinkers, a minute from the station, and busy because of it.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/cafe/laynes-espresso-gb-4451',
  'Listing: a destination café for visitors; no more than a minute''s walk from Leeds'' mainline station, so it can get very busy.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-monmouth-borough',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'monmouth-borough',
  'monmouth-coffee-borough',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  8::smallint,
  4::smallint,
  3::smallint,
  'So popular that the coffee queue and the bean queue both usually spill into the street.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/pages/cafe-monmouth-coffee-borough-market',
  'Listing: separate queues for coffee and for beans, both of which generally extend out into the street.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-monmouth-covent-garden',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'monmouth-covent-garden',
  'monmouth-coffee-covent-garden',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Where London''s coffee movement began: beans and pastries up front, a small café squeezed in at the back.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/monmouth-coffee-covent-garden',
  'Listing (index summary): where it all began for the London coffee movement; beans and baked goods at the front, small café area at the rear.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Excerpt attribution comes from the search index''s summary of this URL. Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-origin-charlotte-road',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'origin-charlotte-street',
  'origin-coffee-shoreditch',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A terrific addition to London''s top tier of cafés.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/origin-coffee-roasters',
  'Editor''s review: a terrific addition to London''s growing selection of top-tier cafés.',
  null,
  'inferred',
  0.803,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.683,
  '2026-12-19'::date,
  'Review is of Origin''s Charlotte Road (EC2A) café; the seed venue lists Charlotte Street (W1T). Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-origin-harbour-head',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'origin-harbour-head-porthleven',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Well-made coffee and professional service on Porthleven harbour.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-origin-coffee-harbour-head-gb-5120',
  'Guide listing with editor''s note: coffee made well, service laid-back but professional, a trendy dark-walled space by the harbour.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-prufrock',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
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
  'bcg-saint-espresso',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'saint-espresso-angel',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  9::smallint,
  5::smallint,
  4::smallint,
  'House-roasted espresso and filter that is seriously good, in a stylish room.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2023).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://bestcoffee.guide/cafe/saint-espresso',
  'Guide entry: the Angel site, second from the team behind Leyas; roasts its own beans for espresso and filter; as much about vibe as coffee, and the coffee is seriously good.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-society-bath',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'society-cafe-bath',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  28000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Worth the visit for the coffee and the outdoor seating.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2018).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-society-caf-gb-4030',
  'Editor''s listing: worth visiting for the coffee and the outdoor seating.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-steam-yard',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'steam-yard-sheffield',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  29000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Square Mile coffee on a top-end machine in a courtyard café.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-steam-yard-gb-4494',
  'Guide listing: city-centre café in a listed building with a courtyard, serving Square Mile on a Victoria Arduino Black Eagle.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcg-tamper-sellers-wheel',
  'best-coffee-guide@public-sources.internal.caffiends.app',
  'tamper-sellers-wheel',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  30000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Ozone espresso near Sheffield Hallam University.

Paraphrased from Best Coffee Guide (Coffee guide, Jan 2020).',
  'best-coffee-guide',
  'Best Coffee Guide',
  'https://www.bestcoffee.guide/pages/cafe-tamper-sellers-wheel-gb-4325',
  'Guide listing: Arundel Street café near Sheffield Hallam, serving Ozone on a La Marzocco.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-200-degrees-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'two-hundred-degrees-flying-horse-walk',
  null,
  '2015-08-10'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A cortado with a perfect coffee-to-milk balance, in a handsome old inn.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/08/10/200-degrees-coffee-shop/',
  'Post: at the end of the Old Flying Horse Inn facing Cheapside; the cortado struck a perfect balance of coffee and milk.',
  null,
  'inferred',
  0.883,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.751,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-92-degrees-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  '92-degrees-hardman-street',
  null,
  '2016-04-18'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A roaster-café at the top of Hardman Street, roasting its own beans on site.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/04/18/92-degrees-coffee',
  'Post: at the top of Hardman Street on the corner with Hope Street; roasts its own; roastery moved to the Baltic Triangle and later returned to the original building.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-artisan-roast-broughton-2012',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2012-12-13'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The cosy two-room original, roasting all its own coffee.

Paraphrased from Brian''s Coffee Spot (Blog, Dec 2012).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2012/12/13/artisan-roast-broughton-street/',
  'Post: small two-room original that roasts all its own coffee; a back room called the Mooch has padded benches and a log burner in winter.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-association-creechurch-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'association-coffee-creechurch',
  null,
  '2014-02-20'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A bright City bar serving Square Mile on espresso and AeroPress.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/02/20/association-coffee/',
  'Post: bright L-shaped City coffee bar with a brew bar at the back, serving a range of Square Mile coffee on espresso and AeroPress.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-attendant-fitzrovia-2020',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2020-07-16'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The converted Victorian lavatory still runs smoothly, now on its own roast.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2020).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2020/07/16/attendant-fitzrovia-covid-19-update/',
  'Revisit post (first covered in 2013): the converted Victorian lavatory reopened with screens and temperature checks; small and busy but handled smoothly by at least three staff; the business now roasts its own beans; shortlisted in the blog''s 2020 best-basement award.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-bond-street-coffee-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'bond-st-coffee-brighton',
  null,
  '2015-04-16'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A recommended North Laine coffee stop.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/04/16/bond-street-coffee',
  'Post on the small North Laine café, included in the blog''s Brighton and Hove guide.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-bottega-bond-court-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'la-bottega-milanese-leeds',
  null,
  '2014-10-30'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Italian espresso tradition meets third-wave roasting, now on Dark Woods beans.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/10/30/la-bottega-milanese-bond-court',
  'Post: marries Italian espresso tradition with modern third-wave roasting know-how; updated to note Dark Woods has roasted its coffee since early 2016, after Grumpy Mule.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-brew-lab-2019',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'brew-lab-edinburgh',
  null,
  '2019-07-03'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  9::smallint,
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
  'bcs-caravan-kings-cross-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2014-04-28'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Roastery, coffee bar and restaurant in one, roasting all its coffee on site.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/04/28/caravan-kings-cross/',
  'Post: roastery, coffee bar and restaurant in a cavernous former grain warehouse; all Caravan''s coffee roasted on site on a 25kg roaster you can watch from the big table.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-cartwheel-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'cartwheel-nottingham',
  null,
  '2016-12-22'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Fits an impressive amount into a small shop, roaster included.

Paraphrased from Brian''s Coffee Spot (Blog, Dec 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/12/22/cartwheel-cafe-roastery/',
  'Post: ''Cartwheel has done an amazing job fitting a lot into a small shop''.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-climpsons-broadway-market',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'climpsons-broadway',
  'climpson-and-sons-broadway-market',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A lovely little café a stone''s throw from the roastery.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/tag/climpson',
  'Blog (Climpson tag): a stone''s throw from the Climpson''s Arch roastery, the Climpson and Sons café on Broadway Market is a lovely little spot.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-coffee-at-33-2013',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'coffee-at-33-brighton',
  null,
  '2013-11-14'::date,
  'pilgrimage'::public.review_bucket,
  28000,
  9::smallint,
  4::smallint,
  3::smallint,
  'An early mainstay of Brighton specialty coffee in a minimalist room.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2013).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2013/11/14/coffee33',
  'Post: one of Brighton''s early specialty spots, minimalist décor.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-coffee-culture-york-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'coffee-culture-york',
  null,
  '2015-01-08'::date,
  'pilgrimage'::public.review_bucket,
  29000,
  9::smallint,
  4::smallint,
  5::smallint,
  'Characterful medieval building over several floors, pouring local York Coffee Emporium beans.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/01/08/coffee-culture-york/',
  'Post: long thin slice of a very old building with steep, wonky stairs; coffee from local roaster York Coffee Emporium.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-colonna-smalls-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'colonna-smalls-bath',
  'colonna-and-smalls-bath',
  '2014-01-13'::date,
  'pilgrimage'::public.review_bucket,
  30000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Relaxed and friendly, with a rotating range of single origins on espresso and filter.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/01/13/colonna-smalls/',
  'Post: a relaxed, friendly place with a mix of locals and visitors; single origins on espresso and filter.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-crosby-lark-lane-2022',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'crosby-coffee-lark-lane',
  null,
  '2022-07-07'::date,
  'pilgrimage'::public.review_bucket,
  31000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The Crosby roaster''s second shop, a neat neighbourhood spot on Lark Lane.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2022).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2022/07/07/crosby-coffee-lark-lane/',
  'Post on the roaster''s second shop on Lark Lane, with a little outdoor seating.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-curators-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'curators-fenchurch',
  null,
  '2016-02-17'::date,
  'pilgrimage'::public.review_bucket,
  63000,
  7::smallint,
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
  'bcs-espresso-library-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'espresso-library-cambridge',
  null,
  '2016-10-06'::date,
  'pilgrimage'::public.review_bucket,
  32000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Spacious coffee-and-cycling café; its cake won the blog''s 2016 award.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/10/06/the-espresso-library/',
  'Post on the large East Road coffee-and-cycling café; it won the blog''s 2016 Best Cake Award.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-espresso-room-2022',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'the-espresso-room-bloomsbury',
  null,
  '2022-03-23'::date,
  'pilgrimage'::public.review_bucket,
  33000,
  9::smallint,
  4::smallint,
  3::smallint,
  'A legendary name in London specialty coffee: espresso and batch brew from a tiny room, takeaway cups only.

Paraphrased from Brian''s Coffee Spot (Blog, Mar 2022).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2022/03/23/the-espresso-room-great-ormond-street',
  'Post: a legendary name in London speciality coffee circles; one small room built around espresso and batch brew; outdoor benches only and disposable cups.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-established-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'established-coffee-belfast',
  null,
  '2017-07-27'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A lovely flat white on an exclusive 3FE single origin, with latte art that lasted to the last sip.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/07/27/established-coffee',
  'Post: flat white on a 3FE-roasted El Salvador single origin exclusive to Established; a lovely flat white with latte art that held to the bottom of the cup.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-faculty-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2014-08-11'::date,
  'pilgrimage'::public.review_bucket,
  34000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A coffee-led arcade café near New Street, sharing space with the kitchen next door.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/08/11/faculty',
  'Post: at the southern end of Piccadilly Arcade near New Street; shares seating with neighbouring Sixteen Kitchen.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-federation-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'federation-brixton',
  'federation-coffee-brixton',
  '2017-02-27'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Brixton''s standard-bearer for speciality coffee, with an award-winning espresso on Curve''s house blend.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/02/27/federation-coffee/',
  'Post: a standard-bearer for speciality coffee in Brixton; winner of the blog''s 2017 Best Espresso Award; espresso uses the house blend from Kent roaster Curve.',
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
  'bcs-fortitude-york-place',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'fortitude-york-place',
  null,
  '2014-05-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Long-standing favourite of the blog, and runner-up for its 2019 Best Flat White award.

Paraphrased from Brian''s Coffee Spot (Blog, May 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/05/01/fortitude',
  'Coffee Spot write-up of the York Place café; the blog later named it runner-up for its 2019 Best Flat White Award.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-foundation-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'foundation-lever-street',
  null,
  '2017-11-02'::date,
  'pilgrimage'::public.review_bucket,
  35000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Possibly the biggest specialty coffee house around, with plenty of room to settle in.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/11/02/foundation-coffee-house/',
  'Post: possibly the largest coffee shop the blogger has visited, on the ground floor of Sevendale House.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-full-court-press-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2015-10-07'::date,
  'pilgrimage'::public.review_bucket,
  64000,
  7::smallint,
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
  'bcs-grindsmith-deansgate-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'grindsmith-deansgate',
  null,
  '2015-11-09'::date,
  'pilgrimage'::public.review_bucket,
  36000,
  8::smallint,
  4::smallint,
  4::smallint,
  'The bigger Deansgate follow-up to a pod praised for range and quality of coffee.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/11/09/grindsmith-deansgate',
  'Post on Grindsmith''s Deansgate café, the follow-on from its Greengate pod, whose coffee the blog said outdid many larger places for range and quality.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-hot-numbers-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'hot-numbers-gwydir-street',
  null,
  '2014-09-22'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Coffee is the draw: in-house roasted single origins, and an unusually good decaf espresso.

Paraphrased from Brian''s Coffee Spot (Blog, Sep 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/09/22/hot-numbers/',
  'Post: the coffee is the main draw, single origins only, roasted in-house; decaf espresso bright and full-bodied with no bitterness; menu organised by drink volume.',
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
  'bcs-idle-hands-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2018-11-05'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'First permanent home after years of pop-ups. An excellent single-origin V60: rounded, balanced and full-bodied.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/11/05/idle-hands-dale-street/',
  'Post: the fourth incarnation and first permanent home; a single-origin V60 was excellent, ''a really well-rounded, well-balanced coffee with plenty of body''.',
  null,
  'inferred',
  0.943,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.802,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-just-between-friends-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2018-11-03'::date,
  'pilgrimage'::public.review_bucket,
  37000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Friendly multi-roaster café in the Northern Quarter.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/11/03/just-between-friends-coffee',
  'Post on the Tib Street multi-roaster café.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-kaffeine-2013',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2013-10-24'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Lives up to its reputation for great coffee; a Coffee Spot award winner.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2013).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2013/10/24/kaffeine/',
  'Post: known by reputation as somewhere you get great coffee; small space limits the menu. A 2020 update records the blog''s 2020 Special Award.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-kaffeine-eastcastle-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'kaffeine-eastcastle',
  null,
  '2016-05-02'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Award-winning branch, now with batch brew and brunch.

Paraphrased from Brian''s Coffee Spot (Blog, May 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/05/02/kaffeine-eastcastle',
  'Post (updated after a 2020 reopening): batch-brew filter and a daily brunch menu added; the branch won one of the blog''s 2016 special awards.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-kapow-thorntons-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'kapow-thorntons-arcade',
  null,
  '2017-12-18'::date,
  'pilgrimage'::public.review_bucket,
  38000,
  8::smallint,
  4::smallint,
  4::smallint,
  'The more specialty-focused of Kapow''s branches, tucked into a Victorian arcade.

Paraphrased from Brian''s Coffee Spot (Blog, Dec 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/12/18/kapow-coffee-thorntons-arcade/',
  'Post: the arcade branch is much more specialty-oriented in its approach to coffee.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-kiss-the-hippo-richmond-2020',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'kiss-the-hippo-richmond',
  null,
  '2020-02-13'::date,
  'pilgrimage'::public.review_bucket,
  39000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Written up as a recommended speciality stop in Richmond.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2020).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2020/02/13/kiss-the-hippo-richmond',
  'Brian''s Coffee Spot write-up of the Richmond café.',
  null,
  'inferred',
  0.816,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.694,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-laboratorio-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'laboratorio-espresso-glasgow',
  null,
  '2014-08-04'::date,
  'pilgrimage'::public.review_bucket,
  40000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Carefully made single-origin espresso, with guest roasters rotating through.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/08/04/laboratorio-espresso',
  'Post: a Honduran single-origin double espresso, carefully made; rotating guest roasters alongside the house blend (later switched from Dear Green to Has Bean).',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-laynes-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2014-10-27'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Serving fine Square Mile coffee to Leeds since 2011.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/10/27/laynes-espresso-new-station-street',
  'Post: has been serving fine Square Mile coffee to the folks of Leeds since 2011.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-little-victories-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'little-victories-bristol',
  null,
  '2017-01-05'::date,
  'pilgrimage'::public.review_bucket,
  41000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Small Street Espresso''s harbourside sibling, pouring Clifton Coffee throughout.

Paraphrased from Brian''s Coffee Spot (Blog, Jan 2017).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2017/01/05/little-victories',
  'Post: all the coffee is from local roaster Clifton Coffee; sister café to Small Street Espresso.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-lowdown-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2018-12-13'::date,
  'pilgrimage'::public.review_bucket,
  42000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A basement hideaway off George Street, reached through a narrow courtyard with a few outdoor seats.

Paraphrased from Brian''s Coffee Spot (Blog, Dec 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/12/13/lowdown-coffee',
  'Post: basement café reached via a long, thin basement courtyard with outdoor seating.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-machina-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  null,
  '2014-07-14'::date,
  'pilgrimage'::public.review_bucket,
  65000,
  7::smallint,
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
  'bcs-milkman-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'milkman-cockburn-street',
  null,
  '2015-10-26'::date,
  'pilgrimage'::public.review_bucket,
  43000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Tiny stone-walled café near Waverley serving Dear Green espresso.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/10/26/the-milkman/',
  'Post: tiny triangular stone-walled café near Waverley serving Dear Green espresso; listed in the blog''s 2015 best-cake awards and shortlisted for most popular Coffee Spot.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bcs-newground-roastery-2021',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'new-ground-coffee-oxford',
  null,
  '2021-11-25'::date,
  'pilgrimage'::public.review_bucket,
  44000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Featured: a calm, minimalist roastery coffee bar tucked off Windmill Road.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2021).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2021/11/25/newground-coffee-roastery-coffee-shop',
  'Post on the NewGround roastery coffee shop: a small, light, minimalist warehouse set back from Windmill Road.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-north-star-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'north-star-leeds',
  'north-star-coffee-shop',
  '2017-08-31'::date,
  'pilgrimage'::public.review_bucket,
  11000,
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
  null,
  '2013-02-14'::date,
  'pilgrimage'::public.review_bucket,
  66000,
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
  'bcs-omotesando-2019',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'omotesando-koffee-fitzrovia',
  null,
  '2019-02-25'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  10::smallint,
  4::smallint,
  5::smallint,
  'Precise Japanese coffee bar in Fitzrovia; a 2019 award winner on the blog.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2019).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2019/02/25/omotesando-koffee-london',
  'Post on the Tokyo brand''s first European café in Fitzrovia; it won the blog''s 2019 popular coffee spot award.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-origin-charlotte-road-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'origin-charlotte-street',
  'origin-coffee-shoreditch',
  '2016-01-07'::date,
  'pilgrimage'::public.review_bucket,
  45000,
  8::smallint,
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
  'bcs-ozone-leonard-street-2019',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2019-08-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  9::smallint,
  5::smallint,
  4::smallint,
  'The 2012 original is still going strong, with excellent coffee and food all day.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2019).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2019/08/01/ozone-coffee-roasters',
  'Post: opened on Leonard Street in 2012; the original branch is still going strong, serving excellent coffee and food all day.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-papercup-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2014-07-31'::date,
  'pilgrimage'::public.review_bucket,
  46000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Tiny, with a couple of pavement tables facing the traffic, but worth the stop.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/07/31/papercup-coffee-co',
  'Post: a couple of tables do battle with the heavy traffic outside; limited seating.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-pink-lane-2013',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'pink-lane-coffee-newcastle',
  null,
  '2013-05-06'::date,
  'pilgrimage'::public.review_bucket,
  47000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A coffee-first café opposite Central Station, built around exploring flavour.

Paraphrased from Brian''s Coffee Spot (Blog, May 2013).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2013/05/06/pink-lane-coffee/',
  'Post on the café across from Central Station, set up to explore coffee''s range of flavours.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-prufrock-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2014-03-27'::date,
  'pilgrimage'::public.review_bucket,
  48000,
  8::smallint,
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
  'bcs-rosslyn-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'rosslyn-queen-victoria-street',
  'rosslyn-coffee-queen-victoria',
  '2018-07-30'::date,
  'pilgrimage'::public.review_bucket,
  49000,
  8::smallint,
  4::smallint,
  3::smallint,
  'A compact specialty bar standing out among the City''s chains.

Paraphrased from Brian''s Coffee Spot (Blog, Jul 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/07/30/rosslyn-coffee',
  'Post on the original Queen Victoria Street shop: compact wedge-shaped café among City chains.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-saint-espresso-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'saint-espresso-angel',
  null,
  '2015-10-05'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Strong espresso and filter; won the blog''s Best Filter Coffee award in 2015.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/10/05/saint-espresso',
  'Post praising the espresso and filter; Saint Espresso won the 2015 Coffee Spot Award for Best Filter Coffee.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-shoreditch-grind-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'shoreditch-grind',
  null,
  '2016-04-25'::date,
  'pilgrimage'::public.review_bucket,
  50000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Featured by the blog.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/04/25/shoreditch-grind/',
  'Blog post dedicated to Shoreditch Grind.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-siop-shop-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2018-11-22'::date,
  'pilgrimage'::public.review_bucket,
  51000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Dark Woods on espresso and filter with guest options, from the team behind the Blawd doughnuts. A straightforward, well-made flat white.

Paraphrased from Brian''s Coffee Spot (Blog, Nov 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/11/22/siop-shop',
  'Post: roaster listed as Dark Woods + guests (espresso + filter); the business began as Blawd, wholesale bakers of ''extremely highly-regarded'' doughnuts; he had a simple flat white.',
  null,
  'inferred',
  0.943,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.802,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-six-eight-millennium-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'six-eight-kafe-millennium-point',
  null,
  '2015-09-17'::date,
  'pilgrimage'::public.review_bucket,
  52000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Proper speciality coffee (Has Bean) in an unlikely, mass-market setting.

Paraphrased from Brian''s Coffee Spot (Blog, Sep 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/09/17/68-kafe-millennium-point',
  'Post: a speciality coffee shop in a mass-market setting; Has Bean-based.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-small-st-2017',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'small-street-bristol',
  null,
  '2017-04-05'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  9::smallint,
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
  'bcs-society-bath-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'society-cafe-bath',
  null,
  '2015-02-16'::date,
  'pilgrimage'::public.review_bucket,
  53000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Intimate corner café with a big terrace on Kingsmead Square.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/02/16/society-cafe-kingsmead-square/',
  'Post: corner spot with a large outdoor area; small, intimate interior.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-spring-espresso-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'spring-espresso-fossgate',
  null,
  '2014-09-08'::date,
  'pilgrimage'::public.review_bucket,
  54000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Snug, busy café where excellent coffee is the reason to squeeze in.

Paraphrased from Brian''s Coffee Spot (Blog, Sep 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/09/08/spring-espresso/',
  'Post on the small, tight Fossgate café.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-steam-yard-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'steam-yard-sheffield',
  null,
  '2015-04-20'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Serious about its coffee, on a Grumpy Mule house blend at the time.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2015).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2015/04/20/steam-yard',
  'Post: serious about its coffee, with a house blend from Grumpy Mule (house espresso later changed to Square Mile).',
  null,
  'inferred',
  0.808,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.12,"note":"venue exact; roaster mismatch"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.687,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-store-street-2013',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2013-04-29'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A wonderful place, two and a half years into its run.

Paraphrased from Brian''s Coffee Spot (Blog, Apr 2013).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2013/04/29/store-street-espresso/',
  'Post: Store Street Espresso, unsurprisingly on Store Street, is a wonderful place; open for about two and a half years at the time.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-story-coffee-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'story-coffee-clapham',
  null,
  '2018-10-04'::date,
  'pilgrimage'::public.review_bucket,
  55000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Small, bright café now serving a bespoke Modern Standard roast.

Paraphrased from Brian''s Coffee Spot (Blog, Oct 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/10/04/story-coffee',
  'Post: one tall window onto busy St John''s Hill, three two-person pavement tables; has recently started its own bespoke coffee roasted by Modern Standard.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-strangers-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'strangers-pottergate',
  null,
  '2014-09-29'::date,
  'pilgrimage'::public.review_bucket,
  56000,
  8::smallint,
  4::smallint,
  4::smallint,
  'The hub of Norwich''s specialty scene, later winning a Best Coffee Experience award.

Paraphrased from Brian''s Coffee Spot (Blog, Sep 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/09/29/strangers-coffee-house',
  'Post: the centre of a stronger-than-expected Norwich scene; a 2015 update notes it won the Lunch Business Awards'' Best Coffee Experience.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-takk-2015',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'takk-northern-quarter',
  'takk-tariff-street-manchester',
  '2015-01-12'::date,
  'pilgrimage'::public.review_bucket,
  57000,
  7::smallint,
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
  null,
  '2015-08-20'::date,
  'pilgrimage'::public.review_bucket,
  58000,
  7::smallint,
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
  'bcs-uncommon-ground-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'uncommon-ground-cardiff',
  null,
  '2016-03-10'::date,
  'pilgrimage'::public.review_bucket,
  59000,
  7::smallint,
  4::smallint,
  4::smallint,
  'House-roasted coffee in a sunlit arcade setting.

Paraphrased from Brian''s Coffee Spot (Blog, Mar 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/03/10/uncommon-ground-coffee-roastery/',
  'Post: the arcade location is a strength; the glass roof floods it with sunlight on bright days; roasts its own coffee.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-watchhouse-2018',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'watchhouse-bermondsey-street',
  null,
  '2018-06-07'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Characterful octagonal building; its filter coffee was a runner-up in the blog''s 2018 awards.

Paraphrased from Brian''s Coffee Spot (Blog, Jun 2018).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2018/06/07/the-watch-house-bermondsey-street',
  'Post: octagonal former graveyard watch house; runner-up in the blog''s 2018 Best Filter Coffee Award; pour-over replaced by batch brew.',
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
  null,
  '2017-03-30'::date,
  'pilgrimage'::public.review_bucket,
  60000,
  7::smallint,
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
  'bcs-wren-2014',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'the-wren-queen-victoria-street',
  null,
  '2014-08-14'::date,
  'pilgrimage'::public.review_bucket,
  61000,
  7::smallint,
  4::smallint,
  5::smallint,
  'Workshop espresso and V60 in one of London''s loveliest settings, a Wren church.

Paraphrased from Brian''s Coffee Spot (Blog, Aug 2014).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2014/08/14/the-wren',
  'Post: café in a Wren church; Workshop coffee on espresso and V60; soups and cakes made on site.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcs-yorks-stephenson-2016',
  'brians-coffee-spot@public-sources.internal.caffiends.app',
  'yorks-stephenson-street',
  null,
  '2016-02-11'::date,
  'pilgrimage'::public.review_bucket,
  62000,
  7::smallint,
  4::smallint,
  4::smallint,
  'House-roasted espresso and batch brew a couple of minutes from New Street.

Paraphrased from Brian''s Coffee Spot (Blog, Feb 2016).',
  'brians-coffee-spot',
  'Brian''s Coffee Spot',
  'https://www.brian-coffee-spot.com/2016/02/11/yorks-bakery-cafe-stephenson-street/',
  'Post: compact wedge-shaped room by New Street station; house-roasted espresso and bulk brew.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-calico-waterloo',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'calico-waterloo',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Made the 2026 national top-44 list, one of eleven London entries.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Calico Coffee.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-carbon-kopi-barons-court',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'carbon-kopi-barons-court',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named in the headline of Time Out''s report on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Carbon Kopi.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-catalyst-grays-inn-road',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'On the 2026 national top-44 list, among the eleven London shops.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Catalyst.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-dareshack-wine-street',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'dareshack-wine-street',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  4::smallint,
  'One of four Bristol shops on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Dareshack (Bristol).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-formative-st-james',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'formative-st-james',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Included on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Formative Coffee.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-greytone-bristol',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'greytone-bristol',
  'greytone-coffee-bristol',
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  5::smallint,
  4::smallint,
  'One of four Bristol shops on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Greytone (Bristol).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-just-between-friends-tib-street',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Named on the 2026 national list; reported as the North West''s entry.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://secretmanchester.com/just-between-friends-manchester-best-coffee-shops-uk-2026/',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Just Between Friends (Manchester).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-lagom-newcastle',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'lagom-newcastle',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Newcastle''s entry on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Lagom Coffee Bar (Newcastle).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-mec-coffee-cardiff',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'mec-coffee-cardiff',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Cardiff''s entry on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Mec Coffee (Cardiff).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-moonstruck-stockwell',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'moonstruck-stockwell',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Named on the 2026 national top-44 list; a neighbourhood café that made the cut.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Moonstruck Cafe.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-nostos-st-james',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'nostos-st-james',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  9::smallint,
  5::smallint,
  4::smallint,
  'The St James''s café is one of the London entries on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Nostos (St James).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-prufrock-coffee',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Still on the 2026 national top-44 list, named in Time Out''s headline alongside Catalyst and Carbon Kopi.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Prufrock Coffee.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-saint-nine-southwark',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'saint-nine-southwark',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Included on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Saint Nine Coffee.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-scenery-southwark',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'scenery-southwark',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Included on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Scenery.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-siop-shop-manchester',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Manchester''s entry on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Siop Shop (Manchester).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-special-guests-marylebone',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  8::smallint,
  5::smallint,
  4::smallint,
  'One of the eleven London shops on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Special Guests.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-specialty-cafetiere-hackney',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'specialty-cafetiere-hackney',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Included on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Specialty Cafetière.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-sweven-north-street',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'sweven-north-street',
  'sweven-bristol',
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  8::smallint,
  5::smallint,
  4::smallint,
  'One of four Bristol shops on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Sweven (Bristol).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-titch-kilmarnock',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'titch-kilmarnock',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  8::smallint,
  5::smallint,
  4::smallint,
  'On the 2026 national top-44 list; Time Out singles it out as a small-town pick.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Titch Coffee (Kilmarnock).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-waylands-yard-worcester',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'waylands-yard-worcester',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  7::smallint,
  5::smallint,
  4::smallint,
  'Worcester''s entry on the 2026 national top-44 list, picked out by Time Out as proof the list reaches beyond the big cities.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Wayland''s Yard (Worcester).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-wogan-clement-street',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'wogan-clement-street',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  7::smallint,
  5::smallint,
  4::smallint,
  'Its roastery brew bar is one of four Bristol entries on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/uk/news/the-44-greatest-coffee-shops-in-britain-have-been-crowned-for-2026-heres-the-full-list-and-time-outs-favourites-012126',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names Wogan Coffee (Bristol).',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bcsuk26-zero-to-one-widegate-street',
  'best-coffee-shops-uk@public-sources.internal.caffiends.app',
  'zero-to-one-widegate-street',
  null,
  '2026-01-21'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  7::smallint,
  5::smallint,
  4::smallint,
  'Included on the 2026 national top-44 list.

Paraphrased from Best Coffee Shops UK (World''s 100 Best Coffee Shops) (Industry award list, Jan 2026).',
  'best-coffee-shops-uk',
  'Best Coffee Shops UK (World''s 100 Best Coffee Shops)',
  'https://www.timeout.com/london/news/11-london-coffee-shops-have-been-named-the-best-in-the-uk-for-2026-including-catalyst-prufrock-carbon-kopi-and-more-012026',
  'Time Out (Jan 2026) report of the Best Coffee Shops UK 2026 list of 44 shops names ZeroToOne.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'bhampost-old-crown',
  'birmingham-post@public-sources.internal.caffiends.app',
  'old-crown-coffee-club',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of six great Birmingham coffee stops.

Paraphrased from Birmingham Post (Newspaper, Jan 2014).',
  'birmingham-post',
  'Birmingham Post',
  'https://www.birminghampost.co.uk/business/six-great-places-coffee-birmingham-6940367',
  'Named among six great places for coffee in Birmingham, recommended for business meetings.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bhampost-six-eight-kafe',
  'birmingham-post@public-sources.internal.caffiends.app',
  'six-eight-kafe-millennium-point',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A go-to UK independent with a reputation for high-quality coffee.

Paraphrased from Birmingham Post (Newspaper, Jan 2014).',
  'birmingham-post',
  'Birmingham Post',
  'https://www.birminghampost.co.uk/business/six-great-places-coffee-birmingham-6940367',
  '''Six great places for coffee in Birmingham'': 6/8 Kafé is one of the go-to independent coffee shops in the UK, with a reputation for high-quality coffee (branch not named in the excerpt).',
  null,
  'inferred',
  0.843,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.717,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bii-output-espresso',
  'best-in-ireland@public-sources.internal.caffiends.app',
  'output-espresso-belfast',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A Lisburn Road favourite for carefully made espresso drinks.

Paraphrased from Best in Ireland (Website, Jan 2024).',
  'best-in-ireland',
  'Best in Ireland',
  'https://www.bestinireland.com/the-best-cafes-lisburn-road/',
  'Best cafés on the Lisburn Road: a popular local favourite with carefully crafted espresso drinks and an artisanal approach to coffee.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bm-bould-brothers',
  'barista-magazine@public-sources.internal.caffiends.app',
  'bould-brothers-round-church-street',
  'bould-brothers-coffee-cambridge',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of Cambridge''s standout cafés, pouring its own roasts and European guests.

Paraphrased from Barista Magazine (Trade magazine, Jan 2019).',
  'barista-magazine',
  'Barista Magazine',
  'https://www.baristamagazine.com/5-cool-cafes-in-cambridge/',
  'Five cool cafés in Cambridge: opened by two brothers to bring fantastic coffee to the city; own roasts plus European guest roasters.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'bp-sweven',
  'bristol-post@public-sources.internal.caffiends.app',
  'sweven-north-street',
  'sweven-bristol',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Hailed on opening as possibly the best coffee anywhere in Bristol.

Paraphrased from Bristol Post (Newspaper, Jan 2024).',
  'bristol-post',
  'Bristol Post',
  'https://www.inkl.com/news/the-new-north-street-cafe-serving-possibly-the-best-coffee-anywhere-in-bristol',
  'Headline and article: the new North Street café serving possibly the best coffee anywhere in Bristol.',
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
  'cherwell-society-cafe-2018',
  'cherwell@public-sources.internal.caffiends.app',
  'society-cafe-oxford',
  null,
  '2018-05-26'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Good coffee, welcoming service and a thoughtfully designed room.

Paraphrased from Cherwell (Student newspaper, May 2018).',
  'cherwell',
  'Cherwell',
  'https://cherwell.org/2018/05/26/cafe-circuit-the-society-cafe/',
  'Café Circuit column: welcoming service and good coffee, a thoughtfully designed interior and reading material.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'civ-papercup',
  'civilian-glasgow@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Plenty to like, including a shelf of Workshop and Square Mile beans beside the house blends.

Paraphrased from Civilian (Magazine, Jan 2019).',
  'civilian-glasgow',
  'Civilian',
  'https://civilianglobal.com/food-and-drink/what-we-like-about-papercup-coffee-company-glasgow/',
  'Feature ''What we like about Papercup Coffee Company, Glasgow'': sells beans from Workshop and Square Mile alongside its own blends.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'claphamnub-lane-eight',
  'clapham-nub-news@public-sources.internal.caffiends.app',
  'lane-eight-clapham',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A welcoming neighbourhood coffee spot; bring your own cup if staying.

Paraphrased from Clapham Nub News (Local news site, Jan 2023).',
  'clapham-nub-news',
  'Clapham Nub News',
  'https://clapham.nub.news/n/clapham-caffeine-chronicles-lane-eight-at-6-the-pavement',
  '''Clapham Caffeine Chronicles: Lane Eight at 6 The Pavement'': a welcoming neighbourhood coffee spot styled like the East Dulwich original; no ceramic cups on the writer''s visit, so bring a reusable one.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'cn-hot-numbers',
  'cambridge-network@public-sources.internal.caffiends.app',
  'hot-numbers-gwydir-street',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named Cambridge''s top coffee shop.

Paraphrased from Cambridge Network (Business news, Jan 2016).',
  'cambridge-network',
  'Cambridge Network',
  'https://www.cambridgenetwork.co.uk/index.php/news/hot-numbers-steams-first-place-citys-top-coffee-shop',
  'Headline: ''Hot Numbers steams into first place as city''s top coffee shop''.',
  null,
  'inferred',
  0.813,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.691,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'conf-ancoats-coffee',
  'confidentials@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Scored 16 out of 20. The mill courtyard terrace is a highlight.

Paraphrased from Confidentials (Magazine, Jan 2016).',
  'confidentials',
  'Confidentials',
  'https://confidentials.com/manchester/review-ancoats-coffee-company',
  'Review scored 16/20; praises the Sedgewick Mill courtyard that hosts its terrace.',
  '16/20',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'confidentials-fika-north',
  'confidentials@public-sources.internal.caffiends.app',
  'fika-north-headingley',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Great coffee and cakes with a Scandinavian accent in Headingley.

Paraphrased from Confidentials (Magazine, Jan 2019).',
  'confidentials',
  'Confidentials',
  'https://confidentials.com/leeds/fika-north-what-to-expect-from-headingleys-newest-scandinavian-café',
  'Opening feature on Headingley''s newest Scandinavian café, headlined ''Great coffee, cakes, beers and Yorkshire spirit''.',
  null,
  'inferred',
  0.843,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.717,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'coolplaces-shoreditch-grind',
  'cool-places@public-sources.internal.caffiends.app',
  'shoreditch-grind',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Fine Aussie-style coffee and good pastries by Old Street roundabout.

Paraphrased from Cool Places (Website, Jan 2015).',
  'cool-places',
  'Cool Places',
  'https://coolplaces.co.uk/places/uk/england/london/hoxton/2926-shoreditch-grind',
  'Listing: Aussie-run, turning out fine coffee as only Australians can, with good pastries and sandwiches in a round brick building by Old Street tube.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'counteract-old-crown',
  'counteract@public-sources.internal.caffiends.app',
  'old-crown-coffee-club',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A characterful alternative to the usual coffee shop.

Paraphrased from Counteract (Magazine, Jan 2019).',
  'counteract',
  'Counteract',
  'https://counteract.co/features/14-of-the-best-places-to-grab-a-coffee-in-birmingham',
  'Included in 14 of the best places to grab a coffee in Birmingham, pitched as the pick for people who dislike typical coffee shops.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'counteract-yorks',
  'counteract@public-sources.internal.caffiends.app',
  'yorks-stephenson-street',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'No Birmingham coffee list is complete without Yorks.

Paraphrased from Counteract (Magazine, Jan 2019).',
  'counteract',
  'Counteract',
  'https://counteract.co/features/14-of-the-best-places-to-grab-a-coffee-in-birmingham',
  '''14 of the best places to grab a coffee in Birmingham'': no Brummie coffee list would be right without Yorks (branch not named in the excerpt).',
  null,
  'inferred',
  0.813,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.691,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'creativetourist-92-degrees',
  'creative-tourist@public-sources.internal.caffiends.app',
  '92-degrees-hardman-street',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Liverpool''s original roastery café, still roasting its own on site.

Paraphrased from Creative Tourist (City guide, Jan 2018).',
  'creative-tourist',
  'Creative Tourist',
  'https://www.creativetourist.com/venue/92-degrees-coffee/',
  'Venue guide entry: Liverpool''s first combined micro-roastery and coffee shop, roasting on site and serving its own coffee with artisan sandwiches to a mix of university staff and local bartenders.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'creativetourist-ezra-gil',
  'creative-tourist@public-sources.internal.caffiends.app',
  'ezra-gil-hilton-street',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of Manchester''s favourite caffeine stops, with great coffee.

Paraphrased from Creative Tourist (City guide, Jan 2020).',
  'creative-tourist',
  'Creative Tourist',
  'https://www.creativetourist.com/venue/ezra-gil/',
  'Listed as one of the guide''s favourite caffeine stops in Manchester: a spacious, stripped-back room with great coffee, freshly cooked food and a counter of cakes.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'creativetourist-foundation',
  'creative-tourist@public-sources.internal.caffiends.app',
  'foundation-lever-street',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Carefully made brews in a big, design-led Northern Quarter space.

Paraphrased from Creative Tourist (City guide, Jan 2018).',
  'creative-tourist',
  'Creative Tourist',
  'https://www.creativetourist.com/?p=11744',
  'Venue guide entry: an echoey, spacious Northern Quarter coffee house with designer furniture, a meeting room on wheels and carefully made brews.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ct-bold-street-coffee',
  'creative-tourist@public-sources.internal.caffiends.app',
  'bold-street-coffee-liverpool',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Widely praised, with plaudits from national press and the Liverpool Food & Drink Awards.

Paraphrased from Creative Tourist (City guide, Jan 2020).',
  'creative-tourist',
  'Creative Tourist',
  'https://www.creativetourist.com/venue/bold-street-coffee',
  'Listing: has won plaudits from the likes of The Independent and the Liverpool Food & Drink Awards.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ct-idle-hands',
  'creative-tourist@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  5::smallint,
  'Still fantastic after the move, bigger and better than before, with sweet pies baked daily.

Paraphrased from Creative Tourist (City guide, Jan 2023).',
  'creative-tourist',
  'Creative Tourist',
  'https://www.creativetourist.com/venue/idle-hands',
  'Listing: still fantastic, ''bigger and better than ever before''; daily freshly baked sweet pies and cakes.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ct-tamper-sellers-wheel',
  'creative-tourist@public-sources.internal.caffiends.app',
  'tamper-sellers-wheel',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  5::smallint,
  2::smallint,
  'Great coffee and good food; let down by a chilly, uncomfortable room.

Paraphrased from Creative Tourist (City guide, Jan 2018).',
  'creative-tourist',
  'Creative Tourist',
  'https://creativetourist.com/venue/sellers-wheel',
  'Review: ''all the right ingredients – great coffee, good food''; ''where Sellers Wheel falls down is in its setting'' - the reviewer felt cold in the space.',
  null,
  'inferred',
  0.923,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.785,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'culturetrip-faculty',
  'culture-trip@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Hidden, no-frills coffee emporium near New Street.

Paraphrased from Culture Trip (Travel website, Jan 2018).',
  'culture-trip',
  'Culture Trip',
  'https://theculturetrip.com/europe/united-kingdom/articles/the-best-cafes-and-coffee-shops-in-birmingham-uk',
  'Listed among the best cafés in Birmingham: a hidden coffee emporium in Piccadilly Arcade, no-frills tea and coffee in a chilled setting near New Street.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'culturetrip-kaffe-o',
  'culture-trip@public-sources.internal.caffiends.app',
  'kaffe-o-belfast',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of Belfast''s ten best, built on a Danish-style blend from Copenhagen.

Paraphrased from Culture Trip (Travel website, Jan 2020).',
  'culture-trip',
  'Culture Trip',
  'https://theculturetrip.com/europe/united-kingdom/belfast/articles/the-10-best-coffee-shops-cafes-in-belfast',
  'The 10 best coffee shops and cafés in Belfast: Kaffe O, opened 2014, credits its success to a Danish-style blend imported from Copenhagen (branch not pinned in the excerpt).',
  null,
  'inferred',
  0.721,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.613,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'culturetrip-old-crown',
  'culture-trip@public-sources.internal.caffiends.app',
  'old-crown-coffee-club',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A quirky little coffee hut beside Birmingham''s oldest pub.

Paraphrased from Culture Trip (Travel website, Jan 2018).',
  'culture-trip',
  'Culture Trip',
  'https://theculturetrip.com/europe/united-kingdom/articles/the-best-cafes-and-coffee-shops-in-birmingham-uk',
  'Listed among the best cafés and coffee shops in Birmingham: a small cottage-style hut beside the city''s oldest pub serving teas, coffees and deli food.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'cv-climpson',
  'the-coffee-vine@public-sources.internal.caffiends.app',
  'climpsons-broadway',
  'climpson-and-sons-broadway-market',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A cosy Broadway Market fixture whose team serves some of the finest coffee around.

Paraphrased from The Coffee Vine (Blog, Jan 2020).',
  'the-coffee-vine',
  'The Coffee Vine',
  'https://thecoffeevine.com/reviews/cafes/unitedkingdom/london/climpson-sons-cafe-london-uk/',
  'Index excerpt (seen in a later search): a cosy spot where the team serves some of the world''s finest coffees.',
  null,
  'inferred',
  0.786,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.668,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dailyinfo-missing-bean',
  'daily-info@public-sources.internal.caffiends.app',
  'missing-bean-turl-street',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'The best coffee in Oxford, if busy and without a toilet.

Paraphrased from Daily Info (Website, Jan 2020).',
  'daily-info',
  'Daily Info',
  'https://dailyinfo.co.uk/places/t30-p1532',
  'Listing review: the best coffee in Oxford; busy and popular with students; notes the Magdalen Road roastery has its own café; only complaint is no toilet.',
  null,
  'inferred',
  0.833,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.708,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'delicious-allpress-shoreditch',
  'delicious-magazine@public-sources.internal.caffiends.app',
  'allpress-shoreditch',
  'allpress-espresso-shoreditch',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Delicious''s pick for the best coffee in east London.

Paraphrased from delicious. magazine (Magazine, Jan 2020).',
  'delicious-magazine',
  'delicious. magazine',
  'https://www.deliciousmagazine.co.uk/?p=25710',
  'London''s best coffee shops, by area: Allpress in Shoreditch is the east London pick.',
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
  'delicious-browns-of-brockley',
  'delicious-magazine@public-sources.internal.caffiends.app',
  'browns-of-brockley',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best: top-quality filter and espresso in Brockley since 2009.

Paraphrased from delicious. magazine (Magazine, Jan 2020).',
  'delicious-magazine',
  'delicious. magazine',
  'https://www.deliciousmagazine.co.uk/the-capitals-top-coffee-haunts/',
  'London''s best coffee shops: Browns of Brockley has supplied south-east London with top-quality filter and espresso since 2009.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'delicious-caravan-kings-cross',
  'delicious-magazine@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s top coffee haunts for the north of the city.

Paraphrased from delicious. magazine (Magazine, Jan 2020).',
  'delicious-magazine',
  'delicious. magazine',
  'https://www.deliciousmagazine.co.uk/the-capitals-top-coffee-haunts/',
  'The capital''s top coffee haunts: Caravan, King''s Cross, listed for north London.',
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
  'delicious-ozone-shoreditch',
  'delicious-magazine@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Award-winning brews alongside hearty breakfasts, among London''s best coffee.

Paraphrased from delicious. magazine (Magazine, Jan 2019).',
  'delicious-magazine',
  'delicious. magazine',
  'https://deliciousmagazine.co.uk/?p=32240',
  'Where to get the best coffee in London: Ozone Coffee Roasters, Shoreditch; big breakfasts paired with award-winning brews.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dishcult-output-espresso',
  'dishcult@public-sources.internal.caffiends.app',
  'output-espresso-belfast',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of Belfast''s coffee picks, with a strong brunch menu alongside.

Paraphrased from Dishcult (Website, Jan 2023).',
  'dishcult',
  'Dishcult',
  'https://dishcult.com/articles/belfasts-best-coffee-shops',
  '''Where to go for coffee in Belfast'': Output Espresso is included, its coffee paired with fantastic brunch options, from pancakes to breakfast baps and vegan dishes.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-brighton-2024-bond-st',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'bond-st-coffee-brighton',
  null,
  '2024-03-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Great-tasting coffee and super-friendly staff in North Laine.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2024).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2024/03/brighton-hove-specialty-coffee-guide-map.html',
  'Brighton and Hove specialty coffee guide: long on the writer''s to-visit list and immediately wished they''d come sooner; the coffees all tasted great and staff were super-friendly.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-brighton-2024-coffee-at-33',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'coffee-at-33-brighton',
  null,
  '2024-03-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A favourite in a specialty blogger''s Brighton guide.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2024).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2024/03/brighton-hove-specialty-coffee-guide-map.html',
  'Brighton and Hove specialty coffee guide (16 shops, updated 2026): Coffee at 33 marked as one of the writer''s favourites, handy for the station.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-bristol-2022-full-court-press',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2022-04-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A must-visit in a specialty blogger''s Bristol guide.

Paraphrased from Double Skinny Macchiato (Blog, Apr 2022).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2022/04/bristol-specialty-coffee-shop-guide-map.html',
  'Bristol specialty coffee guide (15 shops): Full Court Press on Broad Street flagged as a must-visit.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-calico-2025',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'calico-waterloo',
  null,
  '2025-04-01'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A welcome newer arrival on the London specialty scene, with a deep retail shelf of guest roasters to take home.

Paraphrased from Double Skinny Macchiato (Blog, Apr 2025).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2025/04/calico-coffee-london-waterloo.html',
  'Excerpt: one of the newer additions to London''s specialty coffee scene; sells a wide range of retail bags including guest roasters.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-carbon-kopi-2021',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'carbon-kopi-barons-court',
  null,
  '2021-06-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  9::smallint,
  4::smallint,
  5::smallint,
  'The neighbourhood coffee shop every neighbourhood should have.

Paraphrased from Double Skinny Macchiato (Blog, Jun 2021).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2021/06/carbon-kopi-hammersmith.html',
  'Excerpt: the kind of neighbourhood coffee shop all neighbourhoods need.',
  null,
  'inferred',
  0.816,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.694,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-catalyst-2017',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A welcome addition to the area at opening, with a carefully made V60.

Paraphrased from Double Skinny Macchiato (Blog, Jan 2017).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2017/01/catalyst-cafe-coffee-roasters-grays-inn-road-london-review.html',
  'Review: a welcome addition to the neighbourhood; the V60 filter was well prepared.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-dark-arts-homerton-2019',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'dark-arts-coffee-hackney',
  null,
  '2019-02-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A recommended roastery café from a specialty coffee blogger.

Paraphrased from Double Skinny Macchiato (Blog, Feb 2019).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2019/02/I-will-kill-again-dark-arts-coffee-roastery-cafe-homerton-hackney.html',
  'Blog review of the Homerton roastery café, written up as a recommended specialty stop in the blog''s London coverage.',
  null,
  'inferred',
  0.816,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.694,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-edinburgh-2021-milkman',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'milkman-cockburn-street',
  null,
  '2021-09-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked for a specialty blogger''s Edinburgh coffee guide.

Paraphrased from Double Skinny Macchiato (Blog, Sep 2021).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2021/09/edinburgh-specialty-coffee-shop-guide-map.html',
  'One of 11 coffee shops picked for the blog''s Edinburgh specialty coffee guide after a four-day visit; The Milkman is listed for the Old Town.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-espresso-library-2017',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'espresso-library-cambridge',
  null,
  '2017-04-01'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A wide filter menu (V60, Chemex, Aeropress) alongside Coffee Officina espresso.

Paraphrased from Double Skinny Macchiato (Blog, Apr 2017).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2017/04/espresso-library-east-road-cambridge-coffee-review.html',
  'Review: V60, Chemex and Aeropress filter alongside espresso; espresso roasted by The Coffee Officina.',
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
  'dsm-glasgow-2023-papercup',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2023-08-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked for a specialty blogger''s Glasgow coffee guide.

Paraphrased from Double Skinny Macchiato (Blog, Aug 2023).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2023/08/glasgow-specialty-coffee-shop-guide-map.html',
  'One of eight specialty coffee spots in the blog''s Glasgow guide (updated 2026), listed for the West End.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-kings-cross-2026-caravan',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2026-09-17'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Excellent coffee, pour-over or espresso, by the Granary Square fountains.

Paraphrased from Double Skinny Macchiato (Blog, Sep 2026).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2026/09/kings-cross-specialty-coffee-guide.html',
  'King''s Cross specialty coffee guide: open in Granary Square since 2012, the coffee is excellent whether pour-over or espresso; best seats are outside by the fountains on sunny days.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-london-guide-attendant',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Picked for a specialty blogger''s London coffee guide.

Paraphrased from Double Skinny Macchiato (Blog, Jan 2026).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2017/09/top-100-best-london-speciality-coffee-shops-guide-map.html',
  'Included in the blog''s best London specialty coffee shops guide (updated 2026), listed at 27a Foley Street, Fitzrovia.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-london-guide-lantana',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'lantana-cafe-fitzrovia',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Picked for a specialty blogger''s London coffee guide.

Paraphrased from Double Skinny Macchiato (Blog, Jan 2026).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2017/09/top-100-best-london-speciality-coffee-shops-guide-map.html',
  'Included in the blog''s best London specialty coffee shops guide (updated 2026), which lists the Fitzrovia branch on Charlotte Place.',
  null,
  'inferred',
  0.846,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.719,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-missing-bean-2012',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'missing-bean-turl-street',
  null,
  '2012-06-01'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Welcomed as the proper espresso bar Oxford had been missing.

Paraphrased from Double Skinny Macchiato (Blog, Jun 2012).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2012/06/oxford-caffeine-chronicles-missing-bean.html',
  'Post titled ''Oxford finally gets an espresso bar!'' on the Turl Street café.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-moonstruck-2024',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'moonstruck-stockwell',
  null,
  '2024-04-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Impeccably brewed coffee in a pleasant space; an excellent addition to Stockwell.

Paraphrased from Double Skinny Macchiato (Blog, Apr 2024).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2024/04/moonstruck-cafe-stockwell.html',
  'Excerpt: praises the coffee and the space; drinks impeccably brewed by the baristas; an excellent addition to the neighbourhood.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-nagare-2023',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'nagare-spitalfields',
  null,
  '2023-02-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Cosy, minimal and calm despite the market outside, with coffee as impeccable as the original shop. Very few tables.

Paraphrased from Double Skinny Macchiato (Blog, Feb 2023).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2023/02/nagare-coffee-spitalfields-london.html',
  'Index excerpts for this post: cosy minimalism; coffee ''just as impeccable'' as at the original Nagare; lemon polenta cake; very small inside with only a few tables.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  'Excerpt attribution comes from the search index''s summary of this URL.'
);
select public._public_import_review(
  'dsm-nola-2020',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'nola-peckham',
  null,
  '2020-11-23'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  7::smallint,
  4::smallint,
  3::smallint,
  'A bright V60 with blackcurrant and citrus, on Bailies beans.

Paraphrased from Double Skinny Macchiato (Blog, Nov 2020).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2020/11/NOLA-coffee-peckham.html',
  'Post: V60 filter with blackcurrant and citrus notes; Bailies beans.',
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
  'dsm-nostos-2021',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'nostos-battersea',
  null,
  '2021-07-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'The reviewer''s favourite London coffee opening of 2021, welcoming from the first visit.

Paraphrased from Double Skinny Macchiato (Blog, Jul 2021).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2021/07/nostos-coffee-battersea.html',
  'Post: the blogger''s favourite London coffee opening of 2021; felt at home from the first visit.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-origin-charlotte-road-2016',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'origin-charlotte-street',
  'origin-coffee-shoreditch',
  '2016-03-31'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  8::smallint,
  5::smallint,
  4::smallint,
  'A lovely brew, fuller-bodied than expected.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2016).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2016/03/origin-coffee-shoreditch-review.html',
  'Review: the coffee a lovely brew, ''with far more body than I was expecting''.',
  null,
  'inferred',
  0.793,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.674,
  '2026-12-19'::date,
  'Review is of Origin''s Charlotte Road (EC2A) café; the seed venue lists Charlotte Street (W1T).'
);
select public._public_import_review(
  'dsm-oxford-2025-new-ground',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'new-ground-coffee-oxford',
  null,
  '2025-06-01'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Recommended among Oxford''s best coffee stops.

Paraphrased from Double Skinny Macchiato (Blog, Jun 2025).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2025/06/oxford-weekend-city-guide-itinerary-food-drink.html',
  'Oxford weekend guide: New Ground named among the writer''s recommended coffee stops alongside Missing Bean and Society Café.',
  null,
  'inferred',
  0.741,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.63,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-profile-2025',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'profile-highbury',
  null,
  '2025-02-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Exceptional coffee from a tightly curated line-up of UK and European roasters (La Cabra, Standout, Plot), served by welcoming, knowledgeable baristas in a calm room.

Paraphrased from Double Skinny Macchiato (Blog, Feb 2025).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2025/02/profile-coffee-shop-highbury-london.html',
  'Excerpt: baristas welcoming and knowledgeable, coffee exceptional, space calming; an extremely well-curated selection from UK and EU roasters such as La Cabra, Standout and Plot.',
  null,
  'inferred',
  0.943,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.802,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-saint-espresso-angel-2014',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'saint-espresso-angel',
  null,
  '2014-10-01'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Pleasantly busy, with baristas who still make time to talk coffee kit.

Paraphrased from Double Skinny Macchiato (Blog, Oct 2014).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2014/10/saint-espresso-angel-islington-review.html',
  'Review: pleasantly bustling inside, though the baristas still made time to talk about the merits of hand-grinders.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-saint-nine-2020',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'saint-nine-southwark',
  null,
  '2020-09-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Consistently excellent coffee in a small, beautifully designed café.

Paraphrased from Double Skinny Macchiato (Blog, Sep 2020).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2020/09/saint-nine-specialty-coffee-shop-southwark.html',
  'Blog review praising the coffee and staff in a pared-back, curved matte-black café; the blog''s 2025 Borough and Bankside guide still calls the coffee consistently excellent and the shop one of the writer''s London favourites.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-scenery-2025',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'scenery-southwark',
  null,
  '2025-03-01'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Spacious roastery café with a good choice of coffees, and a delicious cup.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2025).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2025/03/scenery-coffee-roastery-london.html',
  'Excerpt: a spacious café with a good selection of coffees; the coffee was delicious.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-society-cafe-oxford-2016',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'society-cafe-oxford',
  null,
  '2016-07-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  5::smallint,
  4::smallint,
  'A long-standing favourite for coffee in central Oxford.

Paraphrased from Double Skinny Macchiato (Blog, Jul 2016).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2016/07/society-cafe-oxford-specaility-coffee-review.html',
  'Blog review of the St Michael''s Street café; the blog''s regularly updated Oxford guide marks it as a favourite and its 2025 Oxford itinerary still recommends it for coffee in the centre.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'dsm-special-guests-2025',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2025-03-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  9::smallint,
  5::smallint,
  4::smallint,
  'A beautifully designed room with an exceptional coffee range: around a dozen single-origin filters and several espressos, including a low-caffeine option. Staff stay knowledgeable and friendly under pressure.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2025).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2025/03/special-guests-coffee-marylebone-london.html',
  'Excerpt: a beautifully designed café with an exceptional range of coffees; staff knowledgeable and friendly even when busy; feature menu of 12 single-origin filters plus several espressos including a low-caffeine option.',
  null,
  'inferred',
  0.943,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.802,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'dsm-workshop-belgravia-2026',
  'double-skinny-macchiato@public-sources.internal.caffiends.app',
  'workshop-coffee-belgravia',
  null,
  '2026-03-01'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  8::smallint,
  4::smallint,
  5::smallint,
  'Workshop''s new Belgravia café is worth the trip for coffee or brunch.

Paraphrased from Double Skinny Macchiato (Blog, Mar 2026).',
  'double-skinny-macchiato',
  'Double Skinny Macchiato',
  'https://www.doubleskinnymacchiato.com/2026/03/workshop-coffee-cafe-training-academy-belgravia.html',
  'Blog review (Mar 2026): new café and training academy over the ground and lower-ground floors of a red-brick mansion near Victoria; worth the trip for coffee or brunch.',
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
  'e100-2026-rosslyn',
  'worlds-100-best@public-sources.internal.caffiends.app',
  'rosslyn-coffee-london-wall',
  null,
  '2026-06-30'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Named England''s best coffee shop in Europe''s 100 Best Coffee Shops 2026.

Paraphrased from World''s 100 Best Coffee Shops (Industry award list, Jun 2026).',
  'worlds-100-best',
  'World''s 100 Best Coffee Shops',
  'https://www.timeout.com/london/news/europes-best-coffee-shop-london-rosslyn-063026',
  'Time Out (Jun 2026): Rosslyn, a City of London coffee chain, named England''s top coffee shop in Europe''s 100 Best Coffee Shops; branch not named in the excerpt.',
  null,
  'inferred',
  0.751,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.638,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'ect-ancoats-coffee-co',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among Manchester''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/ancoatscoffeeco-manchester/',
  'Café listing in the Manchester specialty coffee guide (Royal Mill, Redhill Street).',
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
  'ect-attendant-fitzrovia',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/london/',
  'Attendant (Fitzrovia) is listed in the London specialty coffee guide.',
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
  'ect-awards-2024-ottoman',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'ottoman-coffeehouse-glasgow',
  null,
  '2024-12-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named among the UK''s top cafés in the 2024 European Coffee Trip Awards.

Paraphrased from European Coffee Trip (Website, Dec 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/awards2024-results/',
  'European Coffee Trip Awards 2024 results: Ottoman Coffeehouse named among the top UK cafés.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'ect-awards-2025-lowdown',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A top-ten UK specialty café in the 2025 ECT Awards.

Paraphrased from European Coffee Trip (Website, Jan 2025).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/awards2025-results/',
  'ECT Awards 2025 results: Lowdown in Edinburgh named among the top ten specialty cafés in the UK.',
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
  'ect-batch-baby',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'batch-baby-de-beauvoir',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in London; filter-led.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=33898',
  'Guide listing for Batch Baby among recommended London specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-best-edinburgh-artisan-roast',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A pioneer of Scottish specialty coffee, still worth the visit.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/best-coffee-in-edinburgh/',
  'Best coffee in Edinburgh feature: the Broughton Street original is credited as one of the pioneers of specialty coffee in Scotland, with its tongue-in-cheek sign about JK Rowling never writing there.',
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
  'ect-bold-street-liverpool',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'bold-street-coffee-liverpool',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among Liverpool''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/liverpool/',
  'Bold Street Coffee is listed in the Liverpool specialty coffee guide.',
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
  'ect-bold-street-manchester',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'bold-street-coffee-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among Manchester''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/boldstreetcoffee-manchester/',
  'Café listing for the Cross Street branch in the Manchester specialty coffee guide.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-bond-st-coffee',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'bond-st-coffee-brighton',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among Brighton''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/Bondstcoffee-brighton/',
  'Café listing at 15 Bond Street in the Brighton specialty coffee guide.',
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
  'ect-bould-brothers',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'bould-brothers-round-church-street',
  'bould-brothers-coffee-cambridge',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Cambridge.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=18782',
  'Guide listing for Bould Brothers among recommended Cambridge specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-browns-of-brockley',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'browns-of-brockley',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in London.

Paraphrased from European Coffee Trip (Website, Jan 2018).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=14545',
  'Guide listing for Browns of Brockley among recommended London specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-calico-waterloo',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'calico-waterloo',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/calico-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-carbon-kopi-barons-court',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'carbon-kopi-barons-court',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/carbonkopi-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-catalyst-grays-inn-road',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/catalyst-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-coffee-at-33',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'coffee-at-33-brighton',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Brighton''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/coffeeat33-brighton/',
  'Café listing in the Brighton specialty coffee guide (one of 15 featured cafés).',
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
  'ect-coffee-obsessive',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'the-coffee-obsessive-leicester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/thecoffeeobsessive-leicaster/',
  'Café listing in the guide''s specialty coffee directory.',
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
  'ect-colonna-smalls',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'colonna-smalls-bath',
  'colonna-and-smalls-bath',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés, with Colonna''s own roasts.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/colonnaandsmalls-Bath/',
  'Guide listing for the Bath café among recommended specialty cafés.',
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
  'ect-crosby-lark-lane',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'crosby-coffee-lark-lane',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Liverpool.

Paraphrased from European Coffee Trip (Website, Jan 2022).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/crosbycoffee-larklane-liverpool/',
  'Guide listing for the Lark Lane café among recommended specialty cafés.',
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
  'ect-dareshack',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'dareshack-wine-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in central Bristol.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=32148',
  'Guide listing for Dareshack among recommended specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-dark-arts-hackney',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'dark-arts-coffee-hackney',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/DarkArtsCoffee-London',
  'Café listing in the London specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-esters-stoke-newington',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'esters-stoke-newington',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/esters-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-faculty',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Birmingham.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=22289',
  'Guide listing for Faculty among recommended Birmingham specialty cafés.',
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
  'ect-federal',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'federal-nicholas-croft',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Manchester.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=18825',
  'Guide listing for Federal among recommended Manchester specialty cafés.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-fika-north-headingley',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'fika-north-headingley',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Leeds''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/fikanorthcoffee-leeds/',
  'Café listing in the Leeds specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-formative-butler-place',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'formative-st-james',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Picked among London''s top specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/formativecoffee-london/',
  'Café listing at 4 Butler Place in the London specialty coffee guide; the guide''s London page also picks it among its top cafés.',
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
  'ect-full-court-press-bristol',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Bristol''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/fullcourtpress-bristol/',
  'Café listing in the Bristol specialty coffee guide.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"4 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-general-merchants-belfast',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'general-merchants-belfast',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Belfast''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/generalmerchants-belfast/',
  'Café listing in the Belfast specialty coffee guide.',
  null,
  'inferred',
  0.731,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.621,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-grapefruit-sale',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'grapefruit-sale',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  28000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Manchester''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/grapefruit-manchester/',
  'Café listing in the Manchester specialty coffee guide.',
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
  'ect-greytone',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'greytone-bristol',
  'greytone-coffee-bristol',
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  29000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/bristol/',
  'Greytone Coffee, Bristol listed in the site''s city specialty coffee guide.',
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
  'ect-hot-numbers-gwydir',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'hot-numbers-gwydir-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  30000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Cambridge''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/hotnumberscoffee-cambridge/',
  'Café listing at 192 Gwydir Street in the Cambridge specialty coffee guide.',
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
  'ect-idle-hands-manchester',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  31000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2022).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/idlehands-manchester/',
  'Guide listing for Idle Hands, Manchester among recommended specialty cafés.',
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
  'ect-just-between-friends',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  32000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Manchester.

Paraphrased from European Coffee Trip (Website, Jan 2022).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/justbetweenfriends-manchester/',
  'Guide listing among recommended specialty cafés.',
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
  'ect-kaffeine-eastcastle',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'kaffeine-eastcastle',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  33000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/kaffeine-eastcastle-london/',
  'Café listing for the Eastcastle Street branch in the London specialty coffee guide.',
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
  'ect-kaffeine-fitzrovia',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  34000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/kaffeine-london/',
  'Guide listing for Kaffeine, Great Titchfield Street among recommended specialty cafés.',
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
  'ect-kapow-thorntons',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'kapow-thorntons-arcade',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  35000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Leeds.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/kapowthorntonsarcade-leeds/',
  'Guide listing for the Thornton''s Arcade café among recommended specialty cafés.',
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
  'ect-kilnfolk-sheffield',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'kilnfolk-coffee-sheffield',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  36000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of a handful of Sheffield cafés in a curated specialty guide.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/kilnfolkcoffee-sheffield',
  'Café listing in the Sheffield specialty coffee guide, one of only a handful of Sheffield cafés it features.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-lagom',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'lagom-newcastle',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  37000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Newcastle''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/lagomcoffeebar-newcastle/',
  'Guide listing for Lagom Coffee Bar among recommended specialty cafés in Newcastle.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-late-belfast',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'late-belfast',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  38000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among Belfast''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/latecafe-belfast/',
  'Café listing in the Belfast specialty coffee guide; the listing gives an older Castlereagh Road address.',
  null,
  'inferred',
  0.731,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.621,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-laynes-espresso-leeds',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  39000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/laynesespresso-leeds/',
  'Guide listing for Laynes, Leeds among recommended specialty cafés.',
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
  'ect-le-specialty-york',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'le-specialty-york',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  40000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Listed among York''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/lespecialty-york/',
  'Café listing in the York specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-little-victories-bristol',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'little-victories-bristol',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  41000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Bristol''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/littlevictories-bristol/',
  'Café listing in the Bristol specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-machina',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  42000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/edinburgh/',
  'Machina Coffee, Edinburgh listed in the site''s city specialty coffee guide.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-mec-cardiff',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'mec-coffee-cardiff',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  43000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Cardiff''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cardiff/',
  'Mec Coffee listed in the site''s Cardiff specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-milkman',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'milkman-cockburn-street',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  44000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/edinburgh/',
  'The Milkman, Edinburgh listed in the site''s city specialty coffee guide.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-minichains-watchhouse-bermondsey',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'watchhouse-bermondsey-street',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  78000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Picked out in a feature on London''s specialty mini-chains.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/speciality-coffee-chains-london/',
  '''The Rise of the Mini-chain Cafe Culture in London'' includes WatchHouse, naming its Bermondsey branch.',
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
  'ect-missing-bean',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'missing-bean-turl-street',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  45000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Listed among recommended specialty cafés in Oxford, roasting its own.

Paraphrased from European Coffee Trip (Website, Jan 2022).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=34963',
  'Guide listing for the Missing Bean among recommended Oxford specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-moonstruck-stockwell',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'moonstruck-stockwell',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  46000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/london/',
  'Moonstruck Cafe is listed in the London specialty coffee guide, which also ran a Barista Stories profile of one of its baristas.',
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
  'ect-nagare',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'nagare-spitalfields',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  47000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/london',
  'Nagare Coffee, London listed in the site''s city specialty coffee guide.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-neighbourhood-belfast',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'neighbourhood-cafe-belfast',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  48000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Belfast''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/neighbourhoodcafe-belfast/',
  'Café listing in the Belfast specialty coffee guide.',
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
  'ect-north-star-leeds-dock',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'north-star-leeds',
  'north-star-coffee-shop',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  49000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Leeds'' recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/northstarcoffeeshop-leeds/',
  'Café listing for the Leeds Dock shop (The Boulevard) in the Leeds specialty coffee guide.',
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
  'ect-origin-cornwall',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'origin-harbour-head-porthleven',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  50000,
  8::smallint,
  4::smallint,
  5::smallint,
  'Listed among recommended specialty cafés, at Origin''s Cornish home.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/origincoffee-cornwall/',
  'Guide listing for Origin''s Cornwall café among recommended specialty cafés; branch not confirmed in the excerpt.',
  null,
  'inferred',
  0.731,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.621,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-ozone-shoreditch',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  51000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2020).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/ozonecoffeeroasters-london/',
  'Café listing for Ozone''s Shoreditch roastery café in the London specialty coffee guide.',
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
  'ect-pink-lane-coffee-newcastle',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'pink-lane-coffee-newcastle',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  52000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Newcastle''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/pinklanecoffee-newcastleupontyne/',
  'Café listing in the Newcastle specialty coffee guide.',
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
  'ect-profile-highbury',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'profile-highbury',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  53000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/profilecoffee-london/',
  'Café listing at 1b Highbury Park in the London specialty coffee guide.',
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
  'ect-prufrock',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  54000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/london',
  'Prufrock Coffee, London listed in the site''s city specialty coffee guide.',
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
  'ect-qima-cafe',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'qima-cafe-warren-street',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  55000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in London.

Paraphrased from European Coffee Trip (Website, Jan 2023).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/qimacafe-london/',
  'Guide listing for Qima Cafe among recommended London specialty cafés.',
  null,
  'inferred',
  0.761,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.647,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-rhostio-cardiff',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'rhostio-speciality-coffee-cardiff',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  56000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Cardiff''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/rhostiospecialtycoffee-cardiff',
  'Café listing in the Cardiff specialty coffee guide.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-rosslyn-london-wall',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'rosslyn-coffee-london-wall',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  57000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/rosslyncoffee-londonwall-london/',
  'Café listing for Rosslyn''s London Wall branch in the London specialty coffee guide; weekday hours.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-rua',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'rua-holloway-road',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  58000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in London.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/ruacoffeebar-london/',
  'Guide listing for Rua among recommended London specialty cafés.',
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
  'ect-saint-espresso-angel',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'saint-espresso-angel',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  59000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/saintespresso-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-saint-nine-southwark',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'saint-nine-southwark',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  60000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/saintninecoffee-london/',
  'Café listing in the London specialty coffee guide.',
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
  'ect-scenery-southwark',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'scenery-southwark',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  61000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/scenery-london/',
  'Guide listing for Scenery, London among recommended specialty cafés.',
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
  'ect-sibling-roath',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'sibling-roath',
  'sibling-cardiff',
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  62000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Cardiff.

Paraphrased from European Coffee Trip (Website, Jan 2022).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=29526',
  'Guide listing for Sibling among recommended Cardiff specialty cafés.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-siop-shop-manchester',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  63000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Manchester''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/siopshop-manchester/',
  'Café listing in the Manchester specialty coffee guide (53 Tib Street).',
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
  'ect-small-street',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'small-street-bristol',
  null,
  '2026-01-01'::date,
  'pilgrimage'::public.review_bucket,
  64000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among the city''s best specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2026).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/bristol/',
  'Small Street Espresso, Bristol listed in the site''s city specialty coffee guide.',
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
  'ect-society-cafe-kingsmead',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'society-cafe-bath',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  65000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among Bath''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/societycafekingsmeadsquare-bath/',
  'Café listing for the Kingsmead Square branch in the Bath specialty coffee guide.',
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
  'ect-society-cafe-oxford',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'society-cafe-oxford',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  66000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Oxford.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=18175',
  'Guide listing for Society Café among recommended Oxford specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-special-guests-marylebone',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  67000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/specialguests-london/',
  'Guide listing for Special Guests, London among recommended specialty cafés.',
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
  'ect-specialty-cafetiere-hackney',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'specialty-cafetiere-hackney',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  68000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in the city guide.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/specialtycafetiere-london/',
  'Guide listing for Specialty Cafetière, London among recommended specialty cafés.',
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
  'ect-spring-espresso-fossgate',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'spring-espresso-fossgate',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  69000,
  7::smallint,
  4::smallint,
  4::smallint,
  'One of a handful of York cafés in a curated specialty guide.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/springespresso-york/',
  'Café listing at 45 Fossgate, one of only three cafés in the York specialty guide.',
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
  'ect-store-street-espresso',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  70000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among London''s recommended specialty cafés.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/london/',
  'Store Street Espresso is listed in the London specialty coffee guide.',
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
  'ect-strangers',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'strangers-pottergate',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  71000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Norwich.

Paraphrased from European Coffee Trip (Website, Jan 2019).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=17853',
  'Guide listing for Strangers among recommended Norwich specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-sweven',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'sweven-north-street',
  'sweven-bristol',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  72000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in Bristol.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/sweven/',
  'Guide listing for Sweven among recommended specialty cafés.',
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
  'ect-top10-laboratorio-espresso-glasgow',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'laboratorio-espresso-glasgow',
  null,
  '2018-06-01'::date,
  'pilgrimage'::public.review_bucket,
  73000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A compact espresso bar picked among Glasgow''s ten great cafés.

Paraphrased from European Coffee Trip (Website, Jun 2018).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/top-ten-cafes-of-glasgow/',
  '''Ten Great Cafes of Glasgow'': a compact city-centre espresso bar with more seats outside than in.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Guide is roughly eight years old; month approximate.'
);
select public._public_import_review(
  'ect-top10-papercup-glasgow',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2018-06-01'::date,
  'pilgrimage'::public.review_bucket,
  74000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A long-running independent roaster-café picked among Glasgow''s ten great cafés.

Paraphrased from European Coffee Trip (Website, Jun 2018).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/top-ten-cafes-of-glasgow/',
  '''Ten Great Cafes of Glasgow'': a long-running independent café known for its own roast.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Guide is roughly eight years old; month approximate.'
);
select public._public_import_review(
  'ect-waylands-yard-worcester',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'waylands-yard-worcester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  75000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed as a recommended specialty café in Worcester.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/waylandyard-foregate-worcester/',
  'Café listing for the Foregate Street original in the European Coffee Trip UK guide.',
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
  'ect-wogan',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'wogan-clement-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  76000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Listed among recommended specialty cafés, serving its own long-established roasts.

Paraphrased from European Coffee Trip (Website, Jan 2024).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/?p=33923',
  'Guide listing for Wogan Coffee''s brew bar among recommended specialty cafés.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ect-zero-to-one',
  'european-coffee-trip@public-sources.internal.caffiends.app',
  'zero-to-one-widegate-street',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  77000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Listed among recommended specialty cafés in London.

Paraphrased from European Coffee Trip (Website, Jan 2025).',
  'european-coffee-trip',
  'European Coffee Trip',
  'https://europeancoffeetrip.com/cafe/zerotoone-london/',
  'Guide listing for ZeroToOne among recommended London specialty cafés.',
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
  'er-artisan-roast-2025',
  'edinburgh-reporter@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2025-05-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  8::smallint,
  3::smallint,
  5::smallint,
  'An eccentric little pioneer that keeps old-Edinburgh café character alive, though the writer preferred the coffee at the Bruntsfield branch.

Paraphrased from The Edinburgh Reporter (Local news, May 2025).',
  'edinburgh-reporter',
  'The Edinburgh Reporter',
  'https://theedinburghreporter.co.uk/2025/05/capital-coffee-artisan-roasts-distinct-flavour/',
  'Capital Coffee column: one of the pioneers of specialty coffee in Edinburgh; the Broughton Street branch an ''eccentric little place'' that keeps the character of the city''s cafés alive; rates the Bruntsfield branch above Broughton Street for coffee.',
  null,
  'inferred',
  0.953,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.81,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'er-lowdown-2016',
  'edinburgh-reporter@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2016-07-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A recommended stop from soon after opening.

Paraphrased from The Edinburgh Reporter (Local news, Jul 2016).',
  'edinburgh-reporter',
  'The Edinburgh Reporter',
  'https://theedinburghreporter.co.uk/2016/07/the-edinburgh-reporter-recommends-cafe-lowdown/',
  'Headline: ''The Edinburgh Reporter recommends… Cafe Lowdown''.',
  null,
  'inferred',
  0.893,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.759,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'er-lowdown-2024',
  'edinburgh-reporter@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2024-10-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Consistently excellent, and regularly counted among Edinburgh''s best specialty coffee shops.

Paraphrased from The Edinburgh Reporter (Local news, Oct 2024).',
  'edinburgh-reporter',
  'The Edinburgh Reporter',
  'https://theedinburghreporter.co.uk/2024/10/lowdown-coffee-consistently-excellent',
  'Headline: ''Lowdown Coffee – consistently excellent''; regularly mentioned as one of Edinburgh''s best specialty coffee places.',
  null,
  'inferred',
  0.945,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.803,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'fe-birch-portree',
  'foodie-explorers@public-sources.internal.caffiends.app',
  'birch-portree',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A haven for coffee lovers on Skye.

Paraphrased from Foodie Explorers (Blog, Jan 2023).',
  'foodie-explorers',
  'Foodie Explorers',
  'https://foodieexplorers.co.uk/?p=121769',
  'Post title: ''A haven for coffee lovers in Portree on the Isle of Skye''.',
  null,
  'inferred',
  0.843,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.717,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'foreveredinburgh-lowdown',
  'forever-edinburgh@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Excellent Koppi coffee in calm, minimalist surroundings.

Paraphrased from Forever Edinburgh (edinburgh.org, Jan 2025).',
  'forever-edinburgh',
  'Forever Edinburgh',
  'https://edinburgh.org/food-and-drink/cafes-and-coffee-shops/',
  'Cafés and coffee shops guide: minimalist George Street café, ideal for switching off with one of its excellent coffees made with beans from Swedish roaster Koppi.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'fwf-board-allpress-dalston',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'allpress-dalston',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #6 on his FWF Top 10 London board with 8.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 6, Allpress (Dalston), 8.6/10.',
  '8.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-allpress-manchester-noma',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'allpress-manchester-noma',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  51000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #6 on his FWF Top 10 Manchester board with 8.2/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 6, Allpress (Central), 8.2/10.',
  '8.2/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-ancoats-coffee-co',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  66000,
  7::smallint,
  3::smallint,
  3::smallint,
  'Ranked #10 on his FWF Top 10 Manchester board with 7.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 10, Ancoats Coffee (Ancoats), 7.4/10.',
  '7.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-arabica-broadway-market',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'arabica-broadway-market',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  43000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 London board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 9, Arabica (Broadway Market), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-arabica-spitalfields',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'arabica-spitalfields',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top 10 London board with 9/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 3, Arabica (Spitalfields Market), 9/10.',
  '9/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-artista-perfetto-ancoats',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'artista-perfetto-ancoats',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #1 on his FWF Top 10 Manchester board with 9.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 1, Artista Perfetto (Ancoats), 9.3/10.',
  '9.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-batch-baby-de-beauvoir',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'batch-baby-de-beauvoir',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  52000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #10 on his FWF Top 10 London board with 8.2/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 10, Batch Baby (De Beauvoir), 8.2/10.',
  '8.2/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-boxx2boxx-northenden',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'boxx2boxx-northenden',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  56000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #7 on his FWF Top 10 Manchester board with 8.1/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 7, Boxx2Boxx (Northenden), 8.1/10.',
  '8.1/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-colombian-coffee-company-soho',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'colombian-coffee-company-soho',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  29000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Colombian Coffee Company (Soho), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-colonna-smalls-leather-lane',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'colonna-smalls-leather-lane',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #2 on his FWF Top 10 London board with 9.1/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 2, Colonna & Small''s (Farringdon), 9.1/10.',
  '9.1/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-door-coffee-bar-brixton',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'door-coffee-bar-brixton',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #5 on his FWF Top 10 London board with 8.7/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 5, Door (Brixton), 8.7/10.',
  '8.7/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-fort-coffee-deansgate',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'fort-coffee-deansgate',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top 10 Manchester board with 8.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 3, Fort (Deansgate), 8.6/10.',
  '8.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-fuckoffee-bermondsey',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'fuckoffee-bermondsey',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  30000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Fuckoffee (Bermondsey), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-grind-spitalfields-market',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'grind-spitalfields-market',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  31000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Grind (Spitalfields Market), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-hikari-koffee-didsbury',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'hikari-koffee-didsbury',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  32000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #4 on his FWF Top 10 Manchester board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 4, Hikari (Didsbury), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-idle-hands-manchester',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  44000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #5 on his FWF Top 10 Manchester board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 5, Idle Hands (Northern Quarter), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-just-between-friends-tib-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  60000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 Manchester board with 7.9/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 9, Just Between Friends (Northern Quarter), 7.9/10.',
  '7.9/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-kapow-thorntons-arcade',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'kapow-thorntons-arcade',
  null,
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  45000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top Flat Whites Leeds board with 8.3/10 for the decaf flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 3, Kapow (decaf) (Thornton''s Arcade), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-kiss-the-hippo-old-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'kiss-the-hippo-old-street',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  53000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #10 on his FWF Top 10 London board with 8.2/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 10, Kiss the Hippo (Old Street), 8.2/10.',
  '8.2/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-lane-eight-clapham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'lane-eight-clapham',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  46000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 London board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 9, Lane Eight (Clapham Common), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-laynes-espresso-leeds',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  57000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #4 on his FWF Top Flat Whites Leeds board with 8.1/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 4, Laynes (City Centre), 8.1/10.',
  '8.1/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-leighs-de-beauvoir',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'leighs-de-beauvoir',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  33000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Leigh''s (De Beauvoir), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-livetts-coffee-leeds',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'livetts-coffee-leeds',
  null,
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  34000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #2 on his FWF Top Flat Whites Leeds board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 2, Livett''s (Cultural Quarter), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-lodestar-coffee-clapton',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'lodestar-coffee-clapton',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top 10 London board with 9/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 3, Lodestar (Clapton), 9/10.',
  '9/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-mancoco-hewitt-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'mancoco-hewitt-street',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  58000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 Manchester board with 8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 8, ManCoCo (Deansgate), 8/10.',
  '8/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-miles-and-co-coffee-kirkgate',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'miles-and-co-coffee-kirkgate',
  null,
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  62000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Ranked #5 on his FWF Top Flat Whites Leeds board with 7.8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 5, Miles & Co (Kirkgate), 7.8/10.',
  '7.8/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-milk-run-tooting',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'milk-run-tooting',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  47000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 London board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 9, Milk Run (Tooting), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-moonstruck-stockwell',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'moonstruck-stockwell',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  48000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 London board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 9, Moonstruck (Stockwell), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-nagare-carnaby',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'nagare-carnaby',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #4 on his FWF Top 10 London board with 8.8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 4, Nagare (Carnaby Street), 8.8/10.',
  '8.8/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-nola-peckham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'nola-peckham',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  54000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #10 on his FWF Top 10 London board with 8.2/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 10, Nola (Peckham), 8.2/10.',
  '8.2/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-north-star-leeds',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'north-star-leeds',
  'north-star-coffee-shop',
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  49000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top Flat Whites Leeds board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 3, North Star (Leeds Docks), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-nostos-st-james',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'nostos-st-james',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #4 on his FWF Top 10 London board with 8.8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 4, Nostos (Westminster), 8.8/10.',
  '8.8/10',
  'explicit',
  0.693,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.693,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Board says Westminster; mapped to the St James''s branch.'
);
select public._public_import_review(
  'fwf-board-paradox-netil-market',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'paradox-netil-market',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  35000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Paradox (London Fields), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-pollen-bakery-ancoats',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'pollen-bakery-ancoats',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  59000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 Manchester board with 8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 8, Pollen (Ancoats), 8/10.',
  '8/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-pulp-coffee-noma',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'pulp-coffee-noma',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top 10 Manchester board with 8.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 3, Pulp (Central), 8.6/10.',
  '8.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-raw-coffee-mill-hill',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'raw-coffee-mill-hill',
  null,
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #1 on his FWF Top Flat Whites Leeds board with 9.1/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 1, Raw (City Centre), 9.1/10.',
  '9.1/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-rosslyn-coffee-london-wall',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'rosslyn-coffee-london-wall',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #7 on his FWF Top 10 London board with 8.5/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 7, Rosslyn (Moorgate), 8.5/10.',
  '8.5/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-rua-holloway-road',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'rua-holloway-road',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #5 on his FWF Top 10 London board with 8.7/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 5, Rua (Holloway Road), 8.7/10.',
  '8.7/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-running-late-coffee-mare-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'running-late-coffee-mare-street',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #6 on his FWF Top 10 London board with 8.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 6, Running Late (London Fields), 8.6/10.',
  '8.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-scenery-southwark',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'scenery-southwark',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #2 on his FWF Top 10 London board with 9.1/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 2, Scenery (Southwark), 9.1/10.',
  '9.1/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-siop-shop-manchester',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  61000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 Manchester board with 7.9/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 9, Siop Shop (Northern Quarter), 7.9/10.',
  '7.9/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-sonder-grand-arcade',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'sonder-grand-arcade',
  null,
  '2026-08-21'::date,
  'pilgrimage'::public.review_bucket,
  68000,
  7::smallint,
  3::smallint,
  3::smallint,
  'Ranked #6 on his FWF Top Flat Whites Leeds board with 7/10 for the decaf flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top Flat Whites Leeds, as of August 2026: rank 6, Sonder (decaf) (Grand Arcade), 7/10.',
  '7/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-special-guests-marylebone',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #6 on his FWF Top 10 London board with 8.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 6, Special Guests (Marylebone), 8.6/10.',
  '8.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-board-wolfox-covent-garden',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'wolfox-covent-garden',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  50000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #9 on his FWF Top 10 London board with 8.3/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 9, Wolfox Coffee (Covent Garden), 8.3/10.',
  '8.3/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-grapefruit-sale',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'grapefruit-sale',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #2 on his FWF Top 10 Manchester board with 9.2/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 2, Grapefruit (Sale), 9.2/10.',
  '9.2/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Earlier import: TikTok caption calling it very good (inferred 8); the board''s score replaces it.'
);
select public._public_import_review(
  'fwf-greytone-bristol',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'greytone-bristol',
  'greytone-coffee-bristol',
  '2024-12-16'::date,
  'pilgrimage'::public.review_bucket,
  64000,
  7::smallint,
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
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #1 on his FWF Top 10 London board with 9.6/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 1, Nostos (Battersea), 9.6/10.',
  '9.6/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Earlier import: Jan 2026 press interviews (1News, RNZ/ODT) naming Nostos his best flat white so far.'
);
select public._public_import_review(
  'fwf-prufrock',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  36000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Ranked #8 on his FWF Top 10 London board with 8.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 2), as of August 2026: rank 8, Prufrock (Farringdon), 8.4/10.',
  '8.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Earlier held import: TikTok caption (Nov 2024, guest roast from Kawa) with the verdict only in the video.'
);
select public._public_import_review(
  'fwf-relay-2323-coffee-sheffield',
  'flat-white-frank@public-sources.internal.caffiends.app',
  '2323-coffee-sheffield',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  37000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.4/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for 2323, Sheffield: 8.4/10.',
  '8.4/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-arcade-coffee-herne-hill',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'arcade-coffee-herne-hill',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  63000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 7.6/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Arcade Coffee, London: 7.6/10.',
  '7.6/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-asap-coffee-tariff-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'asap-coffee-tariff-street',
  null,
  '2026-12-20'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  3::smallint,
  3::smallint,
  'Scored the flat white 6.9/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for ASAP Coffee, Manchester: 6.9/10.',
  '6.9/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-cloud-coffee-crookes',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'cloud-coffee-crookes',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  38000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.4/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Cloud Coffee Co, Sheffield: 8.4/10.',
  '8.4/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-coffee-bar-collective-temple-row',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'coffee-bar-collective-temple-row',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white twice, 8.5/10 and 8.7/10: consistently strong.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed two Flat White Frank scores for The Coffee Bar Collective, Birmingham: 8.5/10 and 8.7/10.',
  '8.5/10 and 8.7/10 (two scores)',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded. Two scores relayed; recorded once at their mean.'
);
select public._public_import_review(
  'fwf-relay-common-origin-birmingham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'common-origin-birmingham',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.7/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Common Origin, Birmingham: 8.7/10.',
  '8.7/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-donalds-cardiff-quay-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'donalds-cardiff-quay-street',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  69000,
  7::smallint,
  3::smallint,
  3::smallint,
  'Scored the flat white 7/10: decent, below his Cardiff favourite Society.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Donald''s, Cardiff: 7/10.',
  '7/10',
  'explicit',
  0.568,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.568,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-faculty-birmingham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.6/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Faculty, Birmingham: 8.6/10.',
  '8.6/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-federal-nicholas-croft',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'federal-nicholas-croft',
  null,
  '2026-08-20'::date,
  'pilgrimage'::public.review_bucket,
  67000,
  7::smallint,
  3::smallint,
  3::smallint,
  'Ranked #10 on his FWF Top 10 Manchester board with 7.4/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 Manchester, as of August 2026: rank 10, Federal (Northern Quarter), 7.4/10.',
  '7.4/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Matches the 7.4 the project owner relayed earlier; the board confirms the Northern Quarter branch.'
);
select public._public_import_review(
  'fwf-relay-foundry-coffee-roasters-neepsend',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'foundry-coffee-roasters-neepsend',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  39000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.4/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Foundry, Sheffield: 8.4/10.',
  '8.4/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-hey-brew-espresso-selly-oak',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'hey-brew-espresso-selly-oak',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  40000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.4/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Hey Brew Espresso, Selly Oak: 8.4/10.',
  '8.4/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-ithaka-coffee-digbeth',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'ithaka-coffee-digbeth',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.7/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Ithaka Coffee, Birmingham: 8.7/10.',
  '8.7/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-kilnfolk-coffee-sheffield',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'kilnfolk-coffee-sheffield',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  55000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.2/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Kilnfolk, Sheffield: 8.2/10.',
  '8.2/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-lift-coffee-shoreditch',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'lift-coffee-shoreditch',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.6/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Lift Coffee, Shoreditch: 8.6/10.',
  '8.6/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-mows-coffee-sheffield',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'mows-coffee-sheffield',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.5/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Mow''s, Sheffield: 8.5/10.',
  '8.5/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-pause-kings-heath',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'pause-kings-heath',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 9.1/10, a standout mark.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Pause, Kings Heath: 9.1/10.',
  '9.1/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-rosslyn-queen-victoria-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'rosslyn-queen-victoria-street',
  'rosslyn-coffee-queen-victoria',
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Ranked #4 on his FWF Top 10 London board with 8.8/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 4, Rosslyn (Mansion House), 8.8/10.',
  '8.8/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Matches the 8.8 the project owner relayed earlier; the board confirms the Mansion House branch.'
);
select public._public_import_review(
  'fwf-relay-society-cafe-cardiff',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'society-cafe-cardiff',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  41000,
  8::smallint,
  5::smallint,
  3::smallint,
  'Scored 8.4/10. Flat white on Origin beans with a Prosecco-like note; he rated it the best in Cardiff.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s verdict: Origin coffee, notes of Prosecco, best in Cardiff, 8.4/10.',
  '8.4/10',
  'explicit',
  0.695,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.695,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-sofu-coffee-compton-street',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'sofu-coffee-compton-street',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  28000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Scored the flat white 8.5/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Sofu Coffee, Farringdon: 8.5/10.',
  '8.5/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-spread-lavender-hill',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'spread-lavender-hill',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  65000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 7.5/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Spread, on the Common: 7.5/10.',
  '7.5/10',
  'explicit',
  0.568,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.568,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-ta-coffee-crookesmoor',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'ta-coffee-crookesmoor',
  null,
  '2026-12-20'::date,
  'pilgrimage'::public.review_bucket,
  42000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Scored the flat white 8.4/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for TA, Sheffield: 8.4/10.',
  '8.4/10',
  'explicit',
  0.643,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-watchhouse-northcote-road',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'watchhouse-northcote-road',
  null,
  '2026-12-20'::date,
  'detour'::public.review_bucket,
  2000,
  6::smallint,
  3::smallint,
  3::smallint,
  'Scored the flat white 6.8/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for WatchHouse, Clapham: 6.8/10.',
  '6.8/10',
  'explicit',
  0.568,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.568,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-relay-workshop-coffee-belgravia',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'workshop-coffee-belgravia',
  null,
  '2026-12-20'::date,
  'detour'::public.review_bucket,
  3000,
  5::smallint,
  3::smallint,
  3::smallint,
  'Scored the flat white 6.8/10.

Paraphrased from Flat White Frank (TikTok / Instagram, Dec 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'Project owner relayed Flat White Frank''s score for Workshop Coffee, London: 6.8/10.',
  '6.8/10',
  'explicit',
  0.568,
  'uncertain',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.1,"note":"secondhand summary"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.568,
  '2026-12-19'::date,
  'Score relayed by the project owner from Flat White Frank''s posts; post URL and date not located, so the relay date is used. Vibe not assessed by the source; neutral 3 recorded.'
);
select public._public_import_review(
  'fwf-riffs-fulham',
  'flat-white-frank@public-sources.internal.caffiends.app',
  'riffs-fulham',
  null,
  '2026-08-28'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Ranked #3 on his FWF Top 10 London board with 9/10 for the flat white.

Paraphrased from Flat White Frank (TikTok / Instagram, Aug 2026).',
  'flat-white-frank',
  'Flat White Frank',
  'https://www.tiktok.com/@flatwhitefrank',
  'FWF Top 10 London (page 1), as of August 2026: rank 3, Riffs (Fulham), 9/10.',
  '9/10',
  'explicit',
  0.768,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"pseudonymous creator, extensive track record"},{"key":"provenance","delta":0.225,"note":"owner screenshot"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'From an owner-supplied screenshot of Flat White Frank''s Instagram story highlight; the story has no linkable URL, so his profile is linked. Vibe not assessed by the source; neutral 3 recorded. Earlier import: TikTok caption calling it a good spot with good coffee; the board''s later score replaces that inferred 6.5.'
);
select public._public_import_review(
  'hardens-caravan-kings-cross',
  'hardens@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  7::smallint,
  4::smallint,
  3::smallint,
  'A reliable brunch stop with praised filter coffee, if noisy.

Paraphrased from Harden''s (Restaurant guide, Jan 2023).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/n1/caravan-kings-cross.htm',
  'Guide entry: the Kiwi-run group is a reliable brunch spot with its filter coffee singled out by reporters; some find the venues noisy and service stretched.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-colonna-smalls',
  'hardens@public-sources.internal.caffiends.app',
  'colonna-smalls-bath',
  'colonna-and-smalls-bath',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Survey diners call it the best coffee in Bath by a long way; always busy despite the quiet location.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/bath/ba1/colonna-and-smalls.htm',
  'Survey entry quoting a diner: the best coffee in Bath by a mile; off the tourist trail but always packed.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-dropshot',
  'hardens@public-sources.internal.caffiends.app',
  'dropshot-wimbledon-park',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Locals rate it the best coffee in south-west London; expect queues, food is ordinary.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/sw19/dropshot-coffee.htm',
  'Survey entry: fans say it is without doubt the best coffee shop in south-west London; warns of long queues; food rated average.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-flat-white-soho',
  'hardens@public-sources.internal.caffiends.app',
  'flat-white-soho',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A pilgrimage site for coffee lovers, and one of the sources of Britain''s third wave.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://new.hardens.com/az/restaurants/london/w1/flat-white.htm',
  'Entry: a pilgrimage site for coffee lovers and a source of third-wave coffee culture in Britain.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-kaffeine-great-titchfield',
  'hardens@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Survey regulars say it still pours some of London''s best coffee, with exceptional service.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/w1/kaffeine-great-titchfield-street.htm',
  'Survey entry: still some of the best coffee in London, with proper flavours; service scored 5 (exceptional); house peanut butter tipped.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-kiss-the-hippo-richmond',
  'hardens@public-sources.internal.caffiends.app',
  'kiss-the-hippo-richmond',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Great coffee and very moreish light snacks at the new Sheen Road site.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://hardens.com/az/restaurants/london/tw9/kiss-the-hippo-richmond.htm',
  '2024 entry: ''Great coffee and extremely moreish light snacks''; moved into new premises in summer 2022.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'hardens-monmouth-covent-garden',
  'hardens@public-sources.internal.caffiends.app',
  'monmouth-covent-garden',
  'monmouth-coffee-covent-garden',
  '2024-01-01'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  4::smallint,
  2::smallint,
  'The original shop''s cramped, uncomfortable seating has driven away at least one long-time regular.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/wc2/monmouth-coffee-company.htm',
  'Entry quotes a regular who has stopped going because of the uncomfortable seating at ''the OG Covent Garden outlet''.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-ozone-shoreditch',
  'hardens@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  5::smallint,
  4::smallint,
  'In-house roasted coffee and a spectacular breakfast.

Paraphrased from Harden''s (Restaurant guide, Jan 2023).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/ec2a/ozone-coffee-roasters.htm',
  'Guide entry: highly rated by reporters for in-house roasted coffee and a spectacular breakfast.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-prufrock',
  'hardens@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  8::smallint,
  5::smallint,
  4::smallint,
  'One of London''s early speciality-coffee champions, with knowledgeable staff.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/ec1/prufrock-coffee.htm',
  'Entry: one of the early champions of speciality coffee; staff praised as knowledgeable.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-qima-warren-street',
  'hardens@public-sources.internal.caffiends.app',
  'qima-cafe-warren-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  5::smallint,
  4::smallint,
  'A Yemeni-coffee gem: first-class coffee and superb, if pricey, pastries.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/london/w1t/qima-cafe.htm',
  'Survey entry: ''a delightful Yemeni gem on Warren Street''; coffee first class, pastries perfect (if pricey); food 4/5.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-rosslyn',
  'hardens@public-sources.internal.caffiends.app',
  'rosslyn-queen-victoria-street',
  'rosslyn-coffee-queen-victoria',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Survey diners call it the best coffee in the City.

Paraphrased from Harden''s (Restaurant guide, Jan 2024).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/az/restaurants/city-of-london/ec4n/rosslyn-coffee.htm',
  'Survey entry: food and service 4/5; a reviewer calls it the best coffee in the City of London.',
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
  'hardens-top25-attendant',
  'hardens@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2018-04-05'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of London''s top coffee pitstops in a 2018 survey round-up.

Paraphrased from Harden''s (Restaurant guide, Apr 2018).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/uk-london/05-04-2018/londons-top-20-coffee-pitstops/',
  'Included in London''s top 25 coffee pitstops, compiled from the guide''s diner survey.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hardens-top25-monmouth-borough',
  'hardens@public-sources.internal.caffiends.app',
  'monmouth-borough',
  'monmouth-coffee-borough',
  '2018-04-05'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  8::smallint,
  5::smallint,
  4::smallint,
  'The definitive Monmouth, per a survey-based top-25 list.

Paraphrased from Harden''s (Restaurant guide, Apr 2018).',
  'hardens',
  'Harden''s',
  'https://www.hardens.com/uk-london/05-04-2018/londons-top-20-coffee-pitstops/',
  'London''s top 25 coffee pitstops: Monmouth listed as a group, with reporters naming the Borough Market branch the definitive one.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hari-workshop-belgravia',
  'the-hari@public-sources.internal.caffiends.app',
  'workshop-coffee-belgravia',
  null,
  '2026-04-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Among Belgravia''s best coffee shops, and quickly a favourite.

Paraphrased from The Hari (Hotel journal, Apr 2026).',
  'the-hari',
  'The Hari',
  'https://www.thehari.com/london/belgravias-best-coffee-shops/',
  'Belgravia''s best coffee shops: Workshop''s Eccleston Street café has quickly become one of the writer''s favourites.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'hd-moonstruck-2024',
  'hot-dinners@public-sources.internal.caffiends.app',
  'moonstruck-stockwell',
  null,
  '2024-02-23'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Great coffee from an ex-Rosslyn coffee nerd, on Plot beans with Toklas pastries.

Paraphrased from Hot Dinners (Food news site, Feb 2024).',
  'hot-dinners',
  'Hot Dinners',
  'https://www.hot-dinners.com/2024022313017/Gastroblog/Latest-news/moonstruck-coffee-shop-stockwell-london',
  'Article headlined ''Moonstruck is serving up great coffee in Stockwell'': run by an ex-Rosslyn self-styled coffee nerd, Plot coffee, Toklas pastries.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'hgl-prufrock',
  'hatton-garden-london@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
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
  'hgl-scenery',
  'homegirl-london@public-sources.internal.caffiends.app',
  'scenery-southwark',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'A peaceful spot inside the Jerwood Space where the coffee is taken seriously, with a short, well-judged food menu.

Paraphrased from Homegirl London (Blog, Jan 2024).',
  'homegirl-london',
  'Homegirl London',
  'https://homegirllondon.com/stop-by-the-scenery-cafe-jerwood-space-london-se1/',
  'Post: a peaceful setting inside the Jerwood Space; coffee taken seriously; short, well-chosen breakfast and lunch menu.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ie-gibsons',
  'the-islington-edit@public-sources.internal.caffiends.app',
  'gibsons-penton-street',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Local readers put it in Islington''s top ten for coffee quality; flat white about £3.40.

Paraphrased from The Islington Edit (Newsletter, Jan 2025).',
  'the-islington-edit',
  'The Islington Edit',
  'https://theislingtonedit.substack.com/p/special-edition-the-islington-coffee',
  'Reader-survey coffee edition: in the top 10 for coffee quality; a reader calls it the best coffee in Islington; flat white £3.40.',
  null,
  'inferred',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.712,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ie-profile',
  'the-islington-edit@public-sources.internal.caffiends.app',
  'profile-highbury',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Rated near the top by local readers for coffee quality: friendly staff and ''incredible'' coffee, flat white about £3.80.

Paraphrased from The Islington Edit (Newsletter, Jan 2025).',
  'the-islington-edit',
  'The Islington Edit',
  'https://theislingtonedit.substack.com/p/special-edition-the-islington-coffee',
  'Reader-survey coffee edition ranks Profile highly for coffee quality; reader comment ''friendly staff, incredible coffee''; flat white £3.80.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-calico',
  'the-infatuation@public-sources.internal.caffiends.app',
  'calico-waterloo',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  5::smallint,
  5::smallint,
  'Moody, beautifully designed room with serious flat whites and full bean provenance.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/calico-coffee',
  'Review: flat white with perfect latte art and a card saying which Panamanian farm the beans came from; guide calls the flat whites serious and the interior design-magazine level.',
  null,
  'inferred',
  0.963,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.819,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-caravan-kings-cross',
  'the-infatuation@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  8::smallint,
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
  'inf-catalyst',
  'the-infatuation@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Food, coffee and service are all strong enough that ''café'' undersells the place.

Paraphrased from The Infatuation (Restaurant guide, Jan 2022).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/catalyst-coffee-roasters-cafe',
  'Review: the food, coffee and service are strong enough that calling it just a café undersells it.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-flat-white-soho',
  'the-infatuation@public-sources.internal.caffiends.app',
  'flat-white-soho',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Still pouring some of the best coffee in town.

Paraphrased from The Infatuation (Restaurant guide, Jan 2023).',
  'the-infatuation',
  'The Infatuation',
  'https://theinfatuation.com/london/reviews/flat-white',
  'Review: still serves some of the best coffee in town.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-formative',
  'the-infatuation@public-sources.internal.caffiends.app',
  'formative-st-james',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A slick little coffee bar tucked into a new build just off Victoria Street.

Paraphrased from The Infatuation (Restaurant guide, Jan 2023).',
  'the-infatuation',
  'The Infatuation',
  'https://theinfatuation.com/london/reviews/formative',
  'Review: a slick spot in the base of a new build just off Victoria Street.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-guide-nostos',
  'the-infatuation@public-sources.internal.caffiends.app',
  'nostos-battersea',
  null,
  '2025-08-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'On the critic''s best-coffee list for a rich, berry-forward freeze-distilled flat white.

Paraphrased from The Infatuation (Restaurant guide, Aug 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/guides/best-coffee-shops-london',
  'Best coffee shops in London guide: top pick is the freeze-distilled flat white, creamy and rich with a funky, strong berry note.',
  null,
  'inferred',
  0.963,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.819,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'inf-lane-eight-clapham',
  'the-infatuation@public-sources.internal.caffiends.app',
  'lane-eight-clapham',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  4::smallint,
  4::smallint,
  'No gimmicks: simple, excellent coffee done properly.

Paraphrased from The Infatuation (Restaurant guide, Jan 2024).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/lane-eight-coffee',
  'Review: no syrups or flavoured foams; Lane Eight is all about excellence in simplicity.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-nagare',
  'the-infatuation@public-sources.internal.caffiends.app',
  'nagare-spitalfields',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  8::smallint,
  5::smallint,
  5::smallint,
  'One of the city''s best coffee shops: antique dark-wood chairs and a showpiece espresso machine.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/guides/best-coffee-shops-london',
  '23 Best Coffee Shops In London guide: Nagare (Spitalfields) - antique dark-wood chairs and a standout espresso machine.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-ottoman-glasgow',
  'the-infatuation@public-sources.internal.caffiends.app',
  'ottoman-coffeehouse-glasgow',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  5::smallint,
  5::smallint,
  'One of Glasgow''s most distinctive places for black coffee, with a standout filter.

Paraphrased from The Infatuation (Restaurant guide, Jan 2024).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/glasgow/reviews/ottoman-coffeehouse',
  'Review praises the filter coffee and calls it one of the most unusual spots in Glasgow for black coffee.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-profile',
  'the-infatuation@public-sources.internal.caffiends.app',
  'profile-highbury',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Makes the city''s best-coffee-shops list, pouring La Cabra as its house roaster.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/guides/best-coffee-shops-london',
  '23 Best Coffee Shops In London guide: Profile Coffee (Highbury), La Cabra as house roaster.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-prufrock',
  'the-infatuation@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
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
  'inf-rua',
  'the-infatuation@public-sources.internal.caffiends.app',
  'rua-holloway-road',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Unassuming from the outside, but an 8.0-rated north London coffee stop.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/rua-coffee-bar',
  'Review scored 8.0: a north London café that looks ordinary at first glance; good for breakfast, brunch and sweets.',
  '8.0/10',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-society-cafe-oxford',
  'the-infatuation@public-sources.internal.caffiends.app',
  'society-cafe-oxford',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A properly made, properly sized flat white with no nonsense.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/oxford/reviews/society-cafe',
  'Review: they respect the flat white (correct size, no nonsense).',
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
  'inf-watch-house',
  'the-infatuation@public-sources.internal.caffiends.app',
  'watchhouse-bermondsey-street',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  8::smallint,
  4::smallint,
  5::smallint,
  'Tiny but full of character; the critic calls it London''s most charismatic coffee spot.

Paraphrased from The Infatuation (Restaurant guide, Jan 2018).',
  'the-infatuation',
  'The Infatuation',
  'https://theinfatuation.com/london/reviews/the-watch-house',
  'Review: small, but makes up for it with character; called London''s most charismatic coffee spot.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'inf-zero-to-one',
  'the-infatuation@public-sources.internal.caffiends.app',
  'zero-to-one-widegate-street',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  5::smallint,
  4::smallint,
  'One of the best: Vietnamese specialty coffee that feels like a ritual.

Paraphrased from The Infatuation (Restaurant guide, Jan 2025).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/zero-to-one-coffee',
  'Review: one of the best, making coffee feel like a self-care ritual; shoyu cookie recommended.',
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
  'infatuation-briki',
  'the-infatuation@public-sources.internal.caffiends.app',
  'briki-exmouth-market',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A relaxed Greek coffee specialist whose freddo espresso draws crowds.

Paraphrased from The Infatuation (Restaurant guide, Jan 2022).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/briki',
  'Review: relaxed Exmouth Market coffee shop specialising in Greek coffee; the frothy freddo espresso is what draws the crowds, best enjoyed at the outdoor seats.',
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
  'infatuation-rosslyn-qvs',
  'the-infatuation@public-sources.internal.caffiends.app',
  'rosslyn-queen-victoria-street',
  'rosslyn-coffee-queen-victoria',
  '2020-01-22'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'The best coffee in the City, even if you have to stand.

Paraphrased from The Infatuation (Restaurant guide, Jan 2020).',
  'the-infatuation',
  'The Infatuation',
  'https://www.theinfatuation.com/london/reviews/rosslyn-coffee',
  'Review: cramped, standing-room-only spot with the financial pages pinned to the walls, but credited with the best coffee in the City.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ireland-general-merchants',
  'ireland-com@public-sources.internal.caffiends.app',
  'general-merchants-ormeau',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Featured among Belfast''s coffee shops as a local favourite.

Paraphrased from Ireland.com (Tourism Ireland) (Tourism board, Jan 2022).',
  'ireland-com',
  'Ireland.com (Tourism Ireland)',
  'https://www.ireland.com/en/magazine/food-and-drink/belfast-coffee-shops/',
  'Belfast coffee shops feature: the Ormeau Road General Merchants is a local favourite.',
  null,
  'inferred',
  0.796,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.677,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'it-established-meal-ticket',
  'irish-times@public-sources.internal.caffiends.app',
  'established-coffee-belfast',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  '3FE house coffee with Workshop guests and filter on offer; worth putting on your Belfast itinerary.

Paraphrased from The Irish Times (Newspaper, Jan 2016).',
  'irish-times',
  'The Irish Times',
  'https://www.irishtimes.com/life-and-style/food-and-drink/restaurant-reviews/meal-ticket-established-coffee-belfast-1.2514003',
  '''Meal Ticket'' review: house coffee from Dublin''s 3FE with guest beans from London''s Workshop, filter available; concludes Established belongs on your itinerary.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'lbu-mrs-athas-2019',
  'leeds-beckett-student-blog@public-sources.internal.caffiends.app',
  'mrs-athas-leeds',
  null,
  '2019-04-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Picked as one of Leeds'' best independent coffee shops.

Paraphrased from Leeds Beckett Student Blog Squad (University blog, Apr 2019).',
  'leeds-beckett-student-blog',
  'Leeds Beckett Student Blog Squad',
  'https://www.leedsbeckett.ac.uk/blogs/student-blog-squad/2019/04/the-best-independent-coffee-shops-in-leeds/',
  'Student blog ''The best independent coffee shops in Leeds'' lists Mrs Atha''s, Central Road, LS1 6DE.',
  null,
  'inferred',
  0.786,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.668,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'le-prufrock-2011',
  'london-eater@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2011-04-21'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Written up at opening as a fortress for serious coffee drinkers.

Paraphrased from London Eater (Blog, Apr 2011).',
  'london-eater',
  'London Eater',
  'https://londoneater.com/2011/04/21/prufrock-coffee-fortress-of-the-caffeinated-kind',
  'Post title: ''Prufrock Coffee: fortress of the caffeinated kind''.',
  null,
  'inferred',
  0.873,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.742,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'leedslist-bottega-milanese',
  'leeds-list@public-sources.internal.caffiends.app',
  'la-bottega-milanese-leeds',
  null,
  '2025-12-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'The best Italian-style coffee in Leeds.

Paraphrased from Leeds-List (Website, Dec 2025).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/all-the-coffee-shops-you-need-to-visit-in-leeds/',
  'Where to get the best coffee in Leeds: the best Italian-style coffee in the city, lattes and cappuccinos on a custom blend across two city-centre sites.',
  null,
  'inferred',
  0.843,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.717,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'leedslist-fika-north',
  'leeds-list@public-sources.internal.caffiends.app',
  'fika-north-headingley',
  null,
  '2025-12-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Swedish-inspired Headingley café using independent roasters.

Paraphrased from Leeds-List (Website, Dec 2025).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/all-the-coffee-shops-you-need-to-visit-in-leeds/',
  'Where to get the best coffee in Leeds: Headingley café inspired by Swedish coffee culture, using independent roasters and local ingredients; bagels are the food pick.',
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
  'leedslist-kapow-2026',
  'leeds-list@public-sources.internal.caffiends.app',
  'kapow-thorntons-arcade',
  null,
  '2026-01-05'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  4::smallint,
  'On the must-visit list for Leeds coffee; a city fixture since 2013.

Paraphrased from Leeds-List (Website, Jan 2026).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/all-the-coffee-shops-you-need-to-visit-in-leeds/',
  'Coffee shops you need to visit in Leeds (January 2026): Kapow Coffee, serving since 2013; branch not specified in excerpt.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'leedslist-laynes-2026',
  'leeds-list@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2026-03-25'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Picked among the best cafés in Leeds as the one for coffee lovers.

Paraphrased from Leeds-List (Website, Mar 2026).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/the-best-cafes-in-leeds/',
  'Best cafés in Leeds guide (March 2026): Laynes, a café for coffee lovers.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'leedslist-north-star-2026',
  'leeds-list@public-sources.internal.caffiends.app',
  'north-star-leeds',
  'north-star-coffee-shop',
  '2026-01-05'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'On the must-visit list for Leeds coffee: the roaster''s own café.

Paraphrased from Leeds-List (Website, Jan 2026).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/all-the-coffee-shops-you-need-to-visit-in-leeds/',
  'Coffee shops you need to visit in Leeds (January 2026): North Star''s own outpost.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'leedslist-out-of-the-woods-2026',
  'leeds-list@public-sources.internal.caffiends.app',
  'out-of-the-woods-water-lane',
  null,
  '2026-01-05'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  4::smallint,
  4::smallint,
  'On Leeds List''s 2026 must-visit coffee shop list.

Paraphrased from Leeds-List (Website, Jan 2026).',
  'leeds-list',
  'Leeds-List',
  'https://leeds-list.com/food-and-drink/all-the-coffee-shops-you-need-to-visit-in-leeds/',
  '''All the coffee shops you need to visit in Leeds'' (Jan 2026) includes Out of the Woods, with homes on Water Lane and at Granary Wharf.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'list-broughton-artisan-roast',
  'the-list@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A praised flat white in relaxed, wi-fi-free surroundings.

Paraphrased from The List (Magazine, Jan 2016).',
  'the-list',
  'The List',
  'https://list.co.uk/news/best-cafes-in-canonmills-and-broughton-7997',
  'Best cafés in Canonmills and Broughton: the Broughton Street original praised for its flat white, good coffee in relaxed surroundings (no wi-fi).',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'list-lowdown-new-town',
  'the-list@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of the best cafés in Edinburgh''s New Town.

Paraphrased from The List (Magazine, Jan 2022).',
  'the-list',
  'The List',
  'https://list.co.uk/news/best-cafes-in-the-new-town-7998',
  '''Best cafés in the New Town'' round-up lists Lowdown Coffee at 40 George Street.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'list-machina-brougham',
  'the-list@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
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
  'list-milkman',
  'the-list@public-sources.internal.caffiends.app',
  'milkman-cockburn-street',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Knowledgeable baristas pouring rotating Scottish roasts in a stripped-back Old Town room.

Paraphrased from The List (Magazine, Jan 2019).',
  'the-list',
  'The List',
  'https://list.co.uk/eat-drink/the-milkman-coffee-125',
  'Listing: stripped-back walls, knowledgeable friendly baristas; rotating roasts, commonly Obadiah and Dear Green.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'll-cartwheel',
  'leftlion@public-sources.internal.caffiends.app',
  'cartwheel-nottingham',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Nottingham''s first café to roast its own coffee on site.

Paraphrased from LeftLion (Magazine, Jan 2020).',
  'leftlion',
  'LeftLion',
  'https://www.leftlion.co.uk/venues/cartwheel-cafe/',
  'Venue listing: the first coffee house in Nottingham to roast its own coffee on site.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'ln-lagom-newcastle',
  'living-north@public-sources.internal.caffiends.app',
  'lagom-newcastle',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Introduced as Newcastle''s newest destination for coffee lovers.

Paraphrased from Living North (Magazine, Jan 2023).',
  'living-north',
  'Living North',
  'https://www.livingnorth.com/article/newest-destination-coffee-lovers-newcastle',
  'Article titled ''Newest destination for coffee lovers in Newcastle'' (about Lagom, which took over the former Canny Goat site).',
  null,
  'inferred',
  0.863,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.734,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'londonist-allpress-redchurch',
  'londonist@public-sources.internal.caffiends.app',
  'allpress-shoreditch',
  'allpress-espresso-shoreditch',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A pick for Kiwi-style coffee in Shoreditch.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/food-and-drink/coffee-international-around-the-world-london',
  'Where to drink coffees from around the world in London: Allpress''s Redchurch Street espresso bar picked for New Zealand-style coffee.',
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
  'londonist-best-attendant',
  'londonist@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best coffee shops by Londonist.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/best-of-london/londons-best-coffee-shops-cafes',
  'London''s best coffee shops (2019 update): The Attendant, on the list; branch not named in the excerpt.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'londonist-best-kaffeine',
  'londonist@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best coffee shops by Londonist.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/best-of-london/londons-best-coffee-shops-cafes',
  'London''s best coffee shops (2019 update): Kaffeine, an Australian-style shop that helped shape London''s coffee scene; branch not named in the excerpt.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'londonist-best-monmouth',
  'londonist@public-sources.internal.caffiends.app',
  'monmouth-borough',
  'monmouth-coffee-borough',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best coffee shops by Londonist.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/best-of-london/londons-best-coffee-shops-cafes',
  'London''s best coffee shops (2019 update): Monmouth, around for decades and consistently busy; branch not named in the excerpt.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'londonist-best-ozone',
  'londonist@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best coffee shops by Londonist.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/best-of-london/londons-best-coffee-shops-cafes',
  'London''s best coffee shops (2019 update): Ozone Coffee, on the list; branch not named in the excerpt.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'londonist-best-wren',
  'londonist@public-sources.internal.caffiends.app',
  'the-wren-queen-victoria-street',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  4::smallint,
  5::smallint,
  'Picked among London''s best coffee shops, in a church near St Paul''s.

Paraphrased from Londonist (Website, Jan 2019).',
  'londonist',
  'Londonist',
  'https://londonist.com/london/best-of-london/londons-best-coffee-shops-cafes',
  'London''s best coffee shops (2019 update): The Wren Coffee, in a church in St Paul''s.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date approximate.'
);
select public._public_import_review(
  'londonist-notes-2011',
  'londonist@public-sources.internal.caffiends.app',
  'notes-coffee-covent-garden',
  null,
  '2011-03-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Great coffee and food to a jazz and opera soundtrack, if pricier than most.

Paraphrased from Londonist (Website, Mar 2011).',
  'londonist',
  'Londonist',
  'https://londonist.com/2011/03/london-blend-notes-music-coffee',
  '''London Blend'' column: great coffee and food against a soundtrack of jazz and opera, though prices are steeper than average.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'londonist-store-street-2011',
  'londonist@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2011-02-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Consistently strong, with well-made flat whites in a bright room.

Paraphrased from Londonist (Website, Feb 2011).',
  'londonist',
  'Londonist',
  'https://londonist.com/2011/02/london-blend-store-street-espresso',
  'London Blend review: a consistently strong central London choice with well-made flat whites in a bright, relaxed space; a 2016 Londonist list also notes its Square Mile house blend and sunny seats.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'luxlondon-bar-italia',
  'luxury-london@public-sources.internal.caffiends.app',
  'bar-italia-soho',
  null,
  '2024-02-22'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  5::smallint,
  'One of London''s oldest coffee shops, still on the best-of list.

Paraphrased from Luxury London (Magazine, Feb 2024).',
  'luxury-london',
  'Luxury London',
  'https://luxurylondon.co.uk/taste/drink/best-coffee-shops-london',
  'Luxury London''s best coffee shops (Feb 2024): Bar Italia, open since 1949, one of London''s oldest coffee shops.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'luxlondon-climpsons',
  'luxury-london@public-sources.internal.caffiends.app',
  'climpsons-broadway',
  'climpson-and-sons-broadway-market',
  '2024-02-22'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A pioneer of UK specialty coffee, picked among London''s best.

Paraphrased from Luxury London (Magazine, Feb 2024).',
  'luxury-london',
  'Luxury London',
  'https://luxurylondon.co.uk/taste/drink/best-coffee-shops-london',
  'Luxury London''s best coffee shops (Feb 2024): Climpson & Sons in Hackney, a B Corp-certified pioneer of UK specialty coffee, picked for its UK-roasted specialty coffee (branch not named in the excerpt).',
  null,
  'inferred',
  0.751,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.638,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'mancunion-grindsmith-2015',
  'the-mancunion@public-sources.internal.caffiends.app',
  'grindsmith-deansgate',
  null,
  '2015-10-28'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Full marks for taste and originality, though the cups are small.

Paraphrased from The Mancunion (Student newspaper, Oct 2015).',
  'the-mancunion',
  'The Mancunion',
  'https://mancunion.com/2015/10/28/the-coffee-column-grindsmith/',
  'Coffee column: full marks for the coffee on taste and originality; cups are small. Branch not confirmed in the excerpt.',
  null,
  'inferred',
  0.803,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.683,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'mckennas-neighbourhood',
  'mckennas-guides@public-sources.internal.caffiends.app',
  'neighbourhood-cafe-belfast',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Excellent coffee and a devoted local following.

Paraphrased from McKennas'' Guides (Food guide, Jan 2024).',
  'mckennas-guides',
  'McKennas'' Guides',
  'https://mckennas.guides.ie/node/4188',
  'Guide entry: the coffee is excellent and the café has a devoted local following.',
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
  'mf-24h-ezra-gil',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'ezra-gil-hilton-street',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A smart neighbourhood hangout with a long coffee list.

Paraphrased from Manchester''s Finest (City guide, Jan 2019).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/articles/24-hours-manchester-business/',
  '24 hours in Manchester on business: a proper smart neighbourhood hangout with a simple but excellent food menu and a long list of coffee, tea and smoothies.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-24h-federal',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'federal-nicholas-croft',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Strong coffee and one of Manchester''s best brunches, in a tiny space.

Paraphrased from Manchester''s Finest (City guide, Jan 2019).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/articles/24-hours-manchester-business/',
  '24 hours in Manchester on business: an Australian-style café with strong coffee, fresh cakes and one of the city''s best brunches, though the space is tiny.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-24h-foundation',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'foundation-lever-street',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Minimal, vibrant and with an extensive coffee selection.

Paraphrased from Manchester''s Finest (City guide, Jan 2019).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/articles/24-hours-manchester-business/',
  '24 hours in Manchester on business: extremely minimal yet vibrant, with an extensive coffee selection.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-ancoats-coffee-co',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A long-running Ancoats roastery café with direct-trade sourcing.

Paraphrased from Manchester''s Finest (City guide, Jan 2024).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/places/ancoats-coffee-co/',
  'Venue guide entry: specialty roastery and café in Royal Mills, founded 2013, with direct-trade sourcing where possible.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-idle-hands',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Excellent coffee, spectacular food, and a vibe worth coming back for on its own.

Paraphrased from Manchester''s Finest (City guide, Jan 2024).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/places/idle-hands/',
  'Listing: the coffee is excellent, the food spectacular, and the general vibe worth a return in itself.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-just-between-friends',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'just-between-friends-tib-street',
  'just-between-friends-manchester',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Excellent coffee, with good plant-milk options.

Paraphrased from Manchester''s Finest (City guide, Jan 2024).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/places/just-between-friends/',
  'Guide entry: excellent coffee offerings, with oat and soya alternatives.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-siop-shop',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Compact, Welsh-accented café where the coffee is serious and the sourdough doughnuts are the draw.

Paraphrased from Manchester''s Finest (City guide, Jan 2024).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://www.manchestersfinest.com/places/siop-shop/',
  'Listing: a compact Welsh-inspired café known for serious coffee and light sourdough doughnuts.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mf-trove',
  'manchesters-finest@public-sources.internal.caffiends.app',
  'trove-levenshulme',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Well-balanced coffee; quality over quantity.

Paraphrased from Manchester''s Finest (City guide, Jan 2018).',
  'manchesters-finest',
  'Manchester''s Finest',
  'https://manchestersfinest.com/eating-and-drinking/cafes/trove-cafe-bakery-levenshulme',
  'Feature praises the coffee''s balance: quality over quantity.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mw-grapefruit',
  'manchester-wire@public-sources.internal.caffiends.app',
  'grapefruit-sale',
  null,
  '2021-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A fruitful find: rotating specialty coffee and inventive bakes by the canal.

Paraphrased from Manchester Wire (City guide, Jan 2021).',
  'manchester-wire',
  'Manchester Wire',
  'https://manchesterwire.co.uk/a-fruitful-find-grapefruit-cafe-sale-bakery/',
  'Review headlined ''A fruitful find'': specialty coffees from roasters worldwide, inventive bakes; takeaway hatch quick and convenient at the time.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mw-idle-hands',
  'manchester-wire@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named in the headline of this best-of-Manchester coffee guide.

Paraphrased from Manchester Wire (City guide, Jan 2024).',
  'manchester-wire',
  'Manchester Wire',
  'https://manchesterwire.co.uk/guide/the-best-manchester-coffee-shops-siop-idle-hands/',
  'Guide ''The best Manchester coffee shops: Siop, Idle Hands…'' names Idle Hands in its headline.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'mw-siop-shop',
  'manchester-wire@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Leads this best-of-Manchester coffee guide; punchy coffee.

Paraphrased from Manchester Wire (City guide, Jan 2024).',
  'manchester-wire',
  'Manchester Wire',
  'https://manchesterwire.co.uk/guide/the-best-manchester-coffee-shops-siop-idle-hands/',
  'Guide ''The best Manchester coffee shops: Siop, Idle Hands…'' describes Siop''s coffee as punchy.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-brickwood',
  'the-nudge@public-sources.internal.caffiends.app',
  'brickwood-clapham',
  'brickwood-coffee-clapham',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of the cafés that started London''s Australian-café wave.

Paraphrased from The Nudge (Magazine, Jan 2020).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/brickwood/',
  'Page title: ''Brickwood | One of the instigators for London''s Aussie café invasion''.',
  null,
  'inferred',
  0.893,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.759,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-esters',
  'the-nudge@public-sources.internal.caffiends.app',
  'esters-stoke-newington',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'A Stoke Newington café you won''t want to leave, pouring Hasbean.

Paraphrased from The Nudge (Magazine, Jan 2023).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/esters/',
  'Feature headline: a café in Stoke Newington that you''ll never want to leave; Hasbean coffee.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-monmouth-covent-garden',
  'the-nudge@public-sources.internal.caffiends.app',
  'monmouth-covent-garden',
  'monmouth-coffee-covent-garden',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  3::smallint,
  'On The Nudge''s list of London''s best coffee shops.

Paraphrased from The Nudge (Magazine, Jan 2024).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/londons-best-coffee-shops/',
  '''London''s best coffee shops'' names Monmouth Coffee, with shops in Covent Garden, Borough and Bermondsey.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-nagare',
  'the-nudge@public-sources.internal.caffiends.app',
  'nagare-spitalfields',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Featured for specialty coffee with authentic Japanese bakes.

Paraphrased from The Nudge (Magazine, Jan 2024).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/nagare-coffee/',
  'Curated listing for Nagare Coffee, featured for its coffee and authentic Japanese bakes.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-ozone',
  'the-nudge@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  7::smallint,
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
  'nudge-riffs-fulham',
  'the-nudge@public-sources.internal.caffiends.app',
  'riffs-fulham',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Brothers'' neighbourhood café and supplier of high-quality beans.

Paraphrased from The Nudge (Magazine, Jan 2023).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/riffs/',
  'Listing: run by two brothers; part neighbourhood café, part morning meeting spot, part supplier of high-quality beans.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'nudge-the-wren',
  'the-nudge@public-sources.internal.caffiends.app',
  'the-wren-queen-victoria-street',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  5::smallint,
  'One of London''s best coffee shops, in a City church.

Paraphrased from The Nudge (Magazine, Jan 2024).',
  'the-nudge',
  'The Nudge',
  'https://thenudge.com/londons-best-coffee-shops/',
  '''London''s best coffee shops'' includes The Wren Coffee, set inside a City church.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'pp-store-street',
  'princesspresso@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2015-01-01'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  3::smallint,
  4::smallint,
  'Never quite blown away by the espresso here.

Paraphrased from Princesspresso (Blog, Jan 2015).',
  'princesspresso',
  'Princesspresso',
  'https://princesspresso.squarespace.com/store-street-espresso',
  'Blog note: never blown away by their espresso extractions.',
  null,
  'inferred',
  0.756,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.643,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'princesspresso-espresso-room',
  'princesspresso@public-sources.internal.caffiends.app',
  'the-espresso-room-bloomsbury',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Espresso scored 9/10 and consistently great over several visits.

Paraphrased from Princesspresso (Blog, Jan 2019).',
  'princesspresso',
  'Princesspresso',
  'https://princesspresso.squarespace.com/the-espresso-room',
  'Blog review: espresso rated 9/10; great every time across repeat visits; house roast or a guest coffee.',
  '9/10 (espresso)',
  'explicit',
  0.838,
  'probable',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.838,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'qub-hannah-output-espresso',
  'qub-student-blog@public-sources.internal.caffiends.app',
  'output-espresso-belfast',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Good coffee and strong food, if a little pricey on a student budget.

Paraphrased from Queen''s University Belfast student blog (University blog, Jan 2023).',
  'qub-student-blog',
  'Queen''s University Belfast student blog',
  'https://www.qub.ac.uk/student-blog/belfast-ni/hannah-best-coffee-shops.html',
  'Student blog on the best coffee shops: strong food and good coffee too, though on the slightly pricier side for a student budget.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.15,"note":"named blogger, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sca-news-coffee-obsessive',
  'sca-news@public-sources.internal.caffiends.app',
  'the-coffee-obsessive-leicester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Picked out in a tour of Leicester''s growing specialty scene.

Paraphrased from SCA News (Specialty Coffee Association) (Trade publication, Jan 2024).',
  'sca-news',
  'SCA News (Specialty Coffee Association)',
  'https://sca.coffee/sca-news/25/issue-14/a-vibrant-developing-scene-jack-mockford-explores-leicester',
  '''A Vibrant, Developing Scene: Jack Mockford Explores Leicester'' features The Coffee Obsessive, whose owner Iqbal found specialty coffee while living in Australia.',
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
  'skinny-2017-bold-street',
  'the-skinny@public-sources.internal.caffiends.app',
  'bold-street-coffee-liverpool',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A winner in The Skinny''s 2017 best-cafés survey for the North.

Paraphrased from The Skinny (Magazine, Jan 2017).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/food-and-drink/survey/the-skinny-food-drink-survey-2017-north-winners',
  'Among the café winners of The Skinny Food and Drink Survey 2017 for the North.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-2017-federal',
  'the-skinny@public-sources.internal.caffiends.app',
  'federal-nicholas-croft',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  4::smallint,
  4::smallint,
  'The North''s best café in The Skinny''s 2017 survey.

Paraphrased from The Skinny (Magazine, Jan 2017).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/food-and-drink/survey/the-skinny-food-drink-survey-2017-north-winners',
  'Won Best Café in The Skinny Food and Drink Survey 2017 (North): an Antipodean Northern Quarter café and brunch spot.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-2017-laynes',
  'the-skinny@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A winner in The Skinny''s 2017 best-cafés survey for the North.

Paraphrased from The Skinny (Magazine, Jan 2017).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/food-and-drink/survey/the-skinny-food-drink-survey-2017-north-winners',
  'Among the café winners of The Skinny Food and Drink Survey 2017 for the North.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-2017-papercup',
  'the-skinny@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  5::smallint,
  4::smallint,
  'One of Scotland''s best cafés, roasting its own coffee.

Paraphrased from The Skinny (Magazine, Jan 2017).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/food-and-drink/survey/edinburgh-glasgow-best-cafes',
  'Named among Scotland''s best cafés in The Skinny Food and Drink Survey 2017; small-batch coffee roasted in-house and wholesaled across the city.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-2026-cairngorm-melville',
  'the-skinny@public-sources.internal.caffiends.app',
  'cairngorm-melville-place',
  'cairngorm-coffee-melville-street',
  '2026-07-16'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Picked for The Skinny''s 2026 Edinburgh coffee guide: house-roasted coffee in a bright corner café.

Paraphrased from The Skinny (Magazine, Jul 2026).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/travel/features/edinburgh-coffee-guide-2026',
  'Guide to Edinburgh''s coffee shops (2026): bright West End corner café serving sweet treats, toasties and coffee from its own roastery.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'skinny-2026-fortitude',
  'the-skinny@public-sources.internal.caffiends.app',
  'fortitude-coffee-hamilton-place',
  null,
  '2026-07-16'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Proper coffee heads behind the bar, per The Skinny''s 2026 Edinburgh guide.

Paraphrased from The Skinny (Magazine, Jul 2026).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/travel/features/edinburgh-coffee-guide-2026',
  'The Skinny Guide to Edinburgh 2026, coffee and cafés: Fortitude''s venues are staffed by proper coffee heads.',
  null,
  'inferred',
  0.721,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.613,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-2026-the-source',
  'the-skinny@public-sources.internal.caffiends.app',
  'the-source-coffee-roasters-edinburgh',
  null,
  '2026-07-16'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  8::smallint,
  5::smallint,
  4::smallint,
  'The place in Edinburgh for unusual, exciting single origins.

Paraphrased from The Skinny (Magazine, Jul 2026).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/travel/features/edinburgh-coffee-guide-2026',
  'Guide to Edinburgh''s coffee shops: The Source is the place to go for unusual and exciting single-origin coffees from around the world.',
  null,
  'inferred',
  0.848,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.721,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'skinny-artisan-roast-2009',
  'the-skinny@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2009-08-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Excellent coffee and staff, at prices that could top £2 a cup in 2009.

Paraphrased from The Skinny (Magazine, Aug 2009).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/festivals/edinburgh-fringe/fest-magazine/artisan-roast',
  'Fest magazine review (2009): praises the coffee and staff; notes prices can top £2 a cup.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'skinny-glasgow-laboratorio',
  'the-skinny@public-sources.internal.caffiends.app',
  'laboratorio-espresso-glasgow',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  7::smallint,
  4::smallint,
  3::smallint,
  'Clean batch brews and cannoli on West Nile Street.

Paraphrased from The Skinny (Magazine, Jan 2023).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/travel/features/the-skinny-guide-to-glasgow-city-centre',
  'The Skinny Guide to Glasgow 2023, city centre: recommended for its cannoli and clean batch brews; few seats, mostly grab-and-go.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-machina-brougham',
  'the-skinny@public-sources.internal.caffiends.app',
  'machina-edinburgh',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  5::smallint,
  4::smallint,
  'One of Edinburgh''s finest coffee bars, with a reputation that has grown since 2013 and earned it a second site.

Paraphrased from The Skinny (Magazine, Jan 2019).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/whats-on/edinburgh/restaurants/machina-espresso',
  'Listing: since opening in 2013, Machina Espresso''s reputation as one of Edinburgh''s finest purveyors of coffee has continued to grow, enough to open a second branch on Nicolson Street.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'skinny-old-town-milkman',
  'the-skinny@public-sources.internal.caffiends.app',
  'milkman-cockburn-street',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Excellent espresso on Cockburn Street.

Paraphrased from The Skinny (Magazine, Jan 2023).',
  'the-skinny',
  'The Skinny',
  'https://www.theskinny.co.uk/travel/features/the-skinny-guide-to-edinburgh-old-town',
  'The Skinny guide to Edinburgh''s Old Town: The Milkman on Cockburn Street recommended for excellent espresso.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sothebys-story-coffee',
  'sothebys-realty-journal@public-sources.internal.caffiends.app',
  'story-coffee-clapham',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'One of Clapham''s best independents, in a calm Scandi-style room.

Paraphrased from Sotheby''s Realty Journal (Estate agent blog, Jan 2023).',
  'sothebys-realty-journal',
  'Sotheby''s Realty Journal',
  'https://sothebysrealty.co.uk/the-journal/best-coffee-clapham',
  '''The Best Independent Coffee Shops in Clapham'': Story Coffee''s Scandinavian-influenced pale wood and foliage feel uncluttered and calming.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-briki',
  'sprudge@public-sources.internal.caffiends.app',
  'briki-exmouth-market',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Briki-brewed Greek coffee done with style: aromatic, intense and full-bodied.

Paraphrased from Sprudge (Coffee magazine, Jan 2016).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/london-ibrik-coffee-with-style-cafe-at-briki-exmouth-market-86354.html',
  'Feature ''London: Ibrik Coffee With Style At Briki Exmouth Market'': the Greek coffee more aromatic and intense than a regular espresso, with full body.',
  null,
  'inferred',
  0.933,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.793,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-cardiff-hard-lines',
  'sprudge@public-sources.internal.caffiends.app',
  'hard-lines-central-market',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Picked for a curated guide to Cardiff coffee.

Paraphrased from Sprudge (Coffee magazine, Jan 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-coffee-guide-to-cardiff-wales-141263.html',
  'Sprudge coffee guide to Cardiff: Hard Lines at Unit 25, Cardiff Central Market.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-cardiff-uncommon-ground',
  'sprudge@public-sources.internal.caffiends.app',
  'uncommon-ground-cardiff',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked for a curated guide to Cardiff coffee.

Paraphrased from Sprudge (Coffee magazine, Jan 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-coffee-guide-to-cardiff-wales-141263.html',
  'Sprudge coffee guide to Cardiff: Uncommon Ground at 10-12 Royal Arcade, Morgan Quarter.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-edinburgh-artisan-roast',
  'sprudge@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Scotland''s specialty pioneer, included in a specialist guide.

Paraphrased from Sprudge (Coffee magazine, Jan 2018).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-guide-to-edinburgh-scotland-138510.html',
  'Sprudge guide to Edinburgh: Artisan Roast credited as Scotland''s first specialty coffee roaster (2007), now running several Edinburgh cafés.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-edinburgh-cairngorm',
  'sprudge@public-sources.internal.caffiends.app',
  'cairngorm-melville-place',
  'cairngorm-coffee-melville-street',
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Included in a specialist guide to Edinburgh coffee.

Paraphrased from Sprudge (Coffee magazine, Jan 2018).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-guide-to-edinburgh-scotland-138510.html',
  'Sprudge guide to Edinburgh: Cairngorm''s two New Town cafés included, the newer one in an old bank building.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-edinburgh-lowdown',
  'sprudge@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Careful, precise brewing in a distraction-free space.

Paraphrased from Sprudge (Coffee magazine, Jan 2022).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/edinburgh-coffee-the-sprudge-guide-191143.html',
  'Edinburgh coffee guide: a distraction-free basement where the baristas focus on careful, precise brewing.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-glasgow-2025-1841',
  'sprudge@public-sources.internal.caffiends.app',
  '1841-glasgow',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Recommended among Glasgow''s West End coffee stops.

Paraphrased from Sprudge (Coffee magazine, Jan 2025).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-glasgow-guide-for-the-2025-glasgow-coffee-festival-244004.html',
  'Glasgow guide for the 2025 coffee festival: 1841 Coffee named in the recommended West End cluster alongside Kaf, Papercup and Ottoman.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-glasgow-2025-ottoman',
  'sprudge@public-sources.internal.caffiends.app',
  'ottoman-coffeehouse-glasgow',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  9::smallint,
  4::smallint,
  5::smallint,
  'A spectacular West End coffeehouse worth the trip.

Paraphrased from Sprudge (Coffee magazine, Jan 2025).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-glasgow-guide-for-the-2025-glasgow-coffee-festival-244004.html',
  'Glasgow guide for the 2025 coffee festival: recommended in the West End cluster, noted for its spectacular interior.',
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
  'sprudge-glasgow-papercup',
  'sprudge@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'A definite West End favourite roasting its own.

Paraphrased from Sprudge (Coffee magazine, Jan 2017).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-guide-to-coffee-in-glasgow-scotland-127091.html',
  'Coffee lover''s guide to Glasgow: a definite local favourite on busy Great Western Road, roasting its own coffee round the corner on Belmont Lane.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-kaffeine-eastcastle',
  'sprudge@public-sources.internal.caffiends.app',
  'kaffeine-eastcastle',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A roomier second Kaffeine, and a pleasant regular haunt.

Paraphrased from Sprudge (Coffee magazine, Jan 2015).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/london-gets-a-second-dose-of-kaffeine-75790.html',
  'Feature ''London Gets A Second Dose Of Kaffeine'': a roomier successor to the cramped original, and quite a pleasant place to frequent.',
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
  'sprudge-leeds-bottega',
  'sprudge@public-sources.internal.caffiends.app',
  'la-bottega-milanese-leeds',
  null,
  '2019-06-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of Leeds'' essential coffee stops.

Paraphrased from Sprudge (Coffee magazine, Jun 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-drinkers-guide-to-leeds-143039.html',
  'Coffee drinker''s guide to Leeds: La Bottega Milanese included among the city''s essential coffee stops.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-leeds-kapow',
  'sprudge@public-sources.internal.caffiends.app',
  'kapow-thorntons-arcade',
  null,
  '2019-06-01'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of Leeds'' recommended coffee stops.

Paraphrased from Sprudge (Coffee magazine, Jun 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-drinkers-guide-to-leeds-143039.html',
  'Coffee drinker''s guide to Leeds: Kapow Coffee included among the city''s recommended stops.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-leeds-laynes',
  'sprudge@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2019-06-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  8::smallint,
  4::smallint,
  4::smallint,
  'An early fixture of Leeds specialty coffee.

Paraphrased from Sprudge (Coffee magazine, Jun 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-drinkers-guide-to-leeds-143039.html',
  'Coffee drinker''s guide to Leeds: Laynes described as an early fixture of the Leeds specialty scene.',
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
  'sprudge-mec-coffee',
  'sprudge@public-sources.internal.caffiends.app',
  'mec-coffee-cardiff',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Beautiful coffee made approachable, with natural wine on the side.

Paraphrased from Sprudge (Coffee magazine, Jan 2022).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/in-cardiff-mec-coffee-offers-accessibly-beautiful-coffee-with-a-splash-of-wine-on-the-side-175522.html',
  'Feature headline: ''In Cardiff, Mec Coffee Offers Accessibly Beautiful Coffee With A Splash Of Wine On The Side''.',
  null,
  'inferred',
  0.873,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.742,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-newcastle-pink-lane',
  'sprudge@public-sources.internal.caffiends.app',
  'pink-lane-coffee-newcastle',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Leads a curated guide to Newcastle''s best cafés.

Paraphrased from Sprudge (Coffee magazine, Jan 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-drinkers-guide-to-newcastle-142877.html',
  'A coffee drinker''s guide to Newcastle: Pink Lane Coffee listed first, at 1 Pink Lane.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sprudge-north-london-esters',
  'sprudge@public-sources.internal.caffiends.app',
  'esters-stoke-newington',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Outstanding coffee and a singular brunch: one of London''s best cafés, full stop.

Paraphrased from Sprudge (Coffee magazine, Jan 2022).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-guide-to-coffee-in-north-london-184822.html',
  'Guide excerpt: Esters''s outstanding coffee and singular approach to brunch make it one of London''s best cafés, full stop.',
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
  'sprudge-sheffield-steam-yard',
  'sprudge@public-sources.internal.caffiends.app',
  'steam-yard-sheffield',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of Sprudge''s picks for coffee in Sheffield.

Paraphrased from Sprudge (Coffee magazine, Jan 2019).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-drinkers-guide-to-sheffield-england-144188.html',
  'Included in Sprudge''s coffee drinker''s guide to Sheffield.',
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
  'sprudge-south-london-nola',
  'sprudge@public-sources.internal.caffiends.app',
  'nola-peckham',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Chosen for a curated guide to south London''s most distinctive cafés.

Paraphrased from Sprudge (Coffee magazine, Jan 2023).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/the-sprudge-guide-to-coffee-in-south-london-192456.html',
  'Sprudge guide to coffee in south London (celebrating cafés that resist the homogenous specialty look): Nola at 224 Rye Lane.',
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
  'sprudge-sw-full-court-press',
  'sprudge@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Tasting flights that show one coffee several ways.

Paraphrased from Sprudge (Coffee magazine, Jan 2015).',
  'sprudge',
  'Sprudge',
  'https://sprudge.com/a-coffee-lovers-guide-to-southwest-england-bath-bristol-and-exeter-76405.html',
  'Coffee lover''s guide to Southwest England: Full Court Press on Broad Street, whose tasting sets serve one coffee two, three or four ways (espresso, with milk, filter, cold brew).',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'spurtle-artisan-roast',
  'broughton-spurtle@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'Warmer and more pub-like than the minimalist competition, with consistent coffee at a high price.

Paraphrased from The Broughton Spurtle (Local news, Jan 2020).',
  'broughton-spurtle',
  'The Broughton Spurtle',
  'https://broughtonspurtle.org.uk/news/vibes-tribes-and-broughton-street-brew',
  'Feature ''Vibes, tribes and Broughton Street brew'': a warmer, old-fashioned-pub vibe than the minimalist competition; coffee quality consistent; espresso pricing high.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sqm-bold-street-coffee',
  'squaremeal@public-sources.internal.caffiends.app',
  'bold-street-coffee-liverpool',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'A Liverpool city-centre institution since 2010.

Paraphrased from SquareMeal (Restaurant guide, Jan 2020).',
  'squaremeal',
  'SquareMeal',
  'https://www.squaremeal.co.uk/restaurants/bold-street-coffee_24689',
  'Listing: a city-centre institution since opening in 2010.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'sqm-kember-jones',
  'squaremeal@public-sources.internal.caffiends.app',
  'kember-jones-glasgow',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'The signature espresso blend is very good.

Paraphrased from SquareMeal (Restaurant guide, Jan 2019).',
  'squaremeal',
  'SquareMeal',
  'https://www.squaremeal.co.uk/restaurants/kember-jones_1217',
  'Review: the signature espresso-blend coffee is very good too.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'srj-brickwood-clapham',
  'sothebys-realty-journal@public-sources.internal.caffiends.app',
  'brickwood-clapham',
  'brickwood-coffee-clapham',
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Robust, well-crafted coffee; go midweek to avoid the weekend crush.

Paraphrased from Sotheby''s Realty Journal (Estate agent blog, Jan 2025).',
  'sothebys-realty-journal',
  'Sotheby''s Realty Journal',
  'https://sothebysrealty.co.uk/the-journal/best-coffee-clapham',
  '''The Best Independent Coffee Shops in Clapham'': coffee robust and well-crafted; midweek quieter than weekends.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'tab-bristol-2026-dareshack',
  'the-tab@public-sources.internal.caffiends.app',
  'dareshack-wine-street',
  null,
  '2026-02-13'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  3::smallint,
  4::smallint,
  'Tasty coffee and a good room, but small portions for the money: 3/5 coffee, 4/5 atmosphere.

Paraphrased from The Tab (Student news site, Feb 2026).',
  'the-tab',
  'The Tab',
  'https://thetab.com/2026/02/13/we-tried-the-four-bristol-coffee-shops-named-best-in-the-uk-to-see-if-they-were-worth-the-hype',
  'The Bristol Tab (Feb 2026): Dareshack scored 3/5 for coffee and 4/5 for atmosphere (espresso £3); coffee and matcha delicious but portions small for the price.',
  'Coffee 3/5, atmosphere 4/5',
  'explicit',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.908,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'tab-bristol-2026-greytone',
  'the-tab@public-sources.internal.caffiends.app',
  'greytone-bristol',
  'greytone-coffee-bristol',
  '2026-02-13'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A hidden gem for specialty coffee.

Paraphrased from The Tab (Student news site, Feb 2026).',
  'the-tab',
  'The Tab',
  'https://thetab.com/2026/02/13/we-tried-the-four-bristol-coffee-shops-named-best-in-the-uk-to-see-if-they-were-worth-the-hype',
  'The Bristol Tab (Feb 2026): Greytone described as a hidden gem about ten minutes'' walk from Wogan, known for its specialty coffee.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'tab-bristol-2026-sweven',
  'the-tab@public-sources.internal.caffiends.app',
  'sweven-north-street',
  'sweven-bristol',
  '2026-02-13'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Top coffee score of Bristol''s four national picks: 5/5 for the coffee, 3/5 for the room.

Paraphrased from The Tab (Student news site, Feb 2026).',
  'the-tab',
  'The Tab',
  'https://thetab.com/2026/02/13/we-tried-the-four-bristol-coffee-shops-named-best-in-the-uk-to-see-if-they-were-worth-the-hype',
  'The Bristol Tab (Feb 2026) tried the four Bristol cafés on the national 2026 list: Sweven scored 5/5 for coffee (espresso £3.50) and 3/5 for atmosphere.',
  'Coffee 5/5, atmosphere 3/5',
  'explicit',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.908,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'tab-bristol-2026-wogan',
  'the-tab@public-sources.internal.caffiends.app',
  'wogan-clement-street',
  null,
  '2026-02-13'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'The writer''s favourite of Bristol''s four national picks, roasting in-house since 1970.

Paraphrased from The Tab (Student news site, Feb 2026).',
  'the-tab',
  'The Tab',
  'https://thetab.com/2026/02/13/we-tried-the-four-bristol-coffee-shops-named-best-in-the-uk-to-see-if-they-were-worth-the-hype',
  'The Bristol Tab (Feb 2026): Wogan, tucked behind Cabot Circus with a family-run in-house roastery since 1970, was the writer''s personal favourite of the four.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'tab-steam-yard-2017',
  'the-tab@public-sources.internal.caffiends.app',
  'steam-yard-sheffield',
  null,
  '2017-02-27'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Argued to be the best coffee shop in Sheffield.

Paraphrased from The Tab (Student news site, Feb 2017).',
  'the-tab',
  'The Tab',
  'https://thetab.com/2017/02/27/steamyard-best-coffee-shop-sheffield-sheffield-21219',
  'Headline: ''Why Steam Yard is the best coffee shop in Sheffield''.',
  null,
  'inferred',
  0.863,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.734,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'tandl-dropshot',
  'time-and-leisure@public-sources.internal.caffiends.app',
  'dropshot-wimbledon-park',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of Wimbledon''s best: specialty coffee, warm welcome, good brunch.

Paraphrased from Time & Leisure (Magazine, Jan 2024).',
  'time-and-leisure',
  'Time & Leisure',
  'https://www.timeandleisure.co.uk/?p=156810',
  '''15 of the best cafés and coffee shops in Wimbledon'': an independent specialty coffee shop and eatery set apart by its warm, welcoming atmosphere and brunches.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'tcl-attendant',
  'the-city-lane@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'Quality coffee and food in one of London''s most unusual rooms. A must, though it is tiny and crowds up fast.

Paraphrased from The City Lane (Blog, Jan 2016).',
  'the-city-lane',
  'The City Lane',
  'https://thecitylane.com/?p=15360',
  'Review: ''quality coffee and food in one of London''s most unique spaces makes it a must visit''; very small, crowded at busy times.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'telegraph-top10-kaffeine',
  'the-telegraph@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2025-08-27'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named among London''s ten best coffee shops by the Telegraph.

Paraphrased from The Telegraph (Newspaper, Aug 2025).',
  'the-telegraph',
  'The Telegraph',
  'https://www.timeout.com/london/news/the-10-best-coffee-shops-in-london-according-to-the-telegraph-082725',
  'The Telegraph''s ten best coffee shops in London, as reported by Time Out: Kaffeine is on the list (branch not named in the excerpt).',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Seen via Time Out''s report of the Telegraph list.'
);
select public._public_import_review(
  'telegraph-top10-monmouth',
  'the-telegraph@public-sources.internal.caffiends.app',
  'monmouth-borough',
  'monmouth-coffee-borough',
  '2025-08-27'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Named among London''s ten best coffee shops by the Telegraph.

Paraphrased from The Telegraph (Newspaper, Aug 2025).',
  'the-telegraph',
  'The Telegraph',
  'https://www.timeout.com/london/news/the-10-best-coffee-shops-in-london-according-to-the-telegraph-082725',
  'The Telegraph''s ten best coffee shops in London, as reported by Time Out: Monmouth Coffee is on the list (branch not named in the excerpt).',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Seen via Time Out''s report of the Telegraph list.'
);
select public._public_import_review(
  'telegraph-top10-nagare',
  'the-telegraph@public-sources.internal.caffiends.app',
  'nagare-spitalfields',
  null,
  '2025-08-27'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Named among London''s ten best coffee shops by the Telegraph.

Paraphrased from The Telegraph (Newspaper, Aug 2025).',
  'the-telegraph',
  'The Telegraph',
  'https://www.timeout.com/london/news/the-10-best-coffee-shops-in-london-according-to-the-telegraph-082725',
  'The Telegraph''s ten best coffee shops in London, as reported by Time Out: Nagare is on the list.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Seen via Time Out''s report of the Telegraph list.'
);
select public._public_import_review(
  'telegraph-top10-prufrock',
  'the-telegraph@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2025-08-27'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Named among London''s ten best coffee shops by the Telegraph.

Paraphrased from The Telegraph (Newspaper, Aug 2025).',
  'the-telegraph',
  'The Telegraph',
  'https://www.timeout.com/london/news/the-10-best-coffee-shops-in-london-according-to-the-telegraph-082725',
  'The Telegraph''s ten best coffee shops in London, as reported by Time Out: Prufrock Coffee is on the list.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  'Seen via Time Out''s report of the Telegraph list.'
);
select public._public_import_review(
  'telegraph-top10-qima',
  'the-telegraph@public-sources.internal.caffiends.app',
  'qima-cafe-warren-street',
  null,
  '2025-08-27'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Named among London''s ten best coffee shops by the Telegraph.

Paraphrased from The Telegraph (Newspaper, Aug 2025).',
  'the-telegraph',
  'The Telegraph',
  'https://www.timeout.com/london/news/the-10-best-coffee-shops-in-london-according-to-the-telegraph-082725',
  'The Telegraph''s ten best coffee shops in London, as reported by Time Out: Qima Café is on the list (branch not named in the excerpt).',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Seen via Time Out''s report of the Telegraph list.'
);
select public._public_import_review(
  'tg-bar-italia-2016',
  'travel-gourmet@public-sources.internal.caffiends.app',
  'bar-italia-soho',
  null,
  '2016-04-22'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'The coffee is the point. Not London''s cheapest espresso, but well worth the money.

Paraphrased from Travel Gourmet (Blog, Apr 2016).',
  'travel-gourmet',
  'Travel Gourmet',
  'https://travel-gourmet.com/2016/04/22/cafe-review-bar-italia-soho-london/',
  'Café review: ''What is so special about Bar Italia is the coffee''; not the cheapest espresso in London, ''but you very definitely get your money''s worth''.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'thatsup-calico',
  'thatsup@public-sources.internal.caffiends.app',
  'calico-waterloo',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  5::smallint,
  'A calm, warm-wood refuge from the Waterloo crowds, with soft lighting and a tidy pastry counter.

Paraphrased from Thatsup (City guide, Jan 2025).',
  'thatsup',
  'Thatsup',
  'https://thatsup.co.uk/london/guide/the-best-cafes-in-waterloo',
  'Best cafés in Waterloo guide: a calm little coffee shop with warm wood, soft lighting and a neat counter of pastries; a zen-like haven away from Waterloo''s bustle.',
  null,
  'inferred',
  0.848,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.721,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'thatsup-special-guests',
  'thatsup@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'A café for people who take their coffee seriously, run by a two-time UK Barista Championship competitor. Small, so it gets crowded at peak times.

Paraphrased from Thatsup (City guide, Jan 2025).',
  'thatsup',
  'Thatsup',
  'https://thatsup.co.uk/london/cafe/special-guests',
  'Listing: run by a two-time UK Barista Championship competitor, ''a coffee shop primarily for people who are serious about their java''; small and can get crowded.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'tnt-shoreditch-grind',
  'tnt-magazine@public-sources.internal.caffiends.app',
  'shoreditch-grind',
  null,
  '2012-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Verdict: look no further for the perfect flat white.

Paraphrased from TNT Magazine (Magazine, Jan 2012).',
  'tnt-magazine',
  'TNT Magazine',
  'https://www.tntmagazine.com/archive/shoreditch-grind-old-st-coffee-shop-review',
  'Review: a go-to for flat whites; the roaster is kept secret but the blend is made exclusively for Shoreditch Grind. Verdict: look no further for your perfect flat white.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-13th-floor-coffee',
  'time-out@public-sources.internal.caffiends.app',
  '13th-floor-coffee-stoke-newington',
  null,
  '2022-01-01'::date,
  'pilgrimage'::public.review_bucket,
  33000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A brisk but potent specialty coffee menu from a horsebox by St Mary''s Church.

Paraphrased from Time Out (Magazine, Jan 2022).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/13th-floor-coffee',
  'Listing: a permanent pitch in a converted horsebox outside St Mary''s Church serving a brisk but potent menu of specialty coffee and baked treats; from the team behind End of the Road festival.',
  null,
  'inferred',
  0.783,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.666,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date. Listing gives the church address rather than the venue record''s street number.'
);
select public._public_import_review(
  'to-allpress-redchurch',
  'time-out@public-sources.internal.caffiends.app',
  'allpress-shoreditch',
  'allpress-espresso-shoreditch',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  34000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Unhurried, with lovely service. Go for the brewed coffee, which outshines the espresso.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/allpress-espresso',
  'Listing: unhurried atmosphere and lovely service; the brewed coffee is the standout, more so than the espresso.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-association-creechurch',
  'time-out@public-sources.internal.caffiends.app',
  'association-coffee-creechurch',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  14000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A citrussy, punchy espresso in a backstreet bar near the Gherkin.

Paraphrased from Time Out (Magazine, Jan 2014).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/the-association',
  'Review, 4 out of 5 stars: backstreet coffee shop near the Gherkin with a citrussy, strong espresso and Portuguese custard tarts.',
  '4/5',
  'explicit',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.888,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-attendant',
  'time-out@public-sources.internal.caffiends.app',
  'attendant-fitzrovia',
  'attendant-coffee-fitzrovia',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  7000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Top of Time Out''s London cafés list at the time: a great spot in a converted Victorian loo.

Paraphrased from Time Out (Magazine, Jan 2020).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/attendant',
  'Page headed ''1. Best cafes and coffee shops in London, Attendant''; calls it a great place, with Brazilian natural coffee roasted by Saint Espresso.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Roaster stated as Saint Espresso; the venue now roasts as Attendant. Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-bad-coffee',
  'time-out@public-sources.internal.caffiends.app',
  'bad-coffee-hackney-wick',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  15000,
  9::smallint,
  4::smallint,
  4::smallint,
  'A fun, genuinely good micro-roastery and espresso bar in Hackney Wick.

Paraphrased from Time Out (Magazine, Jan 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/bad-coffee',
  'Review: a fun, and good, yellow-hued roastery and espresso bar; beans sold on site; also in the 2026 best coffee shops guide.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-bar-italia-2026-award',
  'time-out@public-sources.internal.caffiends.app',
  'bar-italia-soho',
  null,
  '2026-04-13'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Named Britain''s best Italian-style caffè for 2026, still pulling espresso on its vintage Gaggia.

Paraphrased from Time Out (Magazine, Apr 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/news/this-iconic-london-coffee-bar-is-the-best-caffe-in-britain-according-to-the-2026-italian-awards-041326',
  'Headline: ''This iconic London coffee bar is the best caffè in Britain, according to the 2026 Italian awards''; Bar Italia topped the list of best Italian coffee spots.',
  null,
  'inferred',
  0.925,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.786,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-bham-six-eight-kafe',
  'time-out@public-sources.internal.caffiends.app',
  'six-eight-kafe-millennium-point',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  16000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Coffee made to be savoured, with some of the city''s best cake.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/birmingham/restaurants-and-cafes/6-8-kafe',
  'Listing: the coffee at this indie café is made to be savoured, and the chocolate Guinness cake is among the city''s best; notes the second venue at Millennium Point.',
  null,
  'inferred',
  0.843,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.717,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-brew-lab',
  'time-out@public-sources.internal.caffiends.app',
  'brew-lab-edinburgh',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  17000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Serious about the science of brewing, with strong filter and espresso.

Paraphrased from Time Out (Magazine, Jan 2014).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/edinburgh/restaurants-and-cafes/brew-lab',
  'Listing: a likely candidate for cracking the science of a great cup; praises the filter coffees and espresso blends.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-brighton-bond-st',
  'time-out@public-sources.internal.caffiends.app',
  'bond-st-coffee-brighton',
  null,
  '2024-06-01'::date,
  'pilgrimage'::public.review_bucket,
  18000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of Brighton''s best coffee shops, per a local''s pick.

Paraphrased from Time Out (Magazine, Jun 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/brighton/restaurants/best-coffee-shops-in-brighton',
  'Included in the 15 best coffee shops in Brighton, picked by a local.',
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
  'to-briki',
  'time-out@public-sources.internal.caffiends.app',
  'briki-exmouth-market',
  null,
  '2017-01-01'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  4::smallint,
  2::smallint,
  'A cramped Greek café-deli; good for coffee and cake to take away.

Paraphrased from Time Out (Magazine, Jan 2017).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/briki',
  '3/5 stars. Mediterranean café-deli serving sustainable coffee, green juices, Greek specialities and plenty of cake; densely packed, so you may want takeaway.',
  '3/5',
  'explicit',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.888,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-brunch-idle-hands',
  'time-out@public-sources.internal.caffiends.app',
  'idle-hands-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  19000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Singled out for its flat whites: affordable and friendly.

Paraphrased from Time Out (Magazine, Jan 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/manchester/restaurants/best-breakfasts-and-brunches-in-manchester',
  'Best breakfasts and brunches guide: Idle Hands picked as a standout for flat whites; affordable and friendly.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-cambridge-hot-numbers',
  'time-out@public-sources.internal.caffiends.app',
  'hot-numbers-gwydir-street',
  null,
  '2026-08-01'::date,
  'pilgrimage'::public.review_bucket,
  8000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Across-the-board quality that outstrips the rest of Cambridge.

Paraphrased from Time Out (Magazine, Aug 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/england/things-to-do/best-things-to-do-in-cambridge',
  'Cambridge guide: for coffee, Hot Numbers'' across-the-board quality outstrips all its rivals.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-caravan-kings-cross',
  'time-out@public-sources.internal.caffiends.app',
  'caravan-kings-cross',
  'caravan-coffee-kings-cross',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  20000,
  9::smallint,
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
  'to-catalyst',
  'time-out@public-sources.internal.caffiends.app',
  'catalyst-grays-inn-road',
  'catalyst-coffee-holborn',
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  21000,
  9::smallint,
  5::smallint,
  4::smallint,
  'A Scandi-style room built around the coffee, with the roaster on view through a glass floor. The cups live up to the setting.

Paraphrased from Time Out (Magazine, Jan 2019).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/catalyst',
  '4/5 stars. Scandi-style space with the roaster in the basement, visible through a glass floor; coffee is clearly the focus.',
  '4/5',
  'explicit',
  0.963,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.963,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-climpson-indie-2025',
  'time-out@public-sources.internal.caffiends.app',
  'climpsons-broadway',
  'climpson-and-sons-broadway-market',
  '2025-01-27'::date,
  'pilgrimage'::public.review_bucket,
  22000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Picked among London''s best independents: a long-running community fixture on Broadway Market.

Paraphrased from Time Out (Magazine, Jan 2025).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/news/londons-best-independent-coffee-shops-chosen-by-an-expert-012725',
  'Expert-chosen best independent coffee shops: Climpson & Sons at 67 Broadway Market, described as a community place with a long history.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-cottonrake',
  'time-out@public-sources.internal.caffiends.app',
  'cottonrake-bakery-glasgow',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  23000,
  9::smallint,
  4::smallint,
  3::smallint,
  'Tiny, but the great pastries and coffee keep the takeaway queue going.

Paraphrased from Time Out (Magazine, Jan 2018).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/glasgow/restaurants-and-cafes/cottonrake',
  'Review rated 4/5: small, but great pastries and coffee make it a popular takeaway.',
  '4/5',
  'explicit',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.858,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-curators-cullum-street',
  'time-out@public-sources.internal.caffiends.app',
  'curators-fenchurch',
  null,
  '2014-01-01'::date,
  'pilgrimage'::public.review_bucket,
  24000,
  9::smallint,
  4::smallint,
  3::smallint,
  'A tiny City treasure, busy with takeaway regulars despite minimal seating.

Paraphrased from Time Out (Magazine, Jan 2014).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/curators-coffee-studio',
  'Review: seats perhaps six and isn''t strong on comfort, but a steady stream of City workers keeps this tiny treasure busy with takeaway orders.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-dcsa-leather-lane',
  'time-out@public-sources.internal.caffiends.app',
  'department-leather-lane',
  'department-of-coffee-leather-lane',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  45000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Packed on weekdays, relaxed at weekends. Cups are not always warmed, a small lapse that does not stop the reviewer coming back.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://timeout.com/london/restaurants/department-of-coffee-social-affairs',
  'Very busy on weekdays, relaxed at weekends. A later search excerpt adds that staff sometimes fail to warm the cups, though that does not keep the reviewer away.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Several listings mark the Leather Lane site permanently closed.'
);
select public._public_import_review(
  'to-edinburgh-artisan-roast',
  'time-out@public-sources.internal.caffiends.app',
  'artisan-roast-broughton',
  null,
  '2024-06-01'::date,
  'pilgrimage'::public.review_bucket,
  25000,
  8::smallint,
  4::smallint,
  4::smallint,
  'One of Edinburgh''s best coffee shops, per a city list.

Paraphrased from Time Out (Magazine, Jun 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/edinburgh/restaurants/the-best-coffee-shops-and-cafes-in-edinburgh',
  'Included in the best coffee shops and cafés in Edinburgh list; the entry covers the Artisan Roast group, which runs several shops across the city.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-edinburgh-lowdown',
  'time-out@public-sources.internal.caffiends.app',
  'lowdown-george-street',
  'lowdown-edinburgh',
  '2024-06-01'::date,
  'pilgrimage'::public.review_bucket,
  9000,
  9::smallint,
  5::smallint,
  4::smallint,
  'One of Edinburgh''s best coffee shops, in a George Street basement.

Paraphrased from Time Out (Magazine, Jun 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/edinburgh/restaurants/the-best-coffee-shops-and-cafes-in-edinburgh',
  'Included in the best coffee shops and cafés in Edinburgh list: the basement café on George Street.',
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
  'to-ezra-gil',
  'time-out@public-sources.internal.caffiends.app',
  'ezra-gil-hilton-street',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  26000,
  8::smallint,
  4::smallint,
  5::smallint,
  'Good coffee, served without fuss, in a big airy room with plenty of seats.

Paraphrased from Time Out (Magazine, Jan 2017).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/manchester/restaurants/ezra-gil',
  '4/5 stars. One of the Northern Quarter''s newer cafés; praises the coffee and the large, airy space with plenty of seating; coffee served without pretension.',
  '4/5',
  'explicit',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.888,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-faculty',
  'time-out@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  35000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Coffee-first café on Square Mile beans, keen to share what it knows.

Paraphrased from Time Out (Magazine, Jan 2015).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/birmingham/restaurants-and-cafes/faculty-coffee',
  'Listing: coffee-focused café serving Square Mile coffee and homemade treats, aiming to teach customers about coffee.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-flat-white-soho',
  'time-out@public-sources.internal.caffiends.app',
  'flat-white-soho',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  36000,
  8::smallint,
  4::smallint,
  3::smallint,
  'The small, dim room that helped start London''s Antipodean coffee wave in 2005. Cramped at peak, lovely when quiet or with a seat outside.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/flat-white',
  'Listing: a small, dimly lit room that helped establish Antipodean coffee culture in London when it opened in 2005; cramped when busy, pleasant at quieter times, especially with an outside seat.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-full-court-press',
  'time-out@public-sources.internal.caffiends.app',
  'full-court-press-bristol',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Top marks: a rotating list of complex coffees for serious drinkers, from one of the cafés that started Bristol''s coffee revolution.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/bristol/restaurants/full-court-press',
  '5/5 stars. A rotating menu of complex coffees aimed at serious coffee drinkers; opened in 2012 and, with Small St. Espresso, helped usher in Bristol''s coffee revolution.',
  '5/5',
  'explicit',
  0.963,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.963,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-gibsons',
  'time-out@public-sources.internal.caffiends.app',
  'gibsons-penton-street',
  null,
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  37000,
  8::smallint,
  4::smallint,
  3::smallint,
  'Tiny Aussie-style café with a smooth, fruity flat white and good toasties.

Paraphrased from Time Out (Magazine, Jan 2020).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/gibsons',
  'Review: small terracotta Aussie-inspired shop, seven seats; flat white smooth and fruity; good sourdough toasties.',
  null,
  'inferred',
  0.903,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-guide-2026-batch-baby',
  'time-out@public-sources.internal.caffiends.app',
  'batch-baby-de-beauvoir',
  null,
  '2026-09-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named Time Out''s best coffee shop in east London for 2026.

Paraphrased from Time Out (Magazine, Sep 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/londons-best-coffee-shops',
  'London''s best coffee shops (updated September 2026): Batch Baby named best in east London.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-guide-2026-nola',
  'time-out@public-sources.internal.caffiends.app',
  'nola-peckham',
  null,
  '2026-09-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Named Time Out''s best coffee shop in south London for 2026.

Paraphrased from Time Out (Magazine, Sep 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/londons-best-coffee-shops',
  'London''s best coffee shops (updated September 2026): Nola named best in south London.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-guide-2026-rua',
  'time-out@public-sources.internal.caffiends.app',
  'rua-holloway-road',
  null,
  '2026-09-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Named Time Out''s best coffee shop in north London for 2026.

Paraphrased from Time Out (Magazine, Sep 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/londons-best-coffee-shops',
  'London''s best coffee shops (updated September 2026): Rua named best in north London.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-high-street-flat-whites-pret',
  'time-out@public-sources.internal.caffiends.app',
  'pret-a-manger-victoria',
  null,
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
  'to-kaffeine-eastcastle-branch',
  'time-out@public-sources.internal.caffiends.app',
  'kaffeine-eastcastle',
  null,
  '2015-01-01'::date,
  'detour'::public.review_bucket,
  2000,
  6::smallint,
  4::smallint,
  3::smallint,
  'Same high standards as the original, let down only by uncomfortable stools.

Paraphrased from Time Out (Magazine, Jan 2015).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/kaffeine-eastcastle-street',
  'Review by James French, 3 out of 5 stars: food and standards match the Great Titchfield Street original; the high stools are uncomfortable; otherwise still a class act.',
  '3/5',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-kember-jones',
  'time-out@public-sources.internal.caffiends.app',
  'kember-jones-glasgow',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  27000,
  8::smallint,
  4::smallint,
  4::smallint,
  'A high-end café-bakery with its own roast. Expensive across the board, but worth it.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/glasgow/restaurants-and-cafes/kember-and-jones',
  '4/5 stars. High-end café and bakery: platters of meat and cheese, cakes and home-roasted coffee; prices steep on pretty much everything, ''but you get what you pay for''.',
  '4/5',
  'explicit',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.888,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-laynes-espresso',
  'time-out@public-sources.internal.caffiends.app',
  'laynes-espresso-leeds',
  'laynes-espresso',
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  3::smallint,
  'Top marks: a small, minimal room, but excellent coffee.

Paraphrased from Time Out (Magazine, Jan 2017).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/leeds/restaurants-and-cafes/laynes-espresso',
  '5/5 stars. ''The decor may be minimal and the space small, but the coffee is excellent''; house espresso roasted in London.',
  '5/5',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-leeds-bottega-milanese',
  'time-out@public-sources.internal.caffiends.app',
  'la-bottega-milanese-leeds',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  38000,
  8::smallint,
  4::smallint,
  4::smallint,
  'House blend and seasonal beans, with a split-shot espresso-and-cappuccino tray.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/leeds/restaurants-and-cafes/la-bottega-milanese',
  'Listing: house blend plus seasonal beans; a split-shot tasting tray of one espresso and one cappuccino, and an affogato.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-london-best-rosslyn',
  'time-out@public-sources.internal.caffiends.app',
  'rosslyn-coffee-london-wall',
  null,
  '2026-09-01'::date,
  'pilgrimage'::public.review_bucket,
  10000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Specialty coffee with charm, one of London''s best.

Paraphrased from Time Out (Magazine, Sep 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/londons-best-coffee-shops',
  'Number 11 of the 28 best coffee shops in London: specialty coffee with charm from an Australian-Irish team with outlets across the City.',
  null,
  'inferred',
  0.791,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.075,"note":"venue branch unverified; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.672,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-manchester-siop-shop',
  'time-out@public-sources.internal.caffiends.app',
  'siop-shop-manchester',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  11000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Great doughnuts and a stonking coffee selection.

Paraphrased from Time Out (Magazine, Jan 2024).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/manchester/restaurants/the-best-coffee-shops-and-cafes-in-manchester',
  'Ninth in the best coffee shops and cafés in Manchester list: homemade doughnuts plus a stonking coffee selection to explore.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-monmouth-borough',
  'time-out@public-sources.internal.caffiends.app',
  'monmouth-borough',
  'monmouth-coffee-borough',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  28000,
  8::smallint,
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
  'to-mrs-athas',
  'time-out@public-sources.internal.caffiends.app',
  'mrs-athas-leeds',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  39000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Best known as an independent coffee haunt, with some of the city''s finest breakfasts too.

Paraphrased from Time Out (Magazine, Jan 2017).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/leeds/restaurants-and-cafes/mrs-athas',
  '''It may be primarily known as an independent coffee haunt, but Mrs Atha''s dishes up some of the finest breakfasts in the city''; behind House of Fraser off Briggate.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-north-tea-power-flat-white',
  'time-out@public-sources.internal.caffiends.app',
  'north-tea-power-mcr',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  29000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Picked as one of Manchester''s best flat whites.

Paraphrased from Time Out (Magazine, Jan 2015).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/manchester/blog/the-best-flat-whites-in-manchester',
  'Time Out blog ''The best flat whites in Manchester'' includes North Tea Power in the Northern Quarter.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-notes-st-martins-lane',
  'time-out@public-sources.internal.caffiends.app',
  'notes-coffee-covent-garden',
  null,
  '2015-01-01'::date,
  'detour'::public.review_bucket,
  3000,
  6::smallint,
  3::smallint,
  4::smallint,
  'Popular, attractive stop for coffee and lunch near Trafalgar Square.

Paraphrased from Time Out (Magazine, Jan 2015).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/notes',
  'Review, 3 out of 5 stars: a popular and attractive spot for coffee, lunch and snacks close to Trafalgar Square and the Coliseum.',
  '3/5',
  'explicit',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.888,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-nude-hanbury',
  'time-out@public-sources.internal.caffiends.app',
  'nude-spitalfields',
  'nude-espresso-spitalfields',
  '2016-01-01'::date,
  'detour'::public.review_bucket,
  4000,
  5::smallint,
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
  'to-old-crown-coffee-club',
  'time-out@public-sources.internal.caffiends.app',
  'old-crown-coffee-club',
  null,
  '2018-01-01'::date,
  'pilgrimage'::public.review_bucket,
  30000,
  8::smallint,
  4::smallint,
  4::smallint,
  'Quirky hut beside an ancient pub, selling some of the city''s best coffee.

Paraphrased from Time Out (Magazine, Jan 2018).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/birmingham/restaurants/old-crown-coffee-club',
  'Review: one of the quirkiest spots in town, selling some of the best coffee; own entrance apart from the pub; opens early on weekdays.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-omotesando',
  'time-out@public-sources.internal.caffiends.app',
  'omotesando-koffee-fitzrovia',
  null,
  '2019-01-01'::date,
  'pilgrimage'::public.review_bucket,
  40000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A polished Japanese café: great iced cappuccino and the signature custard cube.

Paraphrased from Time Out (Magazine, Jan 2019).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/omotesando-koffee',
  'Review: iced cappuccino a summer favourite, matcha latte for winter; recommends the kashi custard cube.',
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
  'to-ozone-leonard-street',
  'time-out@public-sources.internal.caffiends.app',
  'ozone-shoreditch',
  'ozone-coffee-roasters-shoreditch',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  46000,
  7::smallint,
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
  'to-papercup',
  'time-out@public-sources.internal.caffiends.app',
  'papercup-glasgow',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  31000,
  8::smallint,
  5::smallint,
  3::smallint,
  'A shop for die-hard coffee fans: own-roasted beans by the bag, and masterclasses too.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/glasgow/restaurants-and-cafes/papercup',
  '4/5 stars. ''A coffee shop for die-hard java addicts'', selling its own-roasted beans by the bag and running coffee masterclasses.',
  '4/5',
  'explicit',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.918,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-popular-local-2026-neighbourhood',
  'time-out@public-sources.internal.caffiends.app',
  'neighbourhood-cafe-belfast',
  null,
  '2026-08-13'::date,
  'pilgrimage'::public.review_bucket,
  12000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Ranked the UK''s most popular independent coffee shop in a 2026 data-led list; batch and hand brew on offer.

Paraphrased from Time Out (Magazine, Aug 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/uk/news/most-popular-local-coffee-shops-2026-081326',
  'Time Out (Aug 2026): Neighbourhood Café ranked first in a UK list of most popular independent coffee shops built from Google ratings, review counts, search interest and Instagram following; serves batch and hand brew alongside the classics.',
  null,
  'inferred',
  0.866,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.736,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'to-prufrock',
  'time-out@public-sources.internal.caffiends.app',
  'prufrock-coffee',
  'prufrock-coffee-leather-lane',
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  32000,
  8::smallint,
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
  'to-rosslyn',
  'time-out@public-sources.internal.caffiends.app',
  'rosslyn-queen-victoria-street',
  'rosslyn-coffee-queen-victoria',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  41000,
  7::smallint,
  4::smallint,
  3::smallint,
  'The City''s go-to for a quality cortado on the way to a meeting.

Paraphrased from Time Out (Magazine, Jan 2020).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/rosslyn-coffee',
  'Review: the place to go for a cortado before a big business meeting.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-small-st-bristol',
  'time-out@public-sources.internal.caffiends.app',
  'small-street-bristol',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  42000,
  7::smallint,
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
  'to-store-street',
  'time-out@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2020-01-01'::date,
  'pilgrimage'::public.review_bucket,
  13000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Outstanding espresso and a superb flat white, mostly on Square Mile beans.

Paraphrased from Time Out (Magazine, Jan 2020).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/store-street-espresso',
  'Review: espresso ''possibly the best we''ve had all year''; flat white a triumph; beans mostly Square Mile.',
  null,
  'inferred',
  0.903,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.768,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-trove',
  'time-out@public-sources.internal.caffiends.app',
  'trove-levenshulme',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  43000,
  7::smallint,
  4::smallint,
  4::smallint,
  'A bakery where the coffee is no afterthought: Has Bean on the machine and local Passion Fruit beans on the shelf.

Paraphrased from Time Out (Magazine, Jan 2016).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/manchester/restaurants-and-cafes/trove',
  'Listing: uses Has Bean coffee and stocks Manchester roaster Passion Fruit; ''coffee isn''t an afterthought''. Named in Time Out''s best Manchester coffee shops list as the café-bakery that changed the city''s coffee game.',
  null,
  'inferred',
  0.888,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.755,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'to-workshop-belgravia',
  'time-out@public-sources.internal.caffiends.app',
  'workshop-coffee-belgravia',
  null,
  '2026-03-01'::date,
  'pilgrimage'::public.review_bucket,
  44000,
  7::smallint,
  4::smallint,
  4::smallint,
  'Polished new Workshop café with a pour-over menu that changes monthly.

Paraphrased from Time Out (Magazine, Mar 2026).',
  'time-out',
  'Time Out',
  'https://www.timeout.com/london/restaurants/workshop-cafe-academy',
  'Listing: a polished coffee spot with a monthly-changing pour-over menu, cold brews, matcha and chai, and eggs, focaccia sandwiches and salads; window stools and outdoor seats.',
  null,
  'inferred',
  0.918,
  'verified',
  '[{"key":"identity","delta":0.2,"note":"publication, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.78,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'tom-ancoats-coffee',
  'taste-of-manchester@public-sources.internal.caffiends.app',
  'ancoats-coffee-co',
  null,
  '2016-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Good coffee in a fine mill setting.

Paraphrased from Taste of Manchester (Blog, Jan 2016).',
  'taste-of-manchester',
  'Taste of Manchester',
  'https://tasteofmanchester.com/venue/ancoats-coffee-co',
  'Venue page praises the setting and the coffee.',
  null,
  'inferred',
  0.836,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.711,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'tom-trove-2013',
  'taste-of-manchester@public-sources.internal.caffiends.app',
  'trove-levenshulme',
  null,
  '2013-01-01'::date,
  'detour'::public.review_bucket,
  1000,
  7::smallint,
  3::smallint,
  4::smallint,
  'A local treasure for its baking; the coffee was dense and dark at the time.

Paraphrased from Taste of Manchester (Blog, Jan 2013).',
  'taste-of-manchester',
  'Taste of Manchester',
  'https://tasteofmanchester.com/reviews/trove-a-levenshulme-treasure/',
  'Review titled ''Trove - A Levenshulme Treasure''; found the coffee dense and dark.',
  null,
  'inferred',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.729,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'u75-coffee-at-33',
  'urban75@public-sources.internal.caffiends.app',
  'coffee-at-33-brighton',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  9::smallint,
  5::smallint,
  3::smallint,
  'Small, unpretentious and all about the coffee, with a proper pour-over bar.

Paraphrased from urban75 (Blog, Jan 2015).',
  'urban75',
  'urban75',
  'https://www.urban75.org/blog/coffee-at-33-trafalgar-street-brighton-small-cafe-great-coffee/',
  'Post headline: small café, great coffee; simple and unpretentious with the focus on the coffee; pour-over station and La Marzocco noted.',
  null,
  'inferred',
  0.913,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.15,"note":"high specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.776,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'u75-federation',
  'urban75@public-sources.internal.caffiends.app',
  'federation-brixton',
  'federation-coffee-brixton',
  '2012-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  3::smallint,
  'A contender for London''s finest coffee, rated above Monmouth by the writer.

Paraphrased from urban75 (Blog, Jan 2012).',
  'urban75',
  'urban75',
  'https://urban75.org/blog/federation-coffee-brixton-londons-finest-coffee',
  'Post title: ''Federation Coffee, Brixton – London''s finest coffee?''; the writer rates it above Monmouth.',
  null,
  'inferred',
  0.905,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.769,
  '2026-12-19'::date,
  'Written at the old Unit 46 site; same business. Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'u75-flat-white-soho',
  'urban75@public-sources.internal.caffiends.app',
  'flat-white-soho',
  null,
  '2012-01-01'::date,
  'pilgrimage'::public.review_bucket,
  4000,
  9::smallint,
  5::smallint,
  4::smallint,
  'The writer''s new favourite Soho coffee shop.

Paraphrased from urban75 (Blog, Jan 2012).',
  'urban75',
  'urban75',
  'https://www.urban75.org/blog/flat-white-berwick-street-london-my-new-favourite-soho-coffee-shop/',
  'Post title: ''Flat White, Berwick Street, London – my new favourite Soho coffee shop''.',
  null,
  'inferred',
  0.883,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.751,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'u75-kaffeine-2011',
  'urban75@public-sources.internal.caffiends.app',
  'kaffeine-fitzrovia',
  null,
  '2011-01-01'::date,
  'pilgrimage'::public.review_bucket,
  5000,
  8::smallint,
  5::smallint,
  4::smallint,
  'Excellent coffee and friendly staff at the original Fitzrovia bar.

Paraphrased from urban75 (Blog, Jan 2011).',
  'urban75',
  'urban75',
  'https://urban75.org/blog/kaffeine-coffee-bar-great-titchfield-street-fitzrovia-review',
  'Review of the Great Titchfield Street bar (2011): praises the coffee and the friendly staff.',
  null,
  'inferred',
  0.898,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.763,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'u75-lantana-charlotte-place',
  'urban75@public-sources.internal.caffiends.app',
  'lantana-cafe-fitzrovia',
  null,
  '2012-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Superb coffee; just the place to recover after Oxford Street.

Paraphrased from urban75 (Blog, Jan 2012).',
  'urban75',
  'urban75',
  'https://www.urban75.org/blog/superb-coffee-at-lantana-cafe-charlotte-place-london-w1/amp/',
  'Blog post headlined ''Superb coffee at Lantana Cafe, Charlotte Place'': the author needed a decent cup after a trudge along Oxford Street and found it here.',
  null,
  'inferred',
  0.868,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.738,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'u75-store-street',
  'urban75@public-sources.internal.caffiends.app',
  'store-street-espresso',
  'store-street-espresso-bloomsbury',
  '2012-01-01'::date,
  'pilgrimage'::public.review_bucket,
  6000,
  8::smallint,
  5::smallint,
  4::smallint,
  'A delicious brew in Bloomsbury at reasonable prices.

Paraphrased from urban75 (Blog, Jan 2012).',
  'urban75',
  'urban75',
  'https://www.urban75.org/blog/store-street-espresso-serves-up-a-delicious-bloomsbury-brew/',
  'Post title: ''Store Street Espresso serves up a delicious Bloomsbury brew''; pricing ''pretty reasonable too''.',
  null,
  'inferred',
  0.905,
  'verified',
  '[{"key":"identity","delta":0.18,"note":"named blogger, extensive track record"},{"key":"provenance","delta":0.25,"note":"verbatim caption"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.769,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'varsity-hot-numbers',
  'varsity@public-sources.internal.caffiends.app',
  'hot-numbers-gwydir-street',
  null,
  '2015-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Unlike anywhere else in Cambridge: relaxed, arty, and serving top-notch house-roasted coffee.

Paraphrased from Varsity (Student newspaper, Jan 2015).',
  'varsity',
  'Varsity',
  'https://www.varsity.co.uk/reviews/8144',
  'Café review: no other place quite like Hot Numbers in Cambridge, with a friendly, relaxed atmosphere and top-notch, original coffee blends; small gallery and a piano.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'vc-hard-lines-central-market',
  'visit-cardiff@public-sources.internal.caffiends.app',
  'hard-lines-central-market',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  3::smallint,
  'A market takeaway stall with excellent coffee from the house roaster.

Paraphrased from Visit Cardiff (Tourism board, Jan 2023).',
  'visit-cardiff',
  'Visit Cardiff',
  'https://www.visitcardiff.com/?p=43620',
  'Listing: mostly takeaway with a stall to sit at; the coffee is excellent.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitbham-faculty',
  'visit-birmingham@public-sources.internal.caffiends.app',
  'faculty-birmingham',
  'faculty-coffee-birmingham',
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Small but mighty: one of Birmingham''s best independents.

Paraphrased from Visit Birmingham (Tourism board, Jan 2024).',
  'visit-birmingham',
  'Visit Birmingham',
  'https://visitbirmingham.com/blog/post/sip-local-13-of-the-best-independent-coffee-shops-in-birmingham-and-the-west-midlands/',
  '''Sip local: 13 of the best independent coffee shops in Birmingham and the West Midlands'': Faculty is small yet mighty, a snug hideaway.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitglasgow-laboratorio',
  'visit-glasgow@public-sources.internal.caffiends.app',
  'laboratorio-espresso-glasgow',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  5::smallint,
  4::smallint,
  'Small and stylish, with excellent coffee and friendly baristas.

Paraphrased from Visit Glasgow (Tourism board, Jan 2024).',
  'visit-glasgow',
  'Visit Glasgow',
  'https://www.visitglasgow.com/food-and-drink/brunch-and-cafes/cafes-and-coffee-shops/',
  'Cafés and coffee shops guide: a small, stylish café known for its excellent coffee and friendly baristas.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitglasgow-ottoman',
  'visit-glasgow@public-sources.internal.caffiends.app',
  'ottoman-coffeehouse-glasgow',
  null,
  '2026-03-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Pioneering Turkish specialty coffeehouse, recently named the UK''s best.

Paraphrased from Visit Glasgow (Tourism board, Mar 2026).',
  'visit-glasgow',
  'Visit Glasgow',
  'https://www.visitglasgow.com/food-and-drink/brunch-and-cafes/cafes-and-coffee-shops/',
  'Cafés and coffee shops guide: one of the first specialty Turkish coffeehouses in the UK, recently named the UK''s best coffee shop.',
  null,
  'inferred',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"3 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.772,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitleicester-coffee-obsessive',
  'visit-leicester@public-sources.internal.caffiends.app',
  'the-coffee-obsessive-leicester',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'Recommended in the city''s café guide for coffee lovers.

Paraphrased from Visit Leicester (Tourism board, Jan 2023).',
  'visit-leicester',
  'Visit Leicester',
  'https://visitleicester.info/dbimgs/5007 LCC - Cafes-guide_WEB.pdf',
  'City café guide recommends The Coffee Obsessive for coffee lovers.',
  null,
  'inferred',
  0.856,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.728,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitscotland-1841',
  'visitscotland@public-sources.internal.caffiends.app',
  '1841-glasgow',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'One of Glasgow''s best coffee shops to try, pouring Thomson''s coffee.

Paraphrased from VisitScotland (Tourism guide, Jan 2024).',
  'visitscotland',
  'VisitScotland',
  'https://www.visitscotland.com/places-to-go/glasgow/things-to-do/best-coffee-shops',
  'Listed among the best coffee shops to try in Glasgow: 1841, just off Byres Road, a coffee shop partnership with Thomson''s, Scotland''s oldest roastery.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitwales-rhostio',
  'visit-wales@public-sources.internal.caffiends.app',
  'rhostio-speciality-coffee-cardiff',
  null,
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  2000,
  9::smallint,
  4::smallint,
  4::smallint,
  'Small-batch roaster café, much loved by Cardiff''s students and laptop workers.

Paraphrased from Visit Wales (Tourism board, Jan 2023).',
  'visit-wales',
  'Visit Wales',
  'https://www.visitwales.com/things-do/food-and-drink/perfect-places-coffee-cardiff',
  '''Perfect places for coffee in Cardiff'': independent roaster in the Waterloo Tea building, roasting single origins and blends in small batches; much loved by laptop workers and students.',
  null,
  'inferred',
  0.878,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster match"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.746,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'visitwales-sibling',
  'visit-wales@public-sources.internal.caffiends.app',
  'sibling-roath',
  'sibling-cardiff',
  '2023-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  5::smallint,
  'Cardiff''s best day-to-night coffee spot.

Paraphrased from Visit Wales (Tourism board, Jan 2023).',
  'visit-wales',
  'Visit Wales',
  'https://www.visitwales.com/things-do/food-and-drink/perfect-places-coffee-cardiff',
  '''Perfect places for coffee in Cardiff'' recommends Sibling as the best day-to-night coffee spot.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'vs-laboratorio-espresso',
  'visitscotland@public-sources.internal.caffiends.app',
  'laboratorio-espresso-glasgow',
  null,
  '2024-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Frequently cited as one of Glasgow''s best places for a good brew.

Paraphrased from VisitScotland (Tourism guide, Jan 2024).',
  'visitscotland',
  'VisitScotland',
  'https://www.visitscotland.com/places-to-go/glasgow/things-to-do/best-coffee-shops',
  'Best coffee shops in Glasgow guide: frequently cited as one of the best places for a good brew in Glasgow.',
  null,
  'inferred',
  0.796,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.04,"note":"0 independent corroborating sources"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.677,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'w100-2026-birch',
  'worlds-100-best@public-sources.internal.caffiends.app',
  'birch-portree',
  null,
  '2026-02-17'::date,
  'pilgrimage'::public.review_bucket,
  3000,
  8::smallint,
  5::smallint,
  5::smallint,
  'Ranked 50th in the world for 2026, one of only two UK coffee shops on the list.

Paraphrased from World''s 100 Best Coffee Shops (Industry award list, Feb 2026).',
  'worlds-100-best',
  'World''s 100 Best Coffee Shops',
  'https://www.timeout.com/uk/news/two-uk-coffee-shops-best-cafes-in-the-world-2026-021726',
  'Time Out (Feb 2026): Birch, launched in Portree in 2020, ranked 50th in the World''s 100 Best Coffee Shops 2026; Yahoo News UK reports the same.',
  '#50, World''s 100 Best Coffee Shops 2026',
  'explicit',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.908,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'w100-2026-ottoman',
  'worlds-100-best@public-sources.internal.caffiends.app',
  'ottoman-coffeehouse-glasgow',
  null,
  '2026-02-17'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Ranked 38th in the world for 2026, the higher of only two UK entries.

Paraphrased from World''s 100 Best Coffee Shops (Industry award list, Feb 2026).',
  'worlds-100-best',
  'World''s 100 Best Coffee Shops',
  'https://www.timeout.com/uk/news/two-uk-coffee-shops-best-cafes-in-the-world-2026-021726',
  'Time Out (Feb 2026): Ottoman Coffeehouse ranked 38th in the World''s 100 Best Coffee Shops 2026, one of two UK entries; started by two brothers and inspired by Istanbul coffee shops.',
  '#38, World''s 100 Best Coffee Shops 2026',
  'explicit',
  0.908,
  'verified',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.1,"note":"2 independent corroborating sources"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.908,
  '2026-12-19'::date,
  null
);
select public._public_import_review(
  'which-nero-taste-test',
  'which@public-sources.internal.caffiends.app',
  'caffe-nero-bond-street',
  null,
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
  null,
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
select public._public_import_review(
  'ww-special-guests',
  'wheatless-wanderlust@public-sources.internal.caffiends.app',
  'special-guests-marylebone',
  null,
  '2025-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  4::smallint,
  'Ranked in this traveller''s top five specialty coffee stops in London.

Paraphrased from Wheatless Wanderlust (Blog, Jan 2025).',
  'wheatless-wanderlust',
  'Wheatless Wanderlust',
  'https://wheatlesswanderlust.com/best-coffee-shops-in-london/',
  'Guide ranks Special Guests among its top five specialty coffee spots in London.',
  null,
  'inferred',
  0.806,
  'probable',
  '[{"key":"identity","delta":0.17,"note":"named blogger, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.685,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'yorkmix-spring-espresso',
  'yorkmix@public-sources.internal.caffiends.app',
  'spring-espresso-fossgate',
  null,
  '2017-01-01'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  4::smallint,
  4::smallint,
  'One of York''s best-loved coffee shops, popular enough to open a second branch.

Paraphrased from YorkMix (Website, Jan 2017).',
  'yorkmix',
  'YorkMix',
  'https://yorkmix.com/one-yorks-best-loved-coffee-shops-opening-second-branch-city-centre/',
  'News headline: one of York''s best-loved coffee shops is opening a second city-centre branch.',
  null,
  'inferred',
  0.826,
  'probable',
  '[{"key":"identity","delta":0.19,"note":"publication, established track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.053,"note":"low specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.702,
  '2026-12-19'::date,
  'Publication date not visible; placeholder date.'
);
select public._public_import_review(
  'yorkvision-le-specialty-2025',
  'york-vision@public-sources.internal.caffiends.app',
  'le-specialty-york',
  null,
  '2025-09-22'::date,
  'pilgrimage'::public.review_bucket,
  1000,
  10::smallint,
  5::smallint,
  5::smallint,
  'Five stars and the writer''s favourite café on Fossgate.

Paraphrased from York Vision (Student newspaper, Sep 2025).',
  'york-vision',
  'York Vision',
  'https://www.yorkvision.co.uk/scene/food/cosy-vibes-and-bold-brews/22/09/2025',
  'Review ''Cosy Vibes and Bold Brews'' (Sep 2025): five stars; the reviewer''s personal favourite on Fossgate.',
  '5/5',
  'explicit',
  0.858,
  'verified',
  '[{"key":"identity","delta":0.17,"note":"publication, limited track record"},{"key":"provenance","delta":0.213,"note":"indexed page"},{"key":"corroboration","delta":0.07,"note":"1 independent corroborating source"},{"key":"specificity","delta":0.105,"note":"medium specificity"},{"key":"venue_fidelity","delta":0.15,"note":"venue exact; roaster not stated"},{"key":"independence","delta":0.15,"note":"conflict of interest: none"}]'::jsonb,
  0.858,
  '2026-12-19'::date,
  null
);
commit;

drop function public._public_import_review(text, text, text, text, date, public.review_bucket, int, smallint, smallint, smallint, text, text, text, text, text, text, text, numeric, text, jsonb, numeric, date, text);
drop function public._public_import_account(text, text, text, text, boolean);
