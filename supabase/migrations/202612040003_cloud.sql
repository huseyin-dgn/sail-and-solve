create table app_private.cloud_heads (
 owner uuid primary key references auth.users(id) on delete cascade,
 revision bigint not null default 0 check(revision between 0 and 9007199254740991)
);
create table app_private.cloud_versions (
 owner uuid not null references auth.users(id) on delete cascade,
 revision bigint not null, payload text not null check(octet_length(payload)<=2097152),
 checksum text not null check(checksum ~ '^[a-f0-9]{64}$'),
 created_at timestamptz not null default now(), primary key(owner,revision)
);
create table app_private.cloud_operations (
 owner uuid not null references auth.users(id) on delete cascade,
 operation uuid not null, parent bigint not null, checksum text not null,
 result jsonb not null, primary key(owner,operation)
);
create table app_private.request_budgets (
 bucket text primary key, hits integer not null, expires_at timestamptz not null
);
alter table app_private.cloud_heads enable row level security;
alter table app_private.cloud_versions enable row level security;
alter table app_private.cloud_operations enable row level security;
alter table app_private.request_budgets enable row level security;
revoke all on all tables in schema app_private from public,anon,authenticated;

-- Atomic multi-instance request budget; bounded buckets are re-used each minute.
create function app_private.budget(p_key text,p_limit integer) returns void
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 insert into app_private.request_budgets(bucket,hits,expires_at) values(p_key,1,now()+interval '1 minute')
 on conflict(bucket) do update set
 hits=case when app_private.request_budgets.expires_at<=now() then 1 else app_private.request_budgets.hits+1 end,
 expires_at=case when app_private.request_budgets.expires_at<=now() then now()+interval '1 minute' else app_private.request_budgets.expires_at end
 returning hits into n;
 if n>p_limit then raise exception 'rate_limited'; end if;
 delete from app_private.request_budgets where expires_at<now()-interval '1 day';
end $$;
revoke all on function app_private.budget(text,integer) from public,anon,authenticated;

create function public.cloud_get() returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare u uuid:=auth.uid(); result jsonb;
begin
 if u is null then raise exception 'authentication_required' using errcode='42501';end if;
 perform app_private.budget('cloud-read/'||u::text,30);
 perform app_private.budget('cloud-read/global',240);
 select jsonb_build_object('owner',v.owner,'revision',v.revision,'payload',v.payload,
   'checksum',v.checksum,'serverTime',v.created_at) into result
 from app_private.cloud_versions v join app_private.cloud_heads h using(owner,revision) where v.owner=u;
 return result;
end $$;

create function public.cloud_put(p_parent bigint,p_operation uuid,p_payload text,p_checksum text)
returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare u uuid:=auth.uid(); v jsonb; r bigint; old app_private.cloud_operations; result jsonb; local_id text;
begin
 if u is null then raise exception 'authentication_required' using errcode='42501';end if;
 perform app_private.budget('cloud-write/'||u::text,16);
 perform app_private.budget('cloud-write/global',120);
 if p_payload is null or octet_length(p_payload)>2097152 or p_parent is null or p_parent<0 or p_operation is null or
    p_checksum is distinct from encode(extensions.digest(convert_to(p_payload,'UTF8'),'sha256'),'hex')
 then return jsonb_build_object('error','invalid_payload');end if;
 v:=p_payload::jsonb;
 select local_profile into local_id from app_private.owner_links where owner=u;
 if local_id is null or (v->>'owner') is distinct from u::text or
   (v->>'schema') is distinct from '1' or (v->>'contentVersion') is distinct from '1' or
   (v->>'policyVersion') is distinct from '1' or
   (v->'snapshot'->'localProfile'->>'id') is distinct from local_id or
   not coalesce((v->'snapshot'->>'localOwner') in ('guest/'||local_id,'local/'||local_id),false)
 then return jsonb_build_object('error','invalid_payload');end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text,30));
 select * into old from app_private.cloud_operations where owner=u and operation=p_operation;
 if found then
  if old.checksum<>p_checksum or old.parent<>p_parent then return jsonb_build_object('error','operation_conflict');end if;
  return old.result;
 end if;
 if (select count(*) from app_private.cloud_operations where owner=u)>=256 then return jsonb_build_object('error','operation_limit');end if;
 insert into app_private.cloud_heads(owner) values(u) on conflict do nothing;
 select revision into r from app_private.cloud_heads where owner=u for update;
 if r<>p_parent then return jsonb_build_object('error','revision_conflict');end if;
 r:=r+1;
 insert into app_private.cloud_versions(owner,revision,payload,checksum) values(u,r,p_payload,p_checksum);
 update app_private.cloud_heads set revision=r where owner=u;
 result:=jsonb_build_object('owner',u,'revision',r,'checksum',p_checksum,'serverTime',now());
 insert into app_private.cloud_operations(owner,operation,parent,checksum,result) values(u,p_operation,p_parent,p_checksum,result);
 delete from app_private.cloud_versions where owner=u and revision<r-2;
 return result;
end $$;
revoke all on function public.cloud_get(),public.cloud_put(bigint,uuid,text,text) from public,anon;
grant execute on function public.cloud_get(),public.cloud_put(bigint,uuid,text,text) to authenticated;
