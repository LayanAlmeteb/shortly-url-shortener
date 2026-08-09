begin;

insert into auth.users (id, aud, role)
values ('00000000-0000-0000-0000-000000000101', 'authenticated', 'authenticated');

insert into public.short_links (
  id, owner_id, short_code, original_url, max_clicks, password_hash,
  expires_at, is_active
)
values
  (
    '00000000-0000-0000-0000-000000000201',
    '00000000-0000-0000-0000-000000000101',
    'Normal000001', 'https://example.com/normal', null, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000202',
    '00000000-0000-0000-0000-000000000101',
    'Limit0000001', 'https://example.com/limit', 3, null, null, true
  ),
  (
    '00000000-0000-0000-0000-000000000203',
    '00000000-0000-0000-0000-000000000101',
    'Protect00001', 'https://example.com/protected', null,
    crypt(repeat('a', 64), gen_salt('bf', 4)), null, true
  ),
  (
    '00000000-0000-0000-0000-000000000204',
    '00000000-0000-0000-0000-000000000101',
    'Expired00001', 'https://example.com/expired', null, null,
    now() - interval '1 minute', true
  ),
  (
    '00000000-0000-0000-0000-000000000205',
    '00000000-0000-0000-0000-000000000101',
    'Disable00001', 'https://example.com/disabled', null, null, null, false
  );

do $$
declare
  v_status text;
  v_count bigint;
begin
  select click_count into v_count
  from public.short_links where short_code = 'Normal000001';
  if v_count <> 0 then raise exception 'normal_initial_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Normal000001', null);
  if v_status <> 'ok' then raise exception 'normal_first_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'Normal000001';
  if v_count <> 1 then raise exception 'normal_first_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Normal000001', null);
  if v_status <> 'ok' then raise exception 'normal_second_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'Normal000001';
  if v_count <> 2 then raise exception 'normal_second_count: %', v_count; end if;

  select click_count into v_count
  from public.manage_short_link_secure(
    '00000000-0000-0000-0000-000000000101',
    '00000000-0000-0000-0000-000000000201',
    'read'
  );
  if v_count <> 2 then raise exception 'status_count: %', v_count; end if;

  for v_count in 1..3 loop
    select result_status into v_status
    from public.consume_short_link('Limit0000001', null);
    if v_status <> 'ok' then
      raise exception 'limit_success_%_status: %', v_count, v_status;
    end if;
  end loop;
  select result_status into v_status
  from public.consume_short_link('Limit0000001', null);
  if v_status <> 'limit_reached' then
    raise exception 'limit_fourth_status: %', v_status;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'Limit0000001';
  if v_count <> 3 then raise exception 'limit_final_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Protect00001', null);
  if v_status <> 'password_required' then
    raise exception 'protected_get_status: %', v_status;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'Protect00001';
  if v_count <> 0 then raise exception 'protected_get_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Protect00001', repeat('b', 64));
  if v_status <> 'incorrect_password' then
    raise exception 'protected_wrong_status: %', v_status;
  end if;
  select click_count into v_count
  from public.short_links where short_code = 'Protect00001';
  if v_count <> 0 then raise exception 'protected_wrong_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Protect00001', repeat('a', 64));
  if v_status <> 'ok' then raise exception 'protected_correct_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'Protect00001';
  if v_count <> 1 then raise exception 'protected_correct_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Expired00001', null);
  if v_status <> 'expired' then raise exception 'expired_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'Expired00001';
  if v_count <> 0 then raise exception 'expired_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Disable00001', null);
  if v_status <> 'disabled' then raise exception 'disabled_status: %', v_status; end if;
  select click_count into v_count
  from public.short_links where short_code = 'Disable00001';
  if v_count <> 0 then raise exception 'disabled_count: %', v_count; end if;

  select result_status into v_status
  from public.consume_short_link('Absent00001', null);
  if v_status <> 'not_found' then raise exception 'not_found_status: %', v_status; end if;
end;
$$;

select 'click_count tests passed' as result;
rollback;
