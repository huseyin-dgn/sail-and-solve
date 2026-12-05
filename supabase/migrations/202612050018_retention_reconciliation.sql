create table app_private.econ_archives (
 intent uuid primary key references app_private.econ_intents(id),
 owner uuid not null references app_private.financial_subjects(id),
 archived_at timestamptz not null default now()
);
alter table app_private.econ_archives enable row level security;
revoke all on app_private.econ_archives from public,anon,authenticated,service_role;
create index on app_private.econ_archives(owner,intent);
create trigger econ_archives_immutable before update or delete on app_private.econ_archives
 for each row execute function app_private.econ_immutable();
create function public.service_econ_archive(p_owner uuid,p_limit integer default 20) returns integer
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception 'invalid_payload'; end if;
 perform app_private.econ_owner(p_owner);
 with eligible as (select i.id from app_private.econ_intents i
   where i.owner=p_owner and not exists(select 1 from app_private.econ_archives a where a.intent=i.id)
   and ((i.kind='hint' and i.state='committed' and exists(select 1 from app_private.econ_entitlements e where e.id=i.id and e.status='consumed'))
     or (i.state in ('canceled','rejected') and i.provider_identity is null and not exists(select 1 from app_private.econ_play_tokens t where t.intent=i.id)))
   order by i.created_at,i.id limit p_limit for update skip locked)
 insert into app_private.econ_archives(intent,owner) select id,p_owner from eligible on conflict do nothing;
 get diagnostics n=row_count; return n;
end $$;

create table app_private.cloud_operation_archive (
 owner uuid not null references auth.users(id) on delete cascade,
 operation uuid not null, parent bigint not null, checksum text not null,
 result jsonb not null, primary key(owner,operation)
);
alter table app_private.cloud_operation_archive enable row level security;
revoke all on app_private.cloud_operation_archive from public,anon,authenticated,service_role;
create or replace function public.cloud_put(p_parent bigint,p_operation uuid,p_payload text,p_checksum text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare u uuid:=auth.uid(); old app_private.cloud_operation_archive;
begin
 perform app_private.require_live_user();
 perform pg_advisory_xact_lock(hashtextextended(u::text,30));
 select * into old from app_private.cloud_operation_archive where owner=u and operation=p_operation;
 if found then
  perform app_private.budget('cloud-exact/'||u::text,16);
  if p_payload is null or octet_length(p_payload)>2097152 or
     p_checksum is distinct from encode(extensions.digest(convert_to(p_payload,'UTF8'),'sha256'),'hex') or
     old.checksum is distinct from p_checksum or old.parent is distinct from p_parent then
    return jsonb_build_object('error','operation_conflict');
  end if;
  return old.result;
 end if;
 if (select count(*) from app_private.cloud_operations where owner=u)>=200 and
    (select count(*) from app_private.cloud_operation_archive where owner=u)<4096 then
   with selected as (select o.* from app_private.cloud_operations o
     join app_private.cloud_heads h using(owner) where o.owner=u and o.parent<h.revision-3
     order by parent limit least(50,4096-(select count(*)::int from app_private.cloud_operation_archive where owner=u)))
   insert into app_private.cloud_operation_archive select owner,operation,parent,checksum,result from selected;
   delete from app_private.cloud_operations o using app_private.cloud_operation_archive a
     where o.owner=u and a.owner=o.owner and a.operation=o.operation and a.parent=o.parent and a.checksum=o.checksum and a.result=o.result;
 end if;
 if pg_database_size(current_database())>400000000 then return jsonb_build_object('error','operation_limit'); end if;
 return public.gc34_cloud_put_impl(p_parent,p_operation,p_payload,p_checksum);
end $$;

-- Include compact personal operation indexes in closure's personal-data purge.
create function app_private.closure_cloud_archive_purge() returns trigger language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if old.state='active' and new.state<>'active' then delete from app_private.cloud_operation_archive where owner=new.id; end if;
 return new;
end $$;
create trigger closure_cloud_archive_purge after update of state on app_private.financial_subjects
 for each row execute function app_private.closure_cloud_archive_purge();
revoke all on function app_private.closure_cloud_archive_purge() from public,anon,authenticated,service_role;

create function public.service_financial_report(p_after uuid default null,p_limit integer default 20) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,app_private as $$
declare result jsonb;
begin
 if p_limit is null or p_limit not between 1 and 50 then raise exception 'invalid_payload'; end if;
 select coalesce(jsonb_agg(x),'[]'::jsonb) into result from (
  select a.owner,a.balance,a.restricted,s.state as closure,
   coalesce(l.total,0) as ledger_total,a.balance<>coalesce(l.total,0) as balance_conflict,
   (select count(*) from app_private.econ_intents i where i.owner=a.owner and state in ('pending','review')) as unresolved,
   (select count(*) from app_private.econ_entitlements e where e.owner=a.owner and e.status='consumed' and (e.operation is null or e.receipt is null)) as invalid_rights,
   (select count(*) from app_private.econ_intents i where i.owner=a.owner and i.provider_identity is not null and not exists(select 1 from app_private.econ_provider_events e where e.identity=i.provider_identity and e.owner=i.owner and e.intent=i.id)) as identity_conflicts
  from app_private.econ_accounts a join app_private.financial_subjects s on s.id=a.owner
  left join lateral(select sum(delta) as total from app_private.econ_ledger where owner=a.owner) l on true
  where p_after is null or a.owner>p_after order by a.owner limit p_limit
 ) x;
 return jsonb_build_object('rows',result,'limit',p_limit,'databaseBytes',pg_database_size(current_database()),'warningBytes',350000000,'newOperationStopBytes',400000000);
end $$;
create function public.service_recovery_page(p_owner uuid,p_after uuid default null,p_limit integer default 10) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,app_private as $$
begin
 if p_limit is null or p_limit not between 1 and 10 then raise exception 'invalid_payload'; end if;
 return coalesce((select jsonb_agg(x) from (select i.id as intent,i.state from app_private.econ_intents i
  join app_private.econ_play_tokens t on t.intent=i.id
  where i.owner=p_owner and i.state in ('pending','committed') and (p_after is null or i.id>p_after)
  order by i.id limit p_limit)x),'[]'::jsonb);
end $$;
create function public.service_financial_restrict(p_owner uuid) returns boolean language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.subject_lock(p_owner,false);
 update app_private.econ_accounts set restricted=true where owner=p_owner;
 return found;
end $$;

create index request_budgets_expiry on app_private.request_budgets(expires_at,bucket);
create or replace function app_private.budget(p_key text,p_limit integer) returns void
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 insert into app_private.request_budgets(bucket,hits,expires_at) values(p_key,1,now()+interval '1 minute')
 on conflict(bucket) do update set hits=case when app_private.request_budgets.expires_at<=now() then 1 else app_private.request_budgets.hits+1 end,
 expires_at=case when app_private.request_budgets.expires_at<=now() then now()+interval '1 minute' else app_private.request_budgets.expires_at end returning hits into n;
 if n>p_limit then raise exception 'rate_limited'; end if;
end $$;
create or replace function public.service_econ_budget(p_owner uuid) returns boolean language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.budget('econ/'||p_owner::text,20);
 perform app_private.budget('econ/global',120);
 return true;
end $$;
create function public.service_ephemeral_cleanup(p_limit integer default 50) returns integer language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit not between 1 and 100 then raise exception 'invalid_payload'; end if;
 with old as (select bucket from app_private.request_budgets where expires_at<now()-interval '1 day' order by expires_at limit p_limit for update skip locked)
 delete from app_private.request_budgets where bucket in(select bucket from old);
 get diagnostics n=row_count; return n;
end $$;
revoke all on function public.service_econ_archive(uuid,integer),public.service_financial_report(uuid,integer),public.service_recovery_page(uuid,uuid,integer),public.service_financial_restrict(uuid),public.service_ephemeral_cleanup(integer) from public,anon,authenticated;
grant execute on function public.service_econ_archive(uuid,integer),public.service_financial_report(uuid,integer),public.service_recovery_page(uuid,uuid,integer),public.service_financial_restrict(uuid),public.service_ephemeral_cleanup(integer) to service_role;

-- Preserve existing exact retry and transaction logic; count active archive projections.
create or replace function public.service_econ_intent(p_owner uuid,p_operation uuid,p_product text,p_policy integer,p_provider boolean default false) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; c app_private.econ_products; d text;
begin
 perform app_private.econ_owner(p_owner);
 if p_operation is null or p_policy is null or p_product is null then raise exception 'invalid_payload';end if;
 d:=encode(extensions.digest(p_product||'/'||p_policy::text,'sha256'),'hex');
 select * into r from app_private.econ_intents where id=p_operation;
 if found then
  if r.owner<>p_owner or r.digest<>d then raise exception 'operation_conflict';end if;
  return jsonb_build_object('intent',r.id,'nonce',r.nonce,'state',r.state,'price',r.price,'benefit',r.benefit,'expiresAt',r.expires_at,'kind',r.kind,'receipt',r.receipt);
 end if;
 select * into c from app_private.econ_products where id=p_product and policy=p_policy;
 if not found or (not c.enabled and not (p_provider and c.kind in ('ad','iap'))) then raise exception 'product_unavailable';end if;
 if (select restricted from app_private.econ_accounts where owner=p_owner) then raise exception 'account_restricted';end if;
 -- Reserve worst-case durable receipt capacity before any provider checkout.
 perform pg_advisory_xact_lock(3233);
 if (select count(*) from app_private.econ_intents i where not exists(select 1 from app_private.econ_archives a where a.intent=i.id))>=1000 or (select count(*) from app_private.econ_intents i where owner=p_owner and not exists(select 1 from app_private.econ_archives a where a.intent=i.id))>=64 or (select count(*) from app_private.econ_ledger l where not exists(select 1 from app_private.econ_archives a where a.intent=l.intent))+3*(select count(*) from app_private.econ_intents where state='pending')>=9000 or pg_database_size(current_database())>400000000 then raise exception 'fulfillment_capacity';end if;
 if c.kind='ad' then
  if (select count(*) from app_private.econ_intents where owner=p_owner and kind='ad' and created_at>=date_trunc('day',now()))>=3 or exists(select 1 from app_private.econ_intents where owner=p_owner and kind='ad' and created_at>now()-interval '1 minute') then raise exception 'rate_limited';end if;
 end if;
 insert into app_private.econ_intents(id,owner,product,policy,kind,price,benefit,digest) values(p_operation,p_owner,c.id,c.policy,c.kind,c.price,c.benefit,d) returning * into r;
 return jsonb_build_object('intent',r.id,'nonce',r.nonce,'state',r.state,'price',r.price,'benefit',r.benefit,'expiresAt',r.expires_at,'kind',r.kind);
end $$;

alter function public.service_econ_intent(uuid,uuid,text,integer,boolean) set timezone to 'UTC';

-- Refund authority survives Auth unlinking; this RPC is still service-only.
create or replace function public.service_econ_reverse(p_identity text,p_operation uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 select * into r from app_private.econ_intents where provider_identity=p_identity;
 if not found then raise exception 'intent_unavailable';end if;
 perform app_private.subject_lock(r.owner,false);
 perform 1 from app_private.econ_accounts where owner=r.owner for update;
 perform 1 from app_private.econ_intents where id=r.id for update;
 if exists(select 1 from app_private.econ_ledger where intent=r.id and purpose='reversal') then return (select receipt from app_private.econ_ledger where intent=r.id and purpose='reversal');end if;
 select * into a from app_private.econ_accounts where owner=r.owner;
 if a.balance<r.benefit then
  update app_private.econ_accounts set restricted=true where owner=r.owner;
  update app_private.econ_intents set state='review' where id=r.id;
  update app_private.econ_provider_events set disposition='review' where identity=p_identity;
  return jsonb_build_object('state','review','restricted',true);
 end if;
 update app_private.econ_accounts set balance=balance-r.benefit,revision=revision+1 where owner=r.owner returning * into a;
 result:=jsonb_build_object('state','reversed','balance',a.balance);
 insert into app_private.econ_ledger(operation,owner,intent,purpose,digest,delta,balance,receipt) values(p_operation,r.owner,r.id,'reversal',p_identity,-r.benefit,a.balance,result);
 update app_private.econ_intents set state='reversed' where id=r.id;
 update app_private.econ_provider_events set disposition='reversed' where identity=p_identity;
 return result;
end $$;
