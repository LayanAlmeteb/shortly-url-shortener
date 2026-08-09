create or replace function public.inspect_short_link(
  p_short_code text,
  p_password_verifier text default null
)
returns table (result_status text, destination_url text)
language plpgsql
stable
security definer
set search_path = pg_catalog, public, extensions
as $$
declare
  v_link public.short_links%rowtype;
begin
  select * into v_link
  from public.short_links
  where short_code = p_short_code;

  if not found then
    return query select 'not_found'::text, null::text;
    return;
  end if;
  if not v_link.is_active then
    return query select 'disabled'::text, null::text;
    return;
  end if;
  if v_link.expires_at is not null and v_link.expires_at <= now() then
    return query select 'expired'::text, null::text;
    return;
  end if;
  if v_link.max_clicks is not null and v_link.click_count >= v_link.max_clicks then
    return query select 'limit_reached'::text, null::text;
    return;
  end if;
  if v_link.password_hash is not null then
    if p_password_verifier is null then
      return query select 'password_required'::text, null::text;
      return;
    end if;
    if p_password_verifier !~ '^[a-f0-9]{64}$' or
       crypt(p_password_verifier, v_link.password_hash) <> v_link.password_hash then
      return query select 'incorrect_password'::text, null::text;
      return;
    end if;
  end if;

  return query select 'ok'::text, v_link.original_url;
end;
$$;

create or replace function public.consume_short_link_validated(
  p_short_code text,
  p_expected_destination text,
  p_password_verifier text default null
)
returns table (result_status text, destination_url text)
language plpgsql
security definer
set search_path = pg_catalog, public, extensions
as $$
declare
  v_link public.short_links%rowtype;
begin
  select * into v_link
  from public.short_links
  where short_code = p_short_code
  for update;

  if not found then
    return query select 'not_found'::text, null::text;
    return;
  end if;
  if not v_link.is_active then
    return query select 'disabled'::text, null::text;
    return;
  end if;
  if v_link.expires_at is not null and v_link.expires_at <= now() then
    return query select 'expired'::text, null::text;
    return;
  end if;
  if v_link.max_clicks is not null and v_link.click_count >= v_link.max_clicks then
    return query select 'limit_reached'::text, null::text;
    return;
  end if;
  if v_link.password_hash is not null then
    if p_password_verifier is null then
      return query select 'password_required'::text, null::text;
      return;
    end if;
    if p_password_verifier !~ '^[a-f0-9]{64}$' or
       crypt(p_password_verifier, v_link.password_hash) <> v_link.password_hash then
      return query select 'incorrect_password'::text, null::text;
      return;
    end if;
  end if;
  if p_expected_destination is null or
     v_link.original_url is distinct from p_expected_destination then
    return query select 'destination_changed'::text, null::text;
    return;
  end if;

  update public.short_links
  set click_count = click_count + 1
  where public.short_links.id = v_link.id;

  return query select 'ok'::text, v_link.original_url;
end;
$$;

revoke all on function public.inspect_short_link(text, text)
  from public, anon, authenticated;
revoke all on function public.consume_short_link_validated(text, text, text)
  from public, anon, authenticated;
grant execute on function public.inspect_short_link(text, text)
  to service_role;
grant execute on function public.consume_short_link_validated(text, text, text)
  to service_role;
