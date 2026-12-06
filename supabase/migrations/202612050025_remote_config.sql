-- GC-39: versioned bounded remote presentation policy, never an economy writer.
-- Old migrations and durable game/financial identities are intentionally unchanged.
create function app_private.config_valid(p jsonb) returns boolean
language plpgsql immutable set search_path=pg_catalog as $$
declare k text;
begin
 if jsonb_typeof(p) is distinct from 'object' or octet_length(p::text)>8192 then return false; end if;
 if (select count(*) from jsonb_object_keys(p))<>11 or not (p ?& array['maintenance','ranked','social','store','push','remoteContent','minimumBuild','betaVisible','dailyCount','announcementTr','announcementEn']) then return false; end if;
 foreach k in array array['maintenance','ranked','social','store','push','remoteContent'] loop
  if jsonb_typeof(p->k) is distinct from 'boolean' then return false; end if;
 end loop;
 foreach k in array array['minimumBuild','betaVisible','dailyCount'] loop
  if jsonb_typeof(p->k) is distinct from 'number' or p->>k !~ '^[0-9]{1,7}$' then return false; end if;
 end loop;
 if (p->>'minimumBuild')::integer not between 1 and 1000000 or (p->>'betaVisible')::integer not between 0 and 39 or (p->>'dailyCount')::integer not between 1 and 12 then return false; end if;
 foreach k in array array['announcementTr','announcementEn'] loop
  if jsonb_typeof(p->k) is distinct from 'string' or length(p->>k)>240 or octet_length(p->>k)>960 or exists(select 1 from generate_series(1,length(p->>k)) as chars(n) where ascii(substr(p->>k,n,1)) between 0 and 31 or ascii(substr(p->>k,n,1)) between 127 and 159) then return false; end if;
 end loop;
 return true;
end $$;
revoke all on function app_private.config_valid(jsonb) from public,anon,authenticated,service_role;

create table app_private.config_revisions (
 revision integer primary key check(revision between 1 and 512),
 payload jsonb not null check(app_private.config_valid(payload)),
 source_revision integer references app_private.config_revisions(revision),
 operator_id uuid,
 created_at timestamptz not null default now(),
 check(source_revision is null or source_revision<revision)
);
insert into app_private.config_revisions(revision,payload) values(1,
 '{"maintenance":false,"ranked":true,"social":true,"store":true,"push":true,"remoteContent":true,"minimumBuild":1,"betaVisible":39,"dailyCount":3,"announcementTr":"","announcementEn":""}'::jsonb);
create table app_private.config_head (
 singleton boolean primary key default true check(singleton),
 revision integer not null references app_private.config_revisions(revision),
 draft_version bigint not null default 0 check(draft_version between 0 and 9007199254740991),
 draft jsonb check(draft is null or app_private.config_valid(draft)),
 draft_operator uuid,
 check((draft is null)=(draft_operator is null))
);
insert into app_private.config_head(singleton,revision) values(true,1);
create table app_private.config_admins (
 owner uuid primary key references auth.users(id) on delete cascade,
 operator_id uuid not null unique default gen_random_uuid(),
 role text not null check(role in ('viewer','editor','publisher','auditor'))
);
alter table app_private.config_revisions enable row level security;
alter table app_private.config_head enable row level security;
alter table app_private.config_admins enable row level security;
revoke all on app_private.config_revisions,app_private.config_head,app_private.config_admins from public,anon,authenticated,service_role;

-- Revision records cannot be rewritten by application operations.
create function app_private.config_immutable() returns trigger
language plpgsql set search_path=pg_catalog as $$
begin raise exception 'operation_conflict'; end $$;
create trigger config_immutable before update or delete on app_private.config_revisions
 for each row execute function app_private.config_immutable();
revoke all on function app_private.config_immutable() from public,anon,authenticated,service_role;

create function app_private.config_current() returns jsonb
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('revision',r.revision,'config',r.payload)
 from app_private.config_head h join app_private.config_revisions r on r.revision=h.revision where h.singleton;
$$;
create function app_private.config_allowed(p_flag text) returns boolean
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select coalesce((select not (r.payload->>'maintenance')::boolean and (r.payload->>p_flag)::boolean
  from app_private.config_head h join app_private.config_revisions r on r.revision=h.revision where h.singleton
  and p_flag in ('ranked','social','store','push')),false);
$$;
create function app_private.config_require(p_flag text) returns void
language plpgsql stable security definer set search_path=pg_catalog as $$
begin if not app_private.config_allowed(p_flag) then raise exception 'config_paused'; end if; end $$;
revoke all on function app_private.config_current(),app_private.config_allowed(text),app_private.config_require(text) from public,anon,authenticated,service_role;

create function public.service_config_public() returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('config/public',240);
 return app_private.config_current();
end $$;
revoke all on function public.service_config_public() from public,anon,authenticated;
grant execute on function public.service_config_public() to service_role;

-- Membership is provisioned only by the existing trusted server operator, never
-- by the public admin panel. No default administrator and no email directory.
create function public.service_config_role(p_owner uuid,p_role text) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if p_owner is null or p_role is null or p_role not in ('viewer','editor','publisher','auditor','revoke') then raise exception 'invalid_payload'; end if;
 if p_role='revoke' then
  perform 1 from app_private.financial_subjects where id=p_owner for update;
  delete from app_private.config_admins where owner=p_owner;
  return true;
 end if;
 perform app_private.subject_lock(p_owner,true);
 if not exists(select 1 from auth.users where id=p_owner and email_confirmed_at is not null and not coalesce(is_anonymous,false)) then raise exception 'verified_account_required'; end if;
 perform pg_advisory_xact_lock(390025);
 if not exists(select 1 from app_private.config_admins where owner=p_owner) and (select count(*) from app_private.config_admins)>=32 then raise exception 'operation_limit'; end if;
 insert into app_private.config_admins(owner,role) values(p_owner,p_role) on conflict(owner) do update set role=excluded.role;
 return true;
end $$;
revoke all on function public.service_config_role(uuid,text) from public,anon,authenticated;
grant execute on function public.service_config_role(uuid,text) to service_role;

create function app_private.config_admin_view(p_role text) returns jsonb
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('role',p_role,'active',app_private.config_current(),
 'draftVersion',h.draft_version,'draft',h.draft,'history',coalesce((select jsonb_agg(jsonb_build_object(
 'revision',r.revision,'sourceRevision',r.source_revision,'createdAt',r.created_at,'operator',r.operator_id) order by r.revision desc)
 from (select * from app_private.config_revisions order by revision desc limit 20) r),'[]'::jsonb),'maximumRevisions',512)
 from app_private.config_head h where h.singleton;
$$;
revoke all on function app_private.config_admin_view(text) from public,anon,authenticated,service_role;

-- All actor/session/recent-proof fields are supplied only by the verified Dart
-- gateway. SQL rechecks current membership and live session under subject lock.
-- CAS fences stale browser tabs; rollback republishes old payload as a new rev.
create function public.service_config_admin(p_owner uuid,p_session uuid,p_recent boolean,p_action text,p_args jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare a app_private.config_admins; h app_private.config_head; target integer; next_payload jsonb; n integer; keys_count integer; cursor_id uuid;
begin
 if p_owner is null or p_session is null or p_action is null or p_action not in ('view','stage','publish','rollback','finance','account') or jsonb_typeof(p_args) is distinct from 'object' or octet_length(p_args::text)>10000 then raise exception 'invalid_payload'; end if;
 if not public.service_session_active(p_owner,p_session) or not exists(select 1 from auth.users where id=p_owner and email_confirmed_at is not null and not coalesce(is_anonymous,false)) then raise exception 'revoked_session'; end if;
 perform app_private.subject_lock(p_owner,true);
 if not public.service_session_active(p_owner,p_session) then raise exception 'revoked_session'; end if;
 select * into a from app_private.config_admins where owner=p_owner;
 if not found then raise exception 'admin_forbidden'; end if;
 perform app_private.budget('config/admin/'||p_owner::text,20);
 perform app_private.budget('config/admin/global',120);
 select count(*) into keys_count from jsonb_object_keys(p_args);
 if p_action='view' then
  if keys_count<>0 then raise exception 'invalid_payload'; end if;
  return app_private.config_admin_view(a.role);
 end if;
 if p_action in ('finance','account') then
  if a.role<>'auditor' then raise exception 'admin_forbidden'; end if;
  if p_recent is distinct from true then raise exception 'reauthentication_required'; end if;
  if p_action='finance' then
   if keys_count<>1 or not (p_args ? 'after') then raise exception 'invalid_payload'; end if;
   if p_args->'after'<>'null'::jsonb then
    if jsonb_typeof(p_args->'after') is distinct from 'string' then raise exception 'invalid_payload'; end if;
    begin cursor_id:=(p_args->>'after')::uuid; exception when invalid_text_representation then raise exception 'invalid_payload'; end;
   end if;
   return public.service_financial_report(cursor_id,20);
  end if;
  if keys_count<>1 or jsonb_typeof(p_args->'owner') is distinct from 'string' then raise exception 'invalid_payload'; end if;
  begin cursor_id:=(p_args->>'owner')::uuid; exception when invalid_text_representation then raise exception 'invalid_payload'; end;
  return jsonb_build_object('closure',public.service_closure_status(cursor_id));
 end if;
 if (p_action='stage' and a.role not in ('editor','publisher')) or (p_action<>'stage' and a.role<>'publisher') then raise exception 'admin_forbidden'; end if;
 if p_recent is distinct from true then raise exception 'reauthentication_required'; end if;
 if jsonb_typeof(p_args->'expectedRevision') is distinct from 'number' or p_args->>'expectedRevision' !~ '^[0-9]{1,3}$'
  or jsonb_typeof(p_args->'expectedDraft') is distinct from 'number' or p_args->>'expectedDraft' !~ '^[0-9]{1,16}$' then raise exception 'invalid_payload'; end if;
 select * into h from app_private.config_head where singleton for update;
 if (p_args->>'expectedRevision')::integer<>h.revision or (p_args->>'expectedDraft')::bigint<>h.draft_version then raise exception 'revision_conflict'; end if;
 if p_action='stage' then
  if keys_count<>3 or not (p_args ? 'config') or not app_private.config_valid(p_args->'config') then raise exception 'invalid_payload'; end if;
  update app_private.config_head set draft=p_args->'config',draft_operator=a.operator_id,draft_version=draft_version+1 where singleton;
  return app_private.config_admin_view(a.role);
 elsif p_action='publish' then
  if keys_count<>2 or h.draft is null then raise exception 'invalid_payload'; end if;
  next_payload:=h.draft;
 else
  if keys_count<>3 or jsonb_typeof(p_args->'targetRevision') is distinct from 'number' or p_args->>'targetRevision' !~ '^[0-9]{1,3}$' then raise exception 'invalid_payload'; end if;
  target:=(p_args->>'targetRevision')::integer;
  if target>=h.revision then raise exception 'invalid_payload'; end if;
  select payload into next_payload from app_private.config_revisions where revision=target;
  if not found then raise exception 'invalid_payload'; end if;
 end if;
 -- Never prune history or rewrite old revisions to make room. A full history
 -- requires an explicit reviewed migration; no automatic activation of providers.
 if h.revision>=512 then raise exception 'operation_limit'; end if;
 n:=h.revision+1;
 insert into app_private.config_revisions(revision,payload,source_revision,operator_id) values(n,next_payload,target,a.operator_id);
 update app_private.config_head set revision=n,draft=null,draft_operator=null,draft_version=draft_version+1 where singleton;
 return app_private.config_admin_view(a.role);
end $$;
revoke all on function public.service_config_admin(uuid,uuid,boolean,text,jsonb) from public,anon,authenticated;
grant execute on function public.service_config_admin(uuid,uuid,boolean,text,jsonb) to service_role;

-- Held financial closure removes the operator grant and any unpublished draft
-- by that operator. Published config audit uses an unlinked random operator ID.
create function app_private.config_role_draft_cleanup() returns trigger
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if tg_op='DELETE' then
  update app_private.config_head set draft=null,draft_operator=null,draft_version=draft_version+1 where singleton and draft_operator=old.operator_id;
  return old;
 end if;
 if new.role not in ('editor','publisher') then
  update app_private.config_head set draft=null,draft_operator=null,draft_version=draft_version+1 where singleton and draft_operator=old.operator_id;
 end if;
 return new;
end $$;
create trigger config_role_draft_cleanup after delete or update of role on app_private.config_admins for each row execute function app_private.config_role_draft_cleanup();
revoke all on function app_private.config_role_draft_cleanup() from public,anon,authenticated,service_role;

create function app_private.config_close() returns trigger
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if old.state='active' and new.state<>'active' then
  delete from app_private.config_admins where owner=new.id;
 end if;
 return new;
end $$;
create trigger config_close after update of state on app_private.financial_subjects for each row execute function app_private.config_close();
revoke all on function app_private.config_close() from public,anon,authenticated,service_role;

-- Old backups may contain revoked operator grants or stale draft state. Require
-- explicit re-provisioning after quarantine; do not resurrect admin access.
create function app_private.config_restore() returns trigger
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if new.quarantine and (not old.quarantine or new.restore_id is distinct from old.restore_id) then
  delete from app_private.config_admins;
  update app_private.config_head set draft=null,draft_operator=null,draft_version=draft_version+1 where singleton;
 end if;
 return new;
end $$;
create trigger config_restore after update on app_private.recovery_state for each row execute function app_private.config_restore();
revoke all on function app_private.config_restore() from public,anon,authenticated,service_role;

-- Admission gates are evaluated at each new operation. Already-admitted/in-flight
-- work can finish. Recovery, settlement, claims, closure and reads stay available.
create or replace function public.service_rank_issue(p_owner uuid,p_run uuid,p_seed bigint,p_initial text) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
begin
 perform app_private.subject_lock(p_owner,true);
 perform app_private.config_require('ranked');
 return public.gc34_rank_issue_impl(p_owner,p_run,p_seed,p_initial);
end $$;

alter function public.service_econ_intent(uuid,uuid,text,integer,boolean) rename to gc39_econ_intent_impl;
revoke all on function public.gc39_econ_intent_impl(uuid,uuid,text,integer,boolean) from public,anon,authenticated,service_role;
create function public.service_econ_intent(p_owner uuid,p_operation uuid,p_product text,p_policy integer,p_provider boolean default false) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.econ_owner(p_owner);
 -- Exact retries (including archived canonical intents) go through the original
 -- owner/digest/policy checks even during a pause. No receipt is reconstructed.
 if not exists(select 1 from app_private.econ_intents where id=p_operation and owner=p_owner) then perform app_private.config_require('store'); end if;
 return public.gc39_econ_intent_impl(p_owner,p_operation,p_product,p_policy,p_provider);
end $$;
revoke all on function public.service_econ_intent(uuid,uuid,text,integer,boolean) from public,anon,authenticated;
grant execute on function public.service_econ_intent(uuid,uuid,text,integer,boolean) to service_role;

alter function public.service_social(uuid,uuid,text,uuid) rename to gc39_social_impl;
revoke all on function public.gc39_social_impl(uuid,uuid,text,uuid) from public,anon,authenticated,service_role;
create function public.service_social(p_owner uuid,p_session uuid,p_action text,p_target uuid default null) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if p_action in ('send','enable','rotate') then perform app_private.config_require('social'); end if;
 return public.gc39_social_impl(p_owner,p_session,p_action,p_target);
end $$;
revoke all on function public.service_social(uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.service_social(uuid,uuid,text,uuid) to service_role;

alter function public.service_push_device(uuid,uuid,text,jsonb) rename to gc39_push_device_impl;
alter function public.service_push_claim() rename to gc39_push_claim_impl;
alter function public.service_push_check(uuid,uuid,text,uuid) rename to gc39_push_check_impl;
revoke all on function public.gc39_push_device_impl(uuid,uuid,text,jsonb),public.gc39_push_claim_impl(),public.gc39_push_check_impl(uuid,uuid,text,uuid) from public,anon,authenticated,service_role;
create function public.service_push_device(p_owner uuid,p_session uuid,p_action text,p_config jsonb default null) returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if p_action='register' then perform app_private.config_require('push'); end if;
 return public.gc39_push_device_impl(p_owner,p_session,p_action,p_config);
end $$;
create function public.service_push_claim() returns jsonb
language plpgsql security definer set search_path=pg_catalog as $$
begin
 if not app_private.config_allowed('push') then return null; end if;
 return public.gc39_push_claim_impl();
end $$;
create function public.service_push_check(p_session uuid,p_attempt uuid,p_hash text,p_edge uuid) returns boolean
language sql stable security definer set search_path=pg_catalog as $$
 select app_private.config_allowed('push') and public.gc39_push_check_impl(p_session,p_attempt,p_hash,p_edge);
$$;
revoke all on function public.service_push_device(uuid,uuid,text,jsonb),public.service_push_claim(),public.service_push_check(uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.service_push_device(uuid,uuid,text,jsonb),public.service_push_claim(),public.service_push_check(uuid,uuid,text,uuid) to service_role;
