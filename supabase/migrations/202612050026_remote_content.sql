-- Immutable, server-verified small content releases. Exact UTF-8 bytes are
-- hashed; do not reserialize numeric JSON across Dart VM/Web for verification.
create table app_private.remote_content_packs (
 id uuid primary key,
 digest text not null check(digest ~ '^[a-f0-9]{64}$'),
 payload text not null check(octet_length(payload) between 1 and 120000),
 levels integer not null check(levels between 1 and 3),
 operator_id uuid not null,
 published_at timestamptz not null default now()
);
alter table app_private.remote_content_packs enable row level security;
revoke all on app_private.remote_content_packs from public,anon,authenticated,service_role;
create trigger remote_content_immutable before update or delete on app_private.remote_content_packs for each row execute function app_private.config_immutable();

create function app_private.content_publisher(p_owner uuid,p_session uuid,p_recent boolean) returns uuid
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare op uuid;
begin
 if p_owner is null or p_session is null or p_recent is distinct from true then raise exception 'reauthentication_required'; end if;
 if not public.service_session_active(p_owner,p_session) or not exists(select 1 from auth.users where id=p_owner and email_confirmed_at is not null and not coalesce(is_anonymous,false)) then raise exception 'revoked_session'; end if;
 perform app_private.subject_lock(p_owner,true);
 if not public.service_session_active(p_owner,p_session) then raise exception 'revoked_session'; end if;
 select operator_id into op from app_private.config_admins where owner=p_owner and role='publisher';
 if not found then raise exception 'admin_forbidden'; end if;
 return op;
end $$;
revoke all on function app_private.content_publisher(uuid,uuid,boolean) from public,anon,authenticated,service_role;

-- Check authorization and budget before the isolated Core replay. Publish will
-- check again, so a role/session/closure change during replay cannot authorize it.
create function public.service_content_preflight(p_owner uuid,p_session uuid,p_recent boolean) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.content_publisher(p_owner,p_session,p_recent);
 perform app_private.budget('content/publish/'||p_owner::text,5);
 perform app_private.budget('content/publish/global',10);
 return true;
end $$;
create function public.service_content_publish(p_owner uuid,p_session uuid,p_recent boolean,p_payload text,p_digest text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare op uuid; j jsonb; pack_id uuid; n integer; old app_private.remote_content_packs;
begin
 op:=app_private.content_publisher(p_owner,p_session,p_recent);
 if p_payload is null or octet_length(p_payload) not between 1 and 120000 or p_digest is null or p_digest !~ '^[a-f0-9]{64}$' or encode(extensions.digest(p_payload,'sha256'),'hex')<>p_digest then raise exception 'invalid_payload'; end if;
 begin j:=p_payload::jsonb; exception when others then raise exception 'invalid_payload'; end;
 if jsonb_typeof(j) is distinct from 'object' or (select count(*) from jsonb_object_keys(j))<>3 or j->'schema' is distinct from '1'::jsonb or jsonb_typeof(j->'id') is distinct from 'string' or j->>'id' !~ '^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$' or jsonb_typeof(j->'entries') is distinct from 'array' then raise exception 'invalid_payload'; end if;
 pack_id:=(j->>'id')::uuid; n:=jsonb_array_length(j->'entries');
 if n not between 1 and 3 then raise exception 'invalid_payload'; end if;
 perform pg_advisory_xact_lock(390026);
 select * into old from app_private.remote_content_packs where id=pack_id;
 if found then
  if old.digest<>p_digest or old.payload<>p_payload then raise exception 'operation_conflict'; end if;
 else
  if pg_database_size(current_database())>=350000000 or (select count(*) from app_private.remote_content_packs)>=16 then raise exception 'operation_limit'; end if;
  insert into app_private.remote_content_packs(id,digest,payload,levels,operator_id) values(pack_id,p_digest,p_payload,n,op);
 end if;
 return jsonb_build_object('id',pack_id,'digest',p_digest,'levels',n);
end $$;
create function public.service_content_list() returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('content/read',120);
 return jsonb_build_object('packs',coalesce((select jsonb_agg(jsonb_build_object('id',id,'digest',digest,'levels',levels) order by published_at desc,id) from app_private.remote_content_packs),'[]'::jsonb));
end $$;
create function public.service_content_get(p_id uuid) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('content/read',120);
 return (select jsonb_build_object('id',id,'digest',digest,'payload',payload) from app_private.remote_content_packs where id=p_id);
end $$;
revoke all on function public.service_content_preflight(uuid,uuid,boolean),public.service_content_publish(uuid,uuid,boolean,text,text),public.service_content_list(),public.service_content_get(uuid) from public,anon,authenticated;
grant execute on function public.service_content_preflight(uuid,uuid,boolean),public.service_content_publish(uuid,uuid,boolean,text,text),public.service_content_list(),public.service_content_get(uuid) to service_role;
