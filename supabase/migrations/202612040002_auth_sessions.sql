create function public.service_session_active(p_owner uuid,p_session uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select exists(select 1 from auth.sessions where id=p_session and user_id=p_owner
   and (not_after is null or not_after>now()))
$$;
revoke all on function public.service_session_active(uuid,uuid) from public,anon,authenticated;
grant execute on function public.service_session_active(uuid,uuid) to service_role;
