begin;

insert into auth.users (id, aud, role)
values ('00000000-0000-0000-0000-000000000401', 'authenticated', 'authenticated');

insert into public.short_links (
  id, owner_id, short_code, original_url, max_clicks, click_count,
  password_hash, expires_at, is_active
)
values
  (
    '00000000-0000-0000-0000-000000000411',
    '00000000-0000-0000-0000-000000000401',
    'NormalL04001', 'https://example.com/normal', null, 0, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000412',
    '00000000-0000-0000-0000-000000000401',
    'LimitL040001', 'https://example.com/limit', 1, 1, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000413',
    '00000000-0000-0000-0000-000000000401',
    'ProtectL0401', 'https://example.com/protected', null, 0,
    crypt(repeat('a', 64), gen_salt('bf', 4)), null, true
  ),
  (
    '00000000-0000-0000-0000-000000000414',
    '00000000-0000-0000-0000-000000000401',
    'ExpiredL0401', 'https://example.com/expired', null, 0, null,
    now() - interval '1 minute', true
  ),
  (
    '00000000-0000-0000-0000-000000000415',
    '00000000-0000-0000-0000-000000000401',
    'DisableL0401', 'https://example.com/disabled', null, 0, null, null, false
  ),
  (
    '00000000-0000-0000-0000-000000000416',
    '00000000-0000-0000-0000-000000000401',
    'InvalidL0401', 'http://127.0.0.1/private', null, 0, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000417',
    '00000000-0000-0000-0000-000000000401',
    'RaceL0400001', 'https://example.com/before', null, 0, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000418',
    '00000000-0000-0000-0000-000000000401',
    'CeilingL0401', 'https://example.com/ceiling', 1, 0, null, null, true
  );

do $$
declare
  v_status text;
  v_destination text;
  v_count bigint;
begin
  select result_status, destination_url into v_status, v_destination
  from public.inspect_short_link('NormalL04001', null);
  if v_status <> 'ok' or v_destination <> 'https://example.com/normal' then
    raise exception 'normal_inspection_failed';
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'NormalL04001';
  if v_count <> 0 then raise exception 'normal_inspection_incremented'; end if;

  select result_status into v_status
  from public.consume_short_link_validated(
    'NormalL04001', 'https://example.com/normal', null
  );
  if v_status <> 'ok' then raise exception 'normal_consume_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'NormalL04001';
  if v_count <> 1 then raise exception 'normal_consume_count: %', v_count; end if;

  select result_status into v_status
  from public.inspect_short_link('CeilingL0401', null);
  if v_status <> 'ok' then raise exception 'ceiling_first_inspection: %', v_status; end if;
  select result_status into v_status
  from public.inspect_short_link('CeilingL0401', null);
  if v_status <> 'ok' then raise exception 'ceiling_second_inspection: %', v_status; end if;
  select result_status into v_status
  from public.consume_short_link_validated(
    'CeilingL0401', 'https://example.com/ceiling', null
  );
  if v_status <> 'ok' then raise exception 'ceiling_first_consume: %', v_status; end if;
  select result_status into v_status
  from public.consume_short_link_validated(
    'CeilingL0401', 'https://example.com/ceiling', null
  );
  if v_status <> 'limit_reached' then
    raise exception 'ceiling_second_consume: %', v_status;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'CeilingL0401';
  if v_count <> 1 then raise exception 'ceiling_final_count: %', v_count; end if;

  select result_status into v_status
  from public.inspect_short_link('ProtectL0401', null);
  if v_status <> 'password_required' then
    raise exception 'protected_get_status: %', v_status;
  end if;
  select result_status into v_status
  from public.inspect_short_link('ProtectL0401', repeat('b', 64));
  if v_status <> 'incorrect_password' then
    raise exception 'protected_wrong_status: %', v_status;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'ProtectL0401';
  if v_count <> 0 then raise exception 'protected_failure_count: %', v_count; end if;

  select result_status, destination_url into v_status, v_destination
  from public.inspect_short_link('ProtectL0401', repeat('a', 64));
  if v_status <> 'ok' then raise exception 'protected_inspect_status: %', v_status; end if;
  select result_status into v_status
  from public.consume_short_link_validated(
    'ProtectL0401', v_destination, repeat('a', 64)
  );
  if v_status <> 'ok' then raise exception 'protected_consume_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'ProtectL0401';
  if v_count <> 1 then raise exception 'protected_consume_count: %', v_count; end if;

  select result_status into v_status
  from public.inspect_short_link('LimitL040001', null);
  if v_status <> 'limit_reached' then raise exception 'limit_status: %', v_status; end if;
  select result_status into v_status
  from public.inspect_short_link('ExpiredL0401', null);
  if v_status <> 'expired' then raise exception 'expired_status: %', v_status; end if;
  select result_status into v_status
  from public.inspect_short_link('DisableL0401', null);
  if v_status <> 'disabled' then raise exception 'disabled_status: %', v_status; end if;
  select result_status into v_status
  from public.inspect_short_link('AbsentL04001', null);
  if v_status <> 'not_found' then raise exception 'missing_status: %', v_status; end if;

  select result_status, destination_url into v_status, v_destination
  from public.inspect_short_link('InvalidL0401', null);
  if v_status <> 'ok' or v_destination <> 'http://127.0.0.1/private' then
    raise exception 'invalid_destination_inspection_failed';
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'InvalidL0401';
  if v_count <> 0 then raise exception 'invalid_destination_incremented'; end if;

  select result_status, destination_url into v_status, v_destination
  from public.inspect_short_link('RaceL0400001', null);
  if v_status <> 'ok' then raise exception 'race_inspection_status: %', v_status; end if;
  update public.short_links
  set original_url = 'https://example.com/after'
  where short_code = 'RaceL0400001';
  select result_status, destination_url into v_status, v_destination
  from public.consume_short_link_validated(
    'RaceL0400001', 'https://example.com/before', null
  );
  if v_status <> 'destination_changed' or v_destination is not null then
    raise exception 'race_consume_status: %, destination_present: %',
      v_status, v_destination is not null;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'RaceL0400001';
  if v_count <> 0 then raise exception 'race_incremented: %', v_count; end if;

  if has_function_privilege(
    'anon', 'public.inspect_short_link(text,text)', 'execute'
  ) or has_function_privilege(
    'authenticated', 'public.inspect_short_link(text,text)', 'execute'
  ) or has_function_privilege(
    'anon', 'public.consume_short_link_validated(text,text,text)', 'execute'
  ) or has_function_privilege(
    'authenticated',
    'public.consume_short_link_validated(text,text,text)',
    'execute'
  ) then
    raise exception 'browser_role_has_resolution_rpc_access';
  end if;
  if not has_function_privilege(
    'service_role', 'public.inspect_short_link(text,text)', 'execute'
  ) or not has_function_privilege(
    'service_role',
    'public.consume_short_link_validated(text,text,text)',
    'execute'
  ) then
    raise exception 'service_role_missing_resolution_rpc_access';
  end if;
end;
$$;

select 'two-stage resolution tests passed' as result;
rollback;
