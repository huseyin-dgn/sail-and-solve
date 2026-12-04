create function public.service_econ_deletion_check(p_owner uuid) returns boolean language sql security definer set search_path=pg_catalog,app_private as $$
 select not exists(select 1 from app_private.econ_intents where owner=p_owner);
$$;
revoke all on function public.service_econ_deletion_check(uuid) from public,anon,authenticated;
grant execute on function public.service_econ_deletion_check(uuid) to service_role;
