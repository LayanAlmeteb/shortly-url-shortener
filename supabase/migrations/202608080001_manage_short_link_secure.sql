create or replace function public.manage_short_link_secure(
  p_owner_id uuid,
  p_link_id uuid,
  p_action text default 'read'
)
returns table (
  id uuid,
  short_code text,
  original_url text,
  expires_at timestamptz,
  max_clicks integer,
  click_count bigint,
  is_active boolean,
  is_password_protected boolean,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_link public.short_links%rowtype;
begin
  if p_owner_id is null or p_link_id is null then
    raise exception 'link_identity_required';
  end if;
  if p_action not in ('read', 'disable', 'reactivate', 'delete') then
    raise exception 'invalid_manage_action';
  end if;

  if p_action = 'delete' then
    delete from public.short_links
    where public.short_links.id = p_link_id
      and public.short_links.owner_id = p_owner_id
    returning * into v_link;
  elsif p_action = 'disable' then
    update public.short_links
    set is_active = false
    where public.short_links.id = p_link_id
      and public.short_links.owner_id = p_owner_id
    returning * into v_link;
  elsif p_action = 'reactivate' then
    update public.short_links
    set is_active = true
    where public.short_links.id = p_link_id
      and public.short_links.owner_id = p_owner_id
    returning * into v_link;
  else
    select * into v_link
    from public.short_links
    where public.short_links.id = p_link_id
      and public.short_links.owner_id = p_owner_id;
  end if;

  if not found then
    return;
  end if;

  return query select
    v_link.id,
    v_link.short_code,
    v_link.original_url,
    v_link.expires_at,
    v_link.max_clicks,
    v_link.click_count,
    v_link.is_active,
    v_link.password_hash is not null,
    v_link.created_at,
    v_link.updated_at;
end;
$$;

revoke all on function public.manage_short_link_secure(uuid, uuid, text)
  from public, anon, authenticated;
grant execute on function public.manage_short_link_secure(uuid, uuid, text)
  to service_role;
