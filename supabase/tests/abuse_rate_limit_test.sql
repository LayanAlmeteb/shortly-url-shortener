begin;

do $$
declare
  v_allowed boolean;
  v_attempt integer;
begin
  for v_attempt in 1..10 loop
    select public.check_creation_quotas(repeat('h', 64), 10, 25)
    into v_allowed;
    if not v_allowed then
      raise exception 'hourly quota rejected attempt %', v_attempt;
    end if;
  end loop;
  select public.check_creation_quotas(repeat('h', 64), 10, 25)
  into v_allowed;
  if v_allowed then raise exception 'hourly quota allowed attempt 11'; end if;

  insert into public.creation_rate_limits(rate_key, bucket_start, request_count)
  values (repeat('d', 64) || ':day', date_trunc('day', clock_timestamp()), 24);
  select public.check_creation_quotas(repeat('d', 64), 10, 25)
  into v_allowed;
  if not v_allowed then raise exception 'daily quota rejected attempt 25'; end if;
  select public.check_creation_quotas(repeat('d', 64), 10, 25)
  into v_allowed;
  if v_allowed then raise exception 'daily quota allowed attempt 26'; end if;

  for v_attempt in 1..10 loop
    select public.check_password_attempt_rate_limit(repeat('p', 64), 10)
    into v_allowed;
    if not v_allowed then
      raise exception 'password ceiling rejected attempt %', v_attempt;
    end if;
  end loop;
  select public.check_password_attempt_rate_limit(repeat('p', 64), 10)
  into v_allowed;
  if v_allowed then raise exception 'password ceiling allowed attempt 11'; end if;
end;
$$;

select 'abuse rate-limit tests passed' as result;
rollback;
