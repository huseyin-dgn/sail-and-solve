-- Terminal uncharged intents never resurrect, even if the wall clock moves back.
create or replace function public.service_econ_purchase(p_owner uuid,p_intent uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 perform app_private.econ_owner(p_owner);
 select * into r from app_private.econ_intents where id=p_intent and owner=p_owner for update;
 if not found or r.kind<>'hint' then raise exception 'intent_unavailable';end if;
 if r.receipt is not null then return r.receipt;end if;
 if r.state<>'pending' then raise exception 'intent_unavailable';end if;
 if r.expires_at<=now() then raise exception 'intent_expired';end if;
 select * into a from app_private.econ_accounts where owner=p_owner;
 if a.restricted then raise exception 'account_restricted';end if;
 if a.balance<r.price then raise exception 'insufficient_funds';end if;
 update app_private.econ_accounts set balance=balance-r.price,revision=revision+1 where owner=p_owner returning * into a;
 result:=jsonb_build_object('intent',r.id,'state','committed','balance',a.balance,'entitlement',r.id,'policy',r.policy);
 insert into app_private.econ_ledger(operation,owner,intent,purpose,digest,delta,balance,receipt) values(r.id,p_owner,r.id,'purchase',r.digest,-r.price,a.balance,result);
 insert into app_private.econ_entitlements(id,owner,product) values(r.id,p_owner,r.product);
 update app_private.econ_intents set state='committed',receipt=result where id=r.id;
 return result;
end $$;


-- Archive only fully resolved value; canonical audit evidence stays immutable,
-- including after Auth unlinking.
create or replace function public.service_econ_archive(p_owner uuid,p_limit integer default 20) returns integer
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception 'invalid_payload'; end if;
 perform app_private.subject_lock(p_owner,false);
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
 with eligible as (select i.id from app_private.econ_intents i
   where i.owner=p_owner and not exists(select 1 from app_private.econ_archives a where a.intent=i.id)
   and ((i.kind='hint' and i.state='reversed' and exists(select 1 from app_private.econ_entitlements e where e.id=i.id and e.status='revoked') and exists(select 1 from app_private.econ_ledger l where l.intent=i.id and l.purpose='closure-right-refund')) or (i.state='reversed' and exists(select 1 from app_private.econ_provider_events e where e.intent=i.id and e.owner=i.owner and e.identity=i.provider_identity and e.disposition='reversed')) or (i.kind='hint' and i.state='committed' and exists(select 1 from app_private.econ_entitlements e where e.id=i.id and e.status='consumed'))
     or (i.state in ('canceled','rejected') and i.provider_identity is null and not exists(select 1 from app_private.econ_play_tokens t where t.intent=i.id)))
   order by i.created_at,i.id limit p_limit for update skip locked)
 insert into app_private.econ_archives(intent,owner) select id,p_owner from eligible on conflict do nothing;
 get diagnostics n=row_count; return n;
end $$;

