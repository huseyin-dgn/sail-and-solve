create or replace function public.service_api_budget(p_owner uuid) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if p_owner is null then
  perform app_private.budget('api/global',180);
 else
  perform app_private.budget('api/'||p_owner::text,60);
 end if;
 return true;
end $$;
