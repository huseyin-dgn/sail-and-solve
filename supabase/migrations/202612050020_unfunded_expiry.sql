-- Explicit expiry only for uncharged hint/ad intents. IAP is NEVER discarded
-- by a local TTL; late paid evidence must retain its fulfillment reservation.
create function public.service_econ_expire_unfunded(p_owner uuid,p_intent uuid default null,p_limit integer default 20)
returns integer language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception 'invalid_payload'; end if;
 perform app_private.subject_lock(p_owner,false);
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
 with expired as (select id from app_private.econ_intents i where owner=p_owner and
   (p_intent is null or id=p_intent) and state='pending' and kind in ('hint','ad') and
   expires_at<=clock_timestamp() and receipt is null and provider_identity is null and
   not exists(select 1 from app_private.econ_play_tokens t where t.intent=i.id)
   order by created_at,id limit p_limit for update skip locked)
 update app_private.econ_intents set state='rejected' where id in(select id from expired);
 get diagnostics n=row_count; return n;
end $$;
revoke all on function public.service_econ_expire_unfunded(uuid,uuid,integer) from public,anon,authenticated;
grant execute on function public.service_econ_expire_unfunded(uuid,uuid,integer) to service_role;

-- Fully reversed provider rows have no remaining payable/refundable unit. All
-- canonical evidence/identity/receipts remain; only the active projection moves.
create or replace function public.service_econ_archive(p_owner uuid,p_limit integer default 20) returns integer
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception 'invalid_payload'; end if;
 perform app_private.econ_owner(p_owner);
 with eligible as (select i.id from app_private.econ_intents i
   where i.owner=p_owner and not exists(select 1 from app_private.econ_archives a where a.intent=i.id)
   and ((i.state='reversed' and exists(select 1 from app_private.econ_provider_events e where e.intent=i.id and e.owner=i.owner and e.identity=i.provider_identity and e.disposition='reversed')) or (i.kind='hint' and i.state='committed' and exists(select 1 from app_private.econ_entitlements e where e.id=i.id and e.status='consumed'))
     or (i.state in ('canceled','rejected') and i.provider_identity is null and not exists(select 1 from app_private.econ_play_tokens t where t.intent=i.id)))
   order by i.created_at,i.id limit p_limit for update skip locked)
 insert into app_private.econ_archives(intent,owner) select id,p_owner from eligible on conflict do nothing;
 get diagnostics n=row_count; return n;
end $$;

