create function public.service_econ_budget(p_owner uuid) returns boolean language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('econ/global',120);
 perform app_private.budget('econ/'||p_owner::text,20);
 return true;
end $$;
revoke all on function public.service_econ_budget(uuid) from public,anon,authenticated;
grant execute on function public.service_econ_budget(uuid) to service_role;
