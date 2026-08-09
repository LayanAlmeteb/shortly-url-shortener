begin;

insert into auth.users (id, aud, role)
values ('00000000-0000-0000-0000-000000000301', 'authenticated', 'authenticated');

do $$
declare
  v_candidate text;
begin
  insert into public.short_links (owner_id, short_code, original_url)
  values (
    '00000000-0000-0000-0000-000000000301',
    'AbCdEf123456',
    'https://example.com/canonical'
  );

  foreach v_candidate in array array[
    'AbCdEf12345',
    'AbCdEf1234567',
    'AbCdEf_23456',
    'AbCdEf-23456',
    'AbCdEf!23456'
  ] loop
    begin
      insert into public.short_links (owner_id, short_code, original_url)
      values (
        '00000000-0000-0000-0000-000000000301',
        v_candidate,
        'https://example.com/noncanonical'
      );
      raise exception 'noncanonical_short_code_accepted: %', v_candidate;
    exception
      when check_violation then null;
    end;
  end loop;

  if exists (
    select 1
    from generate_series(1, 1000)
    where public.generate_short_code() !~ '^[A-Za-z0-9]{12}$'
  ) then
    raise exception 'generator_returned_noncanonical_short_code';
  end if;
end;
$$;

select 'short-code format tests passed' as result;
rollback;
