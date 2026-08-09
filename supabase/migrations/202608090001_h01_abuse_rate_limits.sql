-- H-01/H-02: add atomic user creation quotas and a per-link password-attempt
-- ceiling. Both reuse the existing private-by-RLS rate-limit table and are
-- callable only by the Edge Functions' service role.

create or replace function public.check_creation_quotas(
  p_key text,
  p_hourly_limit integer,
  p_daily_limit integer
)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_hour_key text := p_key || ':hour';
  v_day_key text := p_key || ':day';
  v_hour_start timestamptz := date_trunc('hour', clock_timestamp());
  v_day_start timestamptz := date_trunc('day', clock_timestamp());
  v_hour_count integer;
  v_day_count integer;
begin
  if p_key is null or length(p_key) < 32 or
     p_hourly_limit < 1 or p_daily_limit < p_hourly_limit then
    return false;
  end if;

  perform pg_advisory_xact_lock(hashtextextended(p_key, 0));

  select request_count into v_hour_count
  from public.creation_rate_limits
  where rate_key = v_hour_key and bucket_start = v_hour_start;

  select request_count into v_day_count
  from public.creation_rate_limits
  where rate_key = v_day_key and bucket_start = v_day_start;

  if coalesce(v_hour_count, 0) >= p_hourly_limit or
     coalesce(v_day_count, 0) >= p_daily_limit then
    return false;
  end if;

  insert into public.creation_rate_limits(rate_key, bucket_start, request_count)
  values (v_hour_key, v_hour_start, 1)
  on conflict (rate_key, bucket_start)
  do update set request_count = public.creation_rate_limits.request_count + 1;

  insert into public.creation_rate_limits(rate_key, bucket_start, request_count)
  values (v_day_key, v_day_start, 1)
  on conflict (rate_key, bucket_start)
  do update set request_count = public.creation_rate_limits.request_count + 1;

  if random() < 0.02 then
    delete from public.creation_rate_limits
    where bucket_start < now() - interval '2 days';
  end if;

  return true;
end;
$$;

create or replace function public.check_password_attempt_rate_limit(
  p_key text,
  p_minute_limit integer
)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_bucket timestamptz := date_trunc('minute', clock_timestamp());
  v_count integer;
begin
  if p_key is null or length(p_key) < 32 or p_minute_limit < 1 then
    return false;
  end if;

  insert into public.creation_rate_limits(rate_key, bucket_start, request_count)
  values (p_key || ':password', v_bucket, 1)
  on conflict (rate_key, bucket_start)
  do update set request_count = public.creation_rate_limits.request_count + 1
  returning request_count into v_count;

  return v_count <= p_minute_limit;
end;
$$;

revoke all on function public.check_creation_quotas(text, integer, integer)
  from public, anon, authenticated;
revoke all on function public.check_password_attempt_rate_limit(text, integer)
  from public, anon, authenticated;
grant execute on function public.check_creation_quotas(text, integer, integer)
  to service_role;
grant execute on function public.check_password_attempt_rate_limit(text, integer)
  to service_role;
