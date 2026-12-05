-- A closing account cannot start business, but trusted reconciliation must still
-- settle a verified IAP issued BEFORE closure. The temporary state is protected
-- by the subject row lock and never visible outside this transaction.
create function app_private.settlement_enter(p_owner uuid,p_intent uuid) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare s app_private.financial_subjects;
begin
 perform app_private.subject_lock(p_owner,false);
 select * into s from app_private.financial_subjects where id=p_owner;
 if s.state='active' then return false; end if;
 if s.state<>'held' or s.auth_owner is null or not exists(select 1 from app_private.econ_intents
   where id=p_intent and owner=p_owner and kind='iap' and created_at<=s.requested_at
   and state in ('pending','committed','finalized')) then raise exception 'account_closed'; end if;
 if (select quarantine from app_private.recovery_state where singleton) then raise exception 'restore_quarantine'; end if;
 update app_private.financial_subjects set state='active' where id=p_owner;
 return true;
end $$;
create function app_private.settlement_leave(p_owner uuid,p_held boolean) returns void language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin if p_held then update app_private.financial_subjects set state='held' where id=p_owner; end if; end $$;
revoke all on function app_private.settlement_enter(uuid,uuid),app_private.settlement_leave(uuid,boolean) from public,anon,authenticated,service_role;
alter function public.service_econ_play_bind(uuid,uuid,text,jsonb) rename to gc34_play_bind_impl;
alter function public.service_econ_provider_grant(uuid,uuid,text,text,uuid) rename to gc34_grant_impl;
alter function public.service_econ_finalize(uuid,uuid,text) rename to gc34_finalize_impl;
revoke all on function public.gc34_play_bind_impl(uuid,uuid,text,jsonb),public.gc34_grant_impl(uuid,uuid,text,text,uuid),public.gc34_finalize_impl(uuid,uuid,text) from public,anon,authenticated,service_role;
create function public.service_econ_play_bind(p_owner uuid,p_intent uuid,p_identity text,p_sealed jsonb) returns boolean language plpgsql security definer set search_path=pg_catalog as $$
declare held boolean; result boolean;
begin held:=app_private.settlement_enter(p_owner,p_intent);
 result:=public.gc34_play_bind_impl(p_owner,p_intent,p_identity,p_sealed);
 perform app_private.settlement_leave(p_owner,held); return result; end $$;
create function public.service_econ_provider_grant(p_owner uuid,p_intent uuid,p_identity text,p_provider text,p_nonce uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare held boolean; result jsonb;
begin held:=app_private.settlement_enter(p_owner,p_intent);
 result:=public.gc34_grant_impl(p_owner,p_intent,p_identity,p_provider,p_nonce);
 perform app_private.settlement_leave(p_owner,held); return result; end $$;
create function public.service_econ_finalize(p_owner uuid,p_intent uuid,p_identity text) returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare held boolean; result jsonb;
begin held:=app_private.settlement_enter(p_owner,p_intent);
 result:=public.gc34_finalize_impl(p_owner,p_intent,p_identity);
 perform app_private.settlement_leave(p_owner,held); return result; end $$;
revoke all on function public.service_econ_play_bind(uuid,uuid,text,jsonb),public.service_econ_provider_grant(uuid,uuid,text,text,uuid),public.service_econ_finalize(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.service_econ_play_bind(uuid,uuid,text,jsonb),public.service_econ_provider_grant(uuid,uuid,text,text,uuid),public.service_econ_finalize(uuid,uuid,text) to service_role;

-- Explicit operator disposition of an UNUSED hint: restore its frozen purchase
-- value once, retain the immutable debit and add an immutable compensating row.
-- This never repairs an audit discrepancy or accepts a client amount.
create function public.service_closure_refund_right(p_owner uuid,p_entitlement uuid,p_operation uuid,p_approval_ref text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare e app_private.econ_entitlements; i app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 if p_operation is null or p_approval_ref is null or length(p_approval_ref) not between 1 and 128 then raise exception 'invalid_payload'; end if;
 perform app_private.subject_lock(p_owner,false);
 select * into a from app_private.econ_accounts where owner=p_owner for update;
 select * into e from app_private.econ_entitlements where id=p_entitlement and owner=p_owner for update;
 if not found then raise exception 'entitlement_unavailable'; end if;
 select receipt into result from app_private.econ_ledger where intent=e.id and purpose='closure-right-refund';
 if found then
  if result->>'operation' is distinct from p_operation::text or result->>'approval' is distinct from p_approval_ref then raise exception 'operation_conflict'; end if;
  return result;
 end if;
 if not exists(select 1 from app_private.financial_subjects where id=p_owner and state='held') then raise exception 'account_closed'; end if;

 if e.status<>'available' then raise exception 'entitlement_unavailable'; end if;
 select * into i from app_private.econ_intents where id=e.id and owner=p_owner and kind='hint';
 if not found or i.receipt is null or a.restricted or a.balance>1000000000000-i.price then raise exception 'financial_retention_review'; end if;
 update app_private.econ_accounts set balance=balance+i.price,revision=revision+1 where owner=p_owner returning * into a;
 result:=jsonb_build_object('state','refunded','operation',p_operation,'entitlement',e.id,'balance',a.balance,'approval',p_approval_ref);
 insert into app_private.econ_ledger(operation,owner,intent,purpose,digest,delta,balance,receipt)
 values(p_operation,p_owner,e.id,'closure-right-refund',i.digest,i.price,a.balance,result);
 update app_private.econ_entitlements set status='revoked',operation=p_operation,receipt=result where id=e.id;
 update app_private.econ_intents set state='reversed' where id=e.id;
 return result;
end $$;
revoke all on function public.service_closure_refund_right(uuid,uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.service_closure_refund_right(uuid,uuid,uuid,text) to service_role;

-- Public spectators have a separate budget, so one public caller cannot exhaust
-- the verified leaderboard allowance. Authenticated reads also require a live
-- session; normal ranking remains generated solely by deterministic replay.
create or replace function public.leaderboard_page(p_limit integer default 20,p_offset integer default 0) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if auth.uid() is null then
  perform app_private.budget('leaderboard/anonymous',60);
 else
  perform app_private.require_live_user();
  perform app_private.budget('leaderboard/'||auth.uid()::text,30);
  perform app_private.budget('leaderboard/verified',240);
 end if;
 return public.service_leaderboard(auth.uid(),p_limit,p_offset);
end $$;
