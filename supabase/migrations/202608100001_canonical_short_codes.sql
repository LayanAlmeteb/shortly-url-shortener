alter table public.short_links
  drop constraint short_links_short_code_check;

alter table public.short_links
  add constraint short_links_short_code_check
  check (short_code ~ '^[A-Za-z0-9]{12}$') not valid;

alter table public.short_links
  validate constraint short_links_short_code_check;
