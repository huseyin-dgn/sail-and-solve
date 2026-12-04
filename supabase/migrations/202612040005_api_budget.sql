create function public.service_api_budget(p_owner uuid) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('api/global',180);
 perform app_private.budget('api/'||p_owner::text,60);
 return true;
end $$;
revoke all on function public.service_api_budget(uuid) from public,anon,authenticated;
grant execute on function public.service_api_budget(uuid) to service_role;
