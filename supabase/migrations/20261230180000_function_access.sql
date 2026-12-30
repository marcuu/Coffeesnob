-- Limit who can call database functions, and keep the invite allowance in the
-- database.
--
-- Supabase grants EXECUTE on new functions in `public` to `anon` and
-- `authenticated` by default, so each internal function has to opt out.
-- Triggers and pg_cron keep working: a trigger function's EXECUTE privilege is
-- not checked when the trigger fires, and the cron job runs as `postgres`.

-- 1. Trigger functions and scoring helpers: internal only.
do $$
declare
  v_fn text;
  v_oid regprocedure;
begin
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
    -- The invite functions are not present in every environment.
    v_oid := to_regprocedure(v_fn);
    if v_oid is not null then
      execute format(
        'revoke execute on function %s from public, anon, authenticated', v_oid
      );
      execute format('grant execute on function %s to service_role', v_oid);
    end if;
  end loop;
end;
$$;

-- 2. Allowlist check: RLS policies call this for signed-in users only.
revoke execute on function public.is_allowed_email() from public, anon;
grant execute on function public.is_allowed_email() to authenticated, service_role;

-- 3. Pin search_path on the functions that did not set one.
alter function public.touch_updated_at() set search_path = public;
alter function public.compute_rating_overall(public.review_bucket, int, int)
  set search_path = public;

do $$
begin
  if to_regprocedure('public.normalise_invitee_email()') is not null then
    alter function public.normalise_invitee_email() set search_path = public;
  end if;
end;
$$;

-- 4. Invites: the database decides the week and the allowance.
do $migration$
begin
  if to_regclass('public.invites') is null
     or to_regprocedure('public.issue_invite(uuid, text, timestamptz, int)') is null
  then
    return;
  end if;

  -- Invites are only created through issue_invite, which applies the allowance.
  execute 'drop policy if exists "invites_insert_self" on public.invites';

  -- The signature is unchanged so existing callers keep working. p_week_start
  -- and p_weekly_limit are accepted but no longer used.
  execute $sql$
    create or replace function public.issue_invite(
      p_inviter_id uuid,
      p_invitee_email text,
      p_week_start timestamptz,
      p_weekly_limit int
    )
    returns text
    language plpgsql
    security definer
    set search_path = public
    as $fn$
    declare
      v_email text := lower(trim(p_invitee_email));
      v_week_start timestamptz :=
        date_trunc('week', now() at time zone 'utc') at time zone 'utc';
      v_limit int;
      v_used int;
    begin
      if auth.uid() is null or auth.uid() is distinct from p_inviter_id then
        raise exception 'forbidden' using errcode = '42501';
      end if;

      if not public.is_allowed_email() then
        raise exception 'forbidden' using errcode = '42501';
      end if;

      -- Five a week for high-signal reviewers, three for everyone else.
      select case when r.status = 'beaned' or r.review_count >= 20 then 5 else 3 end
        into v_limit
        from public.reviewers r
       where r.id = p_inviter_id;

      if v_limit is null then
        raise exception 'forbidden' using errcode = '42501';
      end if;

      perform pg_advisory_xact_lock(hashtextextended(p_inviter_id::text, 0));

      if exists (select 1 from public.allowed_users where email = v_email) then
        return 'already_member';
      end if;

      select count(*)
        into v_used
        from public.invites
       where inviter_id = p_inviter_id
         and created_at >= v_week_start
         and status in ('pending', 'accepted');

      if v_used >= v_limit then
        return 'quota_exceeded';
      end if;

      begin
        insert into public.invites (inviter_id, invitee_email)
        values (p_inviter_id, v_email);
      exception
        when unique_violation then
          return 'already_pending';
      end;

      return 'created';
    end;
    $fn$
  $sql$;

  execute 'revoke execute on function public.issue_invite(uuid, text, timestamptz, int) from public, anon';
  execute 'grant execute on function public.issue_invite(uuid, text, timestamptz, int) to authenticated, service_role';
end;
$migration$;

-- 5. Reviewer rows: people edit their profile fields, the database keeps the
-- rest. Rows are created by handle_new_auth_user, and counts, status and
-- provenance are maintained by triggers and service-role scripts.
revoke insert, update on public.reviewers from anon, authenticated;
grant update (
  display_name,
  username,
  bio,
  home_city,
  avatar_url,
  seen_onboarding_at,
  seen_ranking_onboarding_at
) on public.reviewers to authenticated;
