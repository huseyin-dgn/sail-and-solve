-- Private tables are never exposed through PostgREST. Each entry point checks
-- auth.uid(); no client-supplied UUID is an authorization source.
create schema if not exists app_private;
revoke all on schema app_private from public, anon, authenticated;
create table app_private.owner_links (
  owner uuid primary key references auth.users(id) on delete cascade,
  local_profile text not null unique check (local_profile ~ '^[a-f0-9]{32}$'),
  version integer not null default 1 check(version=1),
  created_at timestamptz not null default now()
);
alter table app_private.owner_links enable row level security;
revoke all on app_private.owner_links from public,anon,authenticated;

create function public.bind_local_profile(p_local_profile text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare u uuid := auth.uid(); r app_private.owner_links;
begin
  if u is null then raise exception 'authentication_required' using errcode='42501'; end if;
  if p_local_profile !~ '^[a-f0-9]{32}$' then raise exception 'invalid_profile'; end if;
  insert into app_private.owner_links(owner,local_profile) values(u,p_local_profile)
    on conflict(owner) do nothing;
  select * into r from app_private.owner_links where owner=u;
  if r.local_profile<>p_local_profile then raise exception 'owner_mapping_conflict'; end if;
  return jsonb_build_object('version',r.version,'owner',u,'localProfile',r.local_profile);
end $$;
create function public.my_owner_mapping() returns jsonb
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('version',version,'owner',owner,'localProfile',local_profile)
 from app_private.owner_links where owner=auth.uid() and auth.uid() is not null
$$;
-- Deletion is requested through the authenticated Dart API, which verifies the
-- token with GoTrue first and calls the Auth admin endpoint for that user only.
revoke all on function public.bind_local_profile(text),public.my_owner_mapping() from public,anon;
grant execute on function public.bind_local_profile(text),public.my_owner_mapping() to authenticated;
