-- Pseudonymous financial subjects retain the original UUID/AAD/receipt owner.
-- No receipt, provider identity, token or balance is rewritten or erased.
create table app_private.financial_subjects (
 id uuid primary key,
 auth_owner uuid unique references auth.users(id) on delete set null,
 state text not null default 'active' check(state in ('active','held','ready','approved','closed')),
 operation uuid unique, requested_at timestamptz, closed_at timestamptz,
 approval_ref text check(length(approval_ref) between 1 and 128)
);
insert into app_private.financial_subjects(id,auth_owner) select id,id from auth.users;
alter table app_private.financial_subjects enable row level security;
revoke all on app_private.financial_subjects from public,anon,authenticated,service_role;

alter table app_private.econ_accounts drop constraint econ_accounts_owner_fkey;
alter table app_private.econ_accounts add foreign key(owner) references app_private.financial_subjects(id);
alter table app_private.econ_intents drop constraint econ_intents_owner_fkey;
alter table app_private.econ_intents add foreign key(owner) references app_private.financial_subjects(id);
alter table app_private.econ_ledger drop constraint econ_ledger_owner_fkey;
alter table app_private.econ_ledger add foreign key(owner) references app_private.financial_subjects(id);
alter table app_private.econ_entitlements drop constraint econ_entitlements_owner_fkey;
alter table app_private.econ_entitlements add foreign key(owner) references app_private.financial_subjects(id);
alter table app_private.econ_play_tokens drop constraint econ_play_tokens_owner_fkey;
alter table app_private.econ_play_tokens add foreign key(owner) references app_private.financial_subjects(id);
alter table app_private.econ_provider_events add foreign key(owner) references app_private.financial_subjects(id);

create table app_private.recovery_state (
 singleton boolean primary key default true check(singleton),
 quarantine boolean not null default false, restore_id uuid, approval_ref text
);
insert into app_private.recovery_state(singleton) values(true);
alter table app_private.recovery_state enable row level security;
revoke all on app_private.recovery_state from public,anon,authenticated,service_role;

create function app_private.subject_lock(p_owner uuid, p_active boolean default true) returns void
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare s app_private.financial_subjects;
begin
 insert into app_private.financial_subjects(id,auth_owner)
 select id,id from auth.users where id=p_owner on conflict(id) do nothing;
 select * into s from app_private.financial_subjects where id=p_owner for update;
 if not found then raise exception 'authentication_required'; end if;
 if p_active and (s.state<>'active' or s.auth_owner is null) then raise exception 'account_closed'; end if;
 if p_active and (select quarantine from app_private.recovery_state where singleton) then raise exception 'restore_quarantine'; end if;
end $$;
revoke all on function app_private.subject_lock(uuid,boolean) from public,anon,authenticated,service_role;

create function public.service_account_access(p_owner uuid) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.subject_lock(p_owner,false);
 return exists(select 1 from app_private.financial_subjects where id=p_owner and auth_owner=p_owner and state='active');
end $$;
revoke all on function public.service_account_access(uuid) from public,anon,authenticated;
grant execute on function public.service_account_access(uuid) to service_role;

create function app_private.require_live_user() returns void
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare u uuid:=auth.uid(); s uuid;
begin
 if u is null then raise exception 'authentication_required' using errcode='42501'; end if;
 begin s:=(auth.jwt()->>'session_id')::uuid; exception when others then raise exception 'revoked_session' using errcode='42501'; end;
 if s is null or not public.service_session_active(u,s) then raise exception 'revoked_session' using errcode='42501'; end if;
 perform app_private.subject_lock(u,true);
end $$;
revoke all on function app_private.require_live_user() from public,anon,authenticated,service_role;

-- Wrap only exposed personal RPCs. Internal implementations have no client grants.
alter function public.bind_local_profile(text) rename to gc34_bind_impl;
alter function public.my_owner_mapping() rename to gc34_mapping_impl;
alter function public.cloud_get() rename to gc34_cloud_get_impl;
alter function public.cloud_put(bigint,uuid,text,text) rename to gc34_cloud_put_impl;
revoke all on function public.gc34_bind_impl(text),public.gc34_mapping_impl(),
 public.gc34_cloud_get_impl(),public.gc34_cloud_put_impl(bigint,uuid,text,text) from public,anon,authenticated,service_role;
create function public.bind_local_profile(p_local_profile text) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.require_live_user(); return public.gc34_bind_impl(p_local_profile); end $$;
create function public.my_owner_mapping() returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.require_live_user(); return public.gc34_mapping_impl(); end $$;
create function public.cloud_get() returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.require_live_user(); return public.gc34_cloud_get_impl(); end $$;
create function public.cloud_put(p_parent bigint,p_operation uuid,p_payload text,p_checksum text) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.require_live_user(); return public.gc34_cloud_put_impl(p_parent,p_operation,p_payload,p_checksum); end $$;
revoke all on function public.bind_local_profile(text),public.my_owner_mapping(),public.cloud_get(),public.cloud_put(bigint,uuid,text,text) from public,anon;
grant execute on function public.bind_local_profile(text),public.my_owner_mapping(),public.cloud_get(),public.cloud_put(bigint,uuid,text,text) to authenticated;

create or replace function app_private.econ_owner(p_owner uuid) returns void language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.subject_lock(p_owner,true);
 if not exists(select 1 from auth.users where id=p_owner and not is_anonymous and email_confirmed_at is not null) then raise exception 'verified_account_required';end if;
 insert into app_private.econ_accounts(owner) values(p_owner) on conflict do nothing;
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
end $$;

-- Match the same subject -> account -> intent lock order at closure/settlement.
create function app_private.closure_holds(p_owner uuid) returns jsonb language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('balance',coalesce((select balance from app_private.econ_accounts where owner=p_owner),0),
 'restricted',coalesce((select restricted from app_private.econ_accounts where owner=p_owner),false),
 'pending',(select count(*) from app_private.econ_intents where owner=p_owner and state in ('pending','review')),
 'unfinalized',(select count(*) from app_private.econ_intents where owner=p_owner and kind='iap' and state='committed'),
 'rights',(select count(*) from app_private.econ_entitlements where owner=p_owner and status='available'),
 'policyReview',exists(select 1 from app_private.econ_intents where owner=p_owner));
$$;
revoke all on function app_private.closure_holds(uuid) from public,anon,authenticated,service_role;
create function public.service_closure_status(p_owner uuid) returns jsonb language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('operation',operation,'state',state,'deleted',state='closed','holds',app_private.closure_holds(id))
 from app_private.financial_subjects where id=p_owner;
$$;
create function public.service_closure_request(p_owner uuid,p_operation uuid) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare s app_private.financial_subjects; h jsonb;
begin
 if p_operation is null then raise exception 'invalid_payload'; end if;
 perform app_private.subject_lock(p_owner,false);
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
 select * into s from app_private.financial_subjects where id=p_owner;
 if s.state<>'active' then return public.service_closure_status(p_owner); end if;
 h:=app_private.closure_holds(p_owner);
 update app_private.financial_subjects set operation=p_operation,requested_at=now(),
 state=case when h->>'policyReview'='true' then 'held' else 'ready' end where id=p_owner;
 -- Personal information is separated now, even when financial release is held.
 delete from app_private.cloud_versions where owner=p_owner;
 delete from app_private.cloud_operations where owner=p_owner;
 delete from app_private.cloud_heads where owner=p_owner;
 delete from app_private.owner_links where owner=p_owner;
 delete from app_private.ranked_best where owner=p_owner;
 delete from app_private.ranked_runs where owner=p_owner;
 delete from auth.sessions where user_id=p_owner;
 return public.service_closure_status(p_owner);
end $$;
create function public.service_closure_approve(p_owner uuid,p_operation uuid,p_approval_ref text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare s app_private.financial_subjects; h jsonb;
begin
 perform app_private.subject_lock(p_owner,false);
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
 select * into s from app_private.financial_subjects where id=p_owner;
 if s.operation is distinct from p_operation or s.state not in ('held','approved','closed') or
   p_approval_ref is null or length(p_approval_ref) not between 1 and 128 then raise exception 'invalid_payload'; end if;
 if s.state='closed' then return public.service_closure_status(p_owner); end if;
 h:=app_private.closure_holds(p_owner);
 if (h->>'balance')::bigint<>0 or (h->>'restricted')::boolean or
    (h->>'pending')::int<>0 or (h->>'unfinalized')::int<>0 or (h->>'rights')::int<>0 then raise exception 'financial_retention_review'; end if;
 update app_private.financial_subjects set state='approved',approval_ref=p_approval_ref where id=p_owner;
 return public.service_closure_status(p_owner);
end $$;
create or replace function public.service_econ_deletion_check(p_owner uuid) returns boolean
language sql security definer set search_path=pg_catalog,app_private as $$
 select not exists(select 1 from app_private.econ_intents where owner=p_owner) or
 exists(select 1 from app_private.financial_subjects where id=p_owner and state='approved');
$$;
create or replace function app_private.econ_delete_guard() returns trigger language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.subject_lock(old.id,false);
 if exists(select 1 from app_private.econ_intents where owner=old.id) and
    not exists(select 1 from app_private.financial_subjects where id=old.id and state='approved') then raise exception 'financial_retention_review'; end if;
 -- Even an admin must not erase unresolved value/rights after approval raced.
 if exists(select 1 from app_private.financial_subjects where id=old.id and state='approved') and
    (app_private.closure_holds(old.id) - 'policyReview') <> '{"balance":0,"restricted":false,"pending":0,"unfinalized":0,"rights":0}'::jsonb then raise exception 'financial_retention_review'; end if;
 return old;
end $$;
create function app_private.subject_closed() returns trigger language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 update app_private.financial_subjects set state='closed',auth_owner=null,closed_at=now() where id=old.id;
 return old;
end $$;
create trigger gc34_subject_closed after delete on auth.users for each row execute function app_private.subject_closed();
revoke all on function app_private.subject_closed() from public,anon,authenticated,service_role;
revoke all on function public.service_closure_status(uuid),public.service_closure_request(uuid,uuid),public.service_closure_approve(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.service_closure_status(uuid),public.service_closure_request(uuid,uuid),public.service_closure_approve(uuid,uuid,text) to service_role;

-- No direct cloud replay after logout; ranked finalization cannot cross closure.
alter function public.service_rank_issue(uuid,uuid,bigint,text) rename to gc34_rank_issue_impl;
alter function public.service_rank_finish(uuid,uuid,uuid,jsonb) rename to gc34_rank_finish_impl;
revoke all on function public.gc34_rank_issue_impl(uuid,uuid,bigint,text),public.gc34_rank_finish_impl(uuid,uuid,uuid,jsonb) from public,anon,authenticated,service_role;
create function public.service_rank_issue(p_owner uuid,p_run uuid,p_seed bigint,p_initial text) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.subject_lock(p_owner,true); return public.gc34_rank_issue_impl(p_owner,p_run,p_seed,p_initial); end $$;
create function public.service_rank_finish(p_owner uuid,p_run uuid,p_lease uuid,p_receipt jsonb) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
begin perform app_private.subject_lock(p_owner,true); return public.gc34_rank_finish_impl(p_owner,p_run,p_lease,p_receipt); end $$;
revoke all on function public.service_rank_issue(uuid,uuid,bigint,text),public.service_rank_finish(uuid,uuid,uuid,jsonb) from public,anon,authenticated;
grant execute on function public.service_rank_issue(uuid,uuid,bigint,text),public.service_rank_finish(uuid,uuid,uuid,jsonb) to service_role;

create function public.service_restore_prepare(p_restore uuid) returns boolean language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if p_restore is null then raise exception 'invalid_payload'; end if;
 update app_private.recovery_state set quarantine=true,restore_id=p_restore,approval_ref=null where singleton;
 delete from auth.sessions;
 update app_private.ranked_runs set expires_at=least(expires_at,now()),lease_until=null where receipt is null;
 update app_private.replay_leases set token=null,expires_at=null;
 return true;
end $$;
create function public.service_restore_release(p_restore uuid,p_approval_ref text) returns boolean language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if p_approval_ref is null or length(p_approval_ref) not between 1 and 128 then raise exception 'invalid_payload'; end if;
 update app_private.recovery_state set quarantine=false,approval_ref=p_approval_ref where singleton and restore_id=p_restore;
 if not found then raise exception 'operation_conflict'; end if;
 return true;
end $$;
revoke all on function public.service_restore_prepare(uuid),public.service_restore_release(uuid,text) from public,anon,authenticated;
grant execute on function public.service_restore_prepare(uuid),public.service_restore_release(uuid,text) to service_role;
