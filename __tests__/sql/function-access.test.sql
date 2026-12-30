-- SQL fixture for database function and column access.
-- Run against a fresh local Supabase database:
--
--   npm run db:reset
--   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" \
--     -v ON_ERROR_STOP=1 -f __tests__/sql/function-access.test.sql
--
-- The script either succeeds or raises an exception with the failed
-- assertion. Everything runs in a transaction that is rolled back.
--
-- Asserts:
--   1. Internal functions are callable by service_role only.
--   2. A signed-in reviewer can edit profile fields and nothing else on
--      their reviewer row.
--   3. Writing a review still updates the reviewer's counts and the overall
--      rating through the triggers.
--   4. issue_invite applies the allowance itself (skipped when the invite
--      schema is not installed).

begin;

do $$
declare
  v_reviewer uuid := gen_random_uuid();
  v_venue uuid := gen_random_uuid();
  v_tag text := replace(v_reviewer::text, '-', '');
  v_email text := 't_' || v_tag || '@caffiends.test';
  v_fn text;
  v_role text;
  v_count int;
  v_overall int;
  v_result text;
begin
  -- 1. Function privileges.
  foreach v_fn in array array[
    'public.handle_new_auth_user()',
    'public.handle_review_change()',
    'public.handle_review_overall_recompute()',
    'public.enqueue_scoring_dirty()',
    'public.touch_updated_at()',
    'public.normalise_invitee_email()',
    'public.refresh_reviewer_stats(uuid)',
    'public.refresh_overall_for_bucket(uuid, public.review_bucket)',
    'public.trigger_score_refresh()',
    'public.accept_invite_for_email(text, uuid)'
  ]
  loop
    continue when to_regprocedure(v_fn) is null;
    foreach v_role in array array['anon', 'authenticated'] loop
      if has_function_privilege(v_role, v_fn, 'execute') then
        raise exception '% can execute %', v_role, v_fn;
      end if;
    end loop;
    if not has_function_privilege('service_role', v_fn, 'execute') then
      raise exception 'service_role cannot execute %', v_fn;
    end if;
  end loop;

  if has_function_privilege('anon', 'public.is_allowed_email()', 'execute')
     or not has_function_privilege('authenticated', 'public.is_allowed_email()', 'execute')
  then
    raise exception 'is_allowed_email should be callable by signed-in users only';
  end if;

  insert into public.allowed_users(email) values (v_email);
  insert into auth.users(id, email, created_at, updated_at)
    values (v_reviewer, v_email, now(), now());
  insert into public.venues(
    id, slug, name, address_line1, city, postcode, created_by
  ) values (
    v_venue, 't-venue-' || v_tag, 'T venue', '1 Test St', 'London', 'EC1A 1AA',
    v_reviewer
  );

  -- Act as the signed-in reviewer from here.
  perform set_config(
    'request.jwt.claims',
    json_build_object(
      'sub', v_reviewer, 'email', v_email, 'role', 'authenticated'
    )::text,
    true
  );
  set local role authenticated;

  -- 2. Profile fields are editable, maintained columns are not.
  update public.reviewers
     set display_name = 'T reviewer',
         username = 't' || left(v_tag, 12),
         bio = 'bio',
         home_city = 'London',
         avatar_url = null,
         seen_onboarding_at = now(),
         seen_ranking_onboarding_at = now()
   where id = v_reviewer;
  get diagnostics v_count = row_count;
  if v_count <> 1 then
    raise exception 'profile update touched % rows', v_count;
  end if;

  foreach v_fn in array array[
    'review_count = 99',
    'venues_reviewed_count = 99',
    'status = ''beaned''',
    'created_at = now()',
    'is_synthetic = true',
    'is_external_source = true'
  ]
  loop
    begin
      execute format('update public.reviewers set %s where id = %L', v_fn, v_reviewer);
      raise exception 'reviewer could set %', v_fn using errcode = 'P0002';
    exception
      when insufficient_privilege then null;
    end;
  end loop;

  -- 3. Triggers still maintain the derived values.
  insert into public.reviews(
    venue_id, reviewer_id, rating_overall, rating_coffee_5, rating_vibe_5,
    body, visited_on, bucket, rank_position
  ) values (
    v_venue, v_reviewer, 1, 4, 4, 'fixture body for access test',
    current_date, 'pilgrimage'::public.review_bucket, 1000
  );
  select review_count into v_count from public.reviewers where id = v_reviewer;
  if v_count <> 1 then
    raise exception 'expected review_count 1, got %', v_count;
  end if;
  select rating_overall into v_overall
    from public.reviews where reviewer_id = v_reviewer;
  if v_overall not between 7 and 10 then
    raise exception 'rating_overall not recomputed: %', v_overall;
  end if;

  -- 4. Invites.
  if to_regclass('public.invites') is null then
    raise notice 'invite schema not installed; skipping invite assertions';
  else
    begin
      insert into public.invites(inviter_id, invitee_email)
        values (v_reviewer, 'direct_' || v_email);
      raise exception 'direct invite insert was allowed' using errcode = 'P0002';
    exception
      when insufficient_privilege then null;
    end;

    for i in 1..3 loop
      v_result := public.issue_invite(
        v_reviewer, 'i' || i || '_' || v_email, now() + interval '1 day', 999
      );
      if v_result <> 'created' then
        raise exception 'invite % returned %', i, v_result;
      end if;
    end loop;
    v_result := public.issue_invite(
      v_reviewer, 'i4_' || v_email, now() + interval '1 day', 999
    );
    if v_result <> 'quota_exceeded' then
      raise exception 'fourth invite returned %', v_result;
    end if;

    reset role;
    update public.reviewers set status = 'beaned' where id = v_reviewer;
    set local role authenticated;
    for i in 5..6 loop
      v_result := public.issue_invite(v_reviewer, 'i' || i || '_' || v_email, now(), 1);
      if v_result <> 'created' then
        raise exception 'invite % for a beaned reviewer returned %', i, v_result;
      end if;
    end loop;
    v_result := public.issue_invite(v_reviewer, 'i7_' || v_email, now(), 999);
    if v_result <> 'quota_exceeded' then
      raise exception 'sixth invite returned %', v_result;
    end if;
  end if;

  reset role;
  raise notice 'function-access fixture passed';
end$$;

rollback;
