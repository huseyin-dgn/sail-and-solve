-- Development policy; financial identities are exact and never evicted.
create table app_private.econ_accounts (
 owner uuid primary key references auth.users(id), balance bigint not null default 0 check(balance between 0 and 1000000000000),
 restricted boolean not null default false, revision bigint not null default 0
);
create table app_private.econ_products (
 id text primary key, policy integer not null check(policy>0), price bigint not null check(price between 0 and 1000000000000),
 benefit bigint not null check(benefit between 1 and 1000000), kind text not null, enabled boolean not null
);
insert into app_private.econ_products values ('verified-hint',1,5,1,'hint',true),('dev-credit-pack',1,0,25,'iap',false),('dev-rewarded-credit',1,0,5,'ad',false);
create table app_private.econ_intents (
 id uuid primary key, owner uuid not null references auth.users(id), product text not null, policy integer not null,
 kind text not null check(kind in ('hint','ad','iap')), price bigint not null, benefit bigint not null,
 state text not null default 'pending' check(state in ('pending','committed','finalized','reversed','review')),
 digest text not null, nonce uuid not null unique default gen_random_uuid(),
 created_at timestamptz not null default now(), expires_at timestamptz not null default now()+interval '15 minutes',
 provider_identity text unique, provider text, receipt jsonb, finalized_at timestamptz
);
create index on app_private.econ_intents(owner,created_at desc,id);
create table app_private.econ_ledger (
 operation uuid primary key, owner uuid not null references auth.users(id), intent uuid not null references app_private.econ_intents(id),
 purpose text not null, digest text not null, delta bigint not null, balance bigint not null check(balance between 0 and 1000000000000),
 receipt jsonb not null, created_at timestamptz not null default now(), unique(intent,purpose)
);
create index on app_private.econ_ledger(owner,created_at desc,operation);
create table app_private.econ_entitlements (
 id uuid primary key references app_private.econ_intents(id), owner uuid not null references auth.users(id),
 product text not null, status text not null default 'available' check(status in ('available','consumed','revoked')),
 operation uuid unique, target text, fingerprint text, target_revision bigint, receipt jsonb
);
create index on app_private.econ_entitlements(owner,status,id);
create table app_private.econ_provider_events (
 identity text primary key, owner uuid not null, intent uuid not null references app_private.econ_intents(id),
 disposition text not null check(disposition in ('granted','reversed','review')), created_at timestamptz not null default now()
);
-- Owner table access is entirely via narrowly granted API service RPCs.
alter table app_private.econ_accounts enable row level security;
alter table app_private.econ_products enable row level security;
alter table app_private.econ_intents enable row level security;
alter table app_private.econ_ledger enable row level security;
alter table app_private.econ_entitlements enable row level security;
alter table app_private.econ_provider_events enable row level security;
revoke all on all tables in schema app_private from public,anon,authenticated,service_role;

create function app_private.econ_owner(p_owner uuid) returns void language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if not exists(select 1 from auth.users where id=p_owner and not is_anonymous and email_confirmed_at is not null) then raise exception 'verified_account_required';end if;
 insert into app_private.econ_accounts(owner) values(p_owner) on conflict do nothing;
 perform 1 from app_private.econ_accounts where owner=p_owner for update;
end $$;
create function app_private.econ_immutable() returns trigger language plpgsql set search_path=pg_catalog as $$begin raise exception 'immutable_receipt';end $$;
create trigger econ_immutable before update or delete on app_private.econ_ledger for each row execute function app_private.econ_immutable();

create function public.service_econ_view(p_owner uuid,p_offset integer default 0) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare a app_private.econ_accounts;
begin
 if p_offset is null or p_offset<0 or p_offset>1000 then raise exception 'invalid_payload';end if;
 perform app_private.econ_owner(p_owner);
 select * into a from app_private.econ_accounts where owner=p_owner;
 return jsonb_build_object('currency','harbor-credit','provenance','server-development','balance',a.balance,'revision',a.revision,'restricted',a.restricted,
 'history',coalesce((select jsonb_agg(x) from (select operation,intent,purpose,delta,balance,created_at from app_private.econ_ledger where owner=p_owner order by created_at desc,operation limit 20 offset p_offset)x),'[]'::jsonb),
 'entitlements',coalesce((select jsonb_agg(x) from (select id,product,status,receipt from app_private.econ_entitlements where owner=p_owner order by id limit 64)x),'[]'::jsonb),
 'intents',coalesce((select jsonb_agg(x) from (select id,product,state,receipt,created_at from app_private.econ_intents where owner=p_owner order by created_at desc,id limit 64)x),'[]'::jsonb));
end $$;

create function public.service_econ_intent(p_owner uuid,p_operation uuid,p_product text,p_policy integer,p_provider boolean default false) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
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
 if (select count(*) from app_private.econ_intents)>=1000 or (select count(*) from app_private.econ_intents where owner=p_owner)>=64 or (select count(*) from app_private.econ_ledger)+3*(select count(*) from app_private.econ_intents where state='pending')>=9000 then raise exception 'fulfillment_capacity';end if;
 if c.kind='ad' then
  if (select count(*) from app_private.econ_intents where owner=p_owner and kind='ad' and created_at>=date_trunc('day',now()))>=3 or exists(select 1 from app_private.econ_intents where owner=p_owner and kind='ad' and created_at>now()-interval '1 minute') then raise exception 'rate_limited';end if;
 end if;
 insert into app_private.econ_intents(id,owner,product,policy,kind,price,benefit,digest) values(p_operation,p_owner,c.id,c.policy,c.kind,c.price,c.benefit,d) returning * into r;
 return jsonb_build_object('intent',r.id,'nonce',r.nonce,'state',r.state,'price',r.price,'benefit',r.benefit,'expiresAt',r.expires_at,'kind',r.kind);
end $$;

create function public.service_econ_purchase(p_owner uuid,p_intent uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 perform app_private.econ_owner(p_owner);
 select * into r from app_private.econ_intents where id=p_intent and owner=p_owner for update;
 if not found or r.kind<>'hint' then raise exception 'intent_unavailable';end if;
 if r.receipt is not null then return r.receipt;end if;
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

create function public.service_econ_consume(p_owner uuid,p_entitlement uuid,p_operation uuid,p_target text,p_revision bigint,p_fingerprint text,p_mode text) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_entitlements; result jsonb;
begin
 perform app_private.econ_owner(p_owner);
 if p_operation is null or p_target is null or length(p_target) not between 1 and 512 or p_revision is null or p_revision<0 or p_revision>1000000000000 or p_fingerprint is null or p_fingerprint!~'^[a-f0-9]{64}$' or p_mode is distinct from 'personal-endless' then raise exception 'invalid_payload';end if;
 select * into r from app_private.econ_entitlements where id=p_entitlement and owner=p_owner for update;
 if not found or r.product<>'verified-hint' or r.status='revoked' then raise exception 'entitlement_unavailable';end if;
 if r.status='consumed' then
  if r.operation=p_operation and r.target=p_target and r.target_revision=p_revision and r.fingerprint=p_fingerprint then return r.receipt;end if;
  raise exception 'operation_conflict';
 end if;
 if (select restricted from app_private.econ_accounts where owner=p_owner) then raise exception 'account_restricted';end if;
 result:=jsonb_build_object('operation',p_operation,'entitlement',p_entitlement,'state','committed','target',p_target,'targetRevision',p_revision,'fingerprint',p_fingerprint);
 update app_private.econ_entitlements set status='consumed',operation=p_operation,target=p_target,target_revision=p_revision,fingerprint=p_fingerprint,receipt=result where id=r.id;
 return result;
end $$;

create function public.service_econ_provider_grant(p_owner uuid,p_intent uuid,p_identity text,p_provider text,p_nonce uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 perform app_private.econ_owner(p_owner);
 select * into r from app_private.econ_intents where id=p_intent and owner=p_owner for update;
 if not found or r.kind not in ('ad','iap') or r.nonce is distinct from p_nonce or p_provider not in ('admob-test','play-test','apple-test') or (r.kind='ad' and p_provider<>'admob-test') or (r.kind='iap' and p_provider='admob-test') or p_identity is null or p_identity!~'^[a-f0-9]{64}$' then raise exception 'invalid_evidence';end if;
 if r.receipt is not null then
  if r.provider_identity is distinct from p_identity or r.provider is distinct from p_provider then raise exception 'operation_conflict';end if;
  return r.receipt;
 end if;
 if r.kind='ad' and r.expires_at<=now() then raise exception 'intent_expired';end if;
 if exists(select 1 from app_private.econ_provider_events where identity=p_identity) then raise exception 'provider_identity_used';end if;
 select * into a from app_private.econ_accounts where owner=p_owner;
 if a.restricted or a.balance>1000000000000-r.benefit then raise exception 'balance_limit';end if;
 update app_private.econ_accounts set balance=balance+r.benefit,revision=revision+1 where owner=p_owner returning * into a;
 result:=jsonb_build_object('intent',r.id,'state','committed','balance',a.balance,'benefit',r.benefit,'provenance',p_provider);
 insert into app_private.econ_provider_events(identity,owner,intent,disposition) values(p_identity,p_owner,r.id,'granted');
 insert into app_private.econ_ledger(operation,owner,intent,purpose,digest,delta,balance,receipt) values(r.id,p_owner,r.id,'provider-grant',p_identity,r.benefit,a.balance,result);
 update app_private.econ_intents set state='committed',provider_identity=p_identity,provider=p_provider,receipt=result where id=r.id;
 return result;
end $$;

create function public.service_econ_provider_status(p_owner uuid,p_intent uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents;
begin
 select * into r from app_private.econ_intents where id=p_intent and owner=p_owner;
 if not found then raise exception 'intent_unavailable';end if;
 return jsonb_build_object('intent',r.id,'nonce',r.nonce,'owner',r.owner,'product',r.product,'kind',r.kind,'state',r.state,'expiresAt',r.expires_at,'receipt',r.receipt,'providerIdentity',r.provider_identity);
end $$;
create function public.service_econ_finalize(p_owner uuid,p_intent uuid,p_identity text) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 perform app_private.econ_owner(p_owner);
 update app_private.econ_intents set state='finalized',finalized_at=now() where id=p_intent and owner=p_owner and provider_identity=p_identity and state in ('committed','finalized');
 if not found then raise exception 'intent_unavailable';end if;
 return jsonb_build_object('state','finalized');
end $$;
create function public.service_econ_reverse(p_identity text,p_operation uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents; a app_private.econ_accounts; result jsonb;
begin
 select * into r from app_private.econ_intents where provider_identity=p_identity;
 if not found then raise exception 'intent_unavailable';end if;
 perform app_private.econ_owner(r.owner);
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
-- Do not destroy pending/paid financial records during ordinary self-delete.
create function app_private.econ_delete_guard() returns trigger language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if exists(select 1 from app_private.econ_intents where owner=old.id) then raise exception 'financial_retention_review';end if;
 delete from app_private.econ_accounts where owner=old.id;
 return old;
end $$;
create trigger econ_delete_guard before delete on auth.users for each row execute function app_private.econ_delete_guard();

revoke all on function app_private.econ_owner(uuid),app_private.econ_immutable(),app_private.econ_delete_guard() from public,anon,authenticated,service_role;
revoke all on function public.service_econ_view(uuid,integer),public.service_econ_intent(uuid,uuid,text,integer,boolean),public.service_econ_purchase(uuid,uuid),public.service_econ_consume(uuid,uuid,uuid,text,bigint,text,text),public.service_econ_provider_grant(uuid,uuid,text,text,uuid),public.service_econ_provider_status(uuid,uuid),public.service_econ_finalize(uuid,uuid,text),public.service_econ_reverse(text,uuid) from public,anon,authenticated;
grant execute on function public.service_econ_view(uuid,integer),public.service_econ_intent(uuid,uuid,text,integer,boolean),public.service_econ_purchase(uuid,uuid),public.service_econ_consume(uuid,uuid,uuid,text,bigint,text,text),public.service_econ_provider_grant(uuid,uuid,text,text,uuid),public.service_econ_provider_status(uuid,uuid),public.service_econ_finalize(uuid,uuid,text),public.service_econ_reverse(text,uuid) to service_role;

create function public.service_econ_nonce(p_nonce uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents;
begin
 select * into r from app_private.econ_intents where nonce=p_nonce;
 if not found then raise exception 'intent_unavailable';end if;
 return jsonb_build_object('intent',r.id,'owner',r.owner,'nonce',r.nonce,'product',r.product,'kind',r.kind,'state',r.state,'issuedAt',r.created_at,'expiresAt',r.expires_at,'benefit',r.benefit,'policy',r.policy);
end $$;
revoke all on function public.service_econ_nonce(uuid) from public,anon,authenticated;
grant execute on function public.service_econ_nonce(uuid) to service_role;
