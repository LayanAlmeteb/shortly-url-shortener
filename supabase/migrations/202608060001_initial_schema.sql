create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

create table public.short_links (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  short_code text not null unique check (short_code ~ '^[A-Za-z0-9_-]{8,16}$'),
  original_url text not null check (
    length(original_url) between 10 and 8192
    and original_url ~ '^https?://'
    and original_url !~ '[[:cntrl:]]'
  ),
  password_hash text,
  expires_at timestamptz,
  max_clicks integer check (max_clicks between 1 and 1000000),
  click_count bigint not null default 0 check (click_count >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint verifier_hash_format check (
    password_hash is null or password_hash like '$2%'
  )
);

create index short_links_owner_created_idx
  on public.short_links (owner_id, created_at desc);
create index short_links_expiration_idx
  on public.short_links (expires_at)
  where expires_at is not null;

create table public.creation_rate_limits (
  rate_key text not null,
  bucket_start timestamptz not null,
  request_count integer not null default 1,
  primary key (rate_key, bucket_start)
);

alter table public.short_links enable row level security;
alter table public.short_links force row level security;
alter table public.creation_rate_limits enable row level security;
alter table public.creation_rate_limits force row level security;

-- No client policies are intentional: all access goes through audited Edge
-- Functions using the service role. The service-role key never enters Flutter.
revoke all on public.short_links from anon, authenticated;
revoke all on public.creation_rate_limits from anon, authenticated;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger short_links_updated_at
before update on public.short_links
for each row execute function public.set_updated_at();

create or replace function public.generate_short_code()
returns text
language sql
volatile
set search_path = pg_catalog, extensions
as $$
  select substr(
    translate(encode(gen_random_bytes(12), 'base64'), '+/=', 'xyz'),
    1,
    12
  );
$$;

create or replace function public.check_create_rate_limit(p_key text)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  v_bucket timestamptz := date_trunc('minute', clock_timestamp());
  v_count integer;
begin
  if p_key is null or length(p_key) < 32 then
    return false;
  end if;

  insert into public.creation_rate_limits(rate_key, bucket_start, request_count)
  values (p_key, v_bucket, 1)
  on conflict (rate_key, bucket_start)
  do update set request_count = public.creation_rate_limits.request_count + 1
  returning request_count into v_count;

  if random() < 0.02 then
    delete from public.creation_rate_limits
    where bucket_start < now() - interval '1 day';
  end if;

  return v_count <= 10;
end;
$$;

create or replace function public.create_short_link_secure(
  p_owner_id uuid,
  p_original_url text,
  p_password_verifier text default null,
  p_expires_at timestamptz default null,
  p_max_clicks integer default null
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
set search_path = pg_catalog, public, extensions
as $$
declare
  v_code text;
  v_attempt integer := 0;
  v_link public.short_links%rowtype;
begin
  if p_owner_id is null then raise exception 'owner_required'; end if;
  if p_original_url is null or length(p_original_url) > 8192 or
     p_original_url !~ '^https?://' or p_original_url ~ '[[:cntrl:]]' then
    raise exception 'invalid_url';
  end if;
  if p_password_verifier is not null and
     p_password_verifier !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_password_verifier';
  end if;
  if p_expires_at is not null and p_expires_at <= now() then
    raise exception 'invalid_expiration';
  end if;
  if p_max_clicks is not null and (p_max_clicks < 1 or p_max_clicks > 1000000) then
    raise exception 'invalid_click_limit';
  end if;

  loop
    v_attempt := v_attempt + 1;
    v_code := public.generate_short_code();
    begin
      insert into public.short_links (
        owner_id, short_code, original_url, password_hash, expires_at, max_clicks
      ) values (
        p_owner_id,
        v_code,
        p_original_url,
        case when p_password_verifier is null then null
             else crypt(p_password_verifier, gen_salt('bf', 12)) end,
        p_expires_at,
        p_max_clicks
      ) returning * into v_link;
      exit;
    exception when unique_violation then
      if v_attempt >= 8 then raise exception 'short_code_collision'; end if;
    end;
  end loop;

  return query select
    v_link.id, v_link.short_code, v_link.original_url, v_link.expires_at,
    v_link.max_clicks, v_link.click_count, v_link.is_active,
    v_link.password_hash is not null, v_link.created_at, v_link.updated_at;
end;
$$;

-- This function is the only path that increments click_count. SELECT FOR UPDATE
-- serializes concurrent opens, so a click limit cannot be exceeded.
create or replace function public.consume_short_link(
  p_short_code text,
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
  -- Required validation order: exists, active, expiration, limit, password.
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

  update public.short_links
  set click_count = click_count + 1
  where public.short_links.id = v_link.id;

  return query select 'ok'::text, v_link.original_url;
end;
$$;

revoke all on function public.generate_short_code() from public, anon, authenticated;
revoke all on function public.check_create_rate_limit(text) from public, anon, authenticated;
revoke all on function public.create_short_link_secure(uuid, text, text, timestamptz, integer) from public, anon, authenticated;
revoke all on function public.consume_short_link(text, text) from public, anon, authenticated;
grant execute on function public.check_create_rate_limit(text) to service_role;
grant execute on function public.create_short_link_secure(uuid, text, text, timestamptz, integer) to service_role;
grant execute on function public.consume_short_link(text, text) to service_role;
