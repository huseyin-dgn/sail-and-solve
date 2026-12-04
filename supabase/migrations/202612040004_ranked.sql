create table app_private.ranked_runs (
 id uuid primary key, owner uuid not null references auth.users(id) on delete cascade,
 seed bigint not null check(seed between 0 and 4503599627370495),
 policy text not null check(policy='ranked-endless-beta-v1'), initial_fingerprint text not null,
 issued_at timestamptz not null default now(), expires_at timestamptz not null default now()+interval '15 minutes',
 status text not null default 'issued' check(status in ('issued','verifying','verified','rejected')),
 operation uuid, digest text, lease uuid, lease_until timestamptz, receipt jsonb
);
create index on app_private.ranked_runs(owner,issued_at);
create table app_private.ranked_best (
 owner uuid not null references auth.users(id) on delete cascade,
 policy text not null, score bigint not null check(score between 0 and 9007199254740991),
 achieved_at timestamptz not null default now(), pseudonym text not null,
 primary key(owner,policy)
);
create table app_private.replay_leases(slot integer primary key, token uuid, expires_at timestamptz);
insert into app_private.replay_leases(slot) values(1),(2);
alter table app_private.ranked_runs enable row level security;
alter table app_private.ranked_best enable row level security;
alter table app_private.replay_leases enable row level security;
revoke all on all tables in schema app_private from public,anon,authenticated;

create function public.service_rank_issue(p_owner uuid,p_run uuid,p_seed bigint,p_initial text) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.ranked_runs;
begin
 if not exists(select 1 from auth.users where id=p_owner and not is_anonymous and email_confirmed_at is not null)
 then raise exception 'verified_account_required';end if;
 perform app_private.budget('rank-start/global',30);
 perform app_private.budget('rank-start/'||p_owner::text,3);
 perform pg_advisory_xact_lock(31);
 delete from app_private.ranked_runs where expires_at<now()-interval '7 days';
 if (select count(*) from app_private.ranked_runs)>=5000 or
 (select count(*) from app_private.ranked_runs where owner=p_owner)>=64 then raise exception 'operation_limit';end if;
 if p_initial is null or octet_length(p_initial)>65536 then raise exception 'invalid_payload';end if;
 insert into app_private.ranked_runs(id,owner,seed,policy,initial_fingerprint)
 values(p_run,p_owner,p_seed,'ranked-endless-beta-v1',p_initial) returning * into r;
 return jsonb_build_object('run',r.id,'seed',r.seed,'issuedAt',r.issued_at,'expiresAt',r.expires_at);
end $$;

create function public.service_rank_claim(p_owner uuid,p_run uuid,p_operation uuid,p_digest text,p_lease uuid) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.ranked_runs; chosen integer;
begin
 if p_operation is null or p_lease is null or p_digest is null or p_digest !~ '^[a-f0-9]{64}$' then raise exception 'invalid_payload';end if;
 select * into r from app_private.ranked_runs where id=p_run and owner=p_owner for update;
 if not found then raise exception 'run_unavailable';end if;
 if r.operation is not null and (r.operation<>p_operation or r.digest<>p_digest) then raise exception 'operation_conflict';end if;
 if r.receipt is not null then return jsonb_build_object('receipt',r.receipt);end if;
 if r.expires_at<=now() then raise exception 'run_expired';end if;
 if r.lease_until>now() then return jsonb_build_object('pending',true);end if;
 perform app_private.budget('rank-submit/global',30);
 perform app_private.budget('rank-submit/'||p_owner::text,8);
 select slot into chosen from app_private.replay_leases where expires_at is null or expires_at<=now()
 order by slot for update skip locked limit 1;
 if chosen is null then return jsonb_build_object('pending',true);end if;
 update app_private.replay_leases set token=p_lease,expires_at=now()+interval '10 seconds' where slot=chosen;
 update app_private.ranked_runs set status='verifying',operation=p_operation,digest=p_digest,
 lease=p_lease,lease_until=now()+interval '10 seconds' where id=p_run;
 return jsonb_build_object('seed',r.seed,'policy',r.policy,'initialFingerprint',r.initial_fingerprint);
end $$;

create function public.service_rank_finish(p_owner uuid,p_run uuid,p_lease uuid,p_receipt jsonb) returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.ranked_runs; n bigint;
begin
 select * into r from app_private.ranked_runs where id=p_run and owner=p_owner for update;
 if not found or r.lease is distinct from p_lease or r.lease_until<=now() or r.expires_at<=now() then raise exception 'run_unavailable';end if;
 if r.receipt is not null then return r.receipt;end if;
 if p_receipt->>'verified'='true' then
  n:=(p_receipt->>'score')::bigint;
  if n<0 or n>9007199254740991 or p_receipt->>'policy' is distinct from r.policy then raise exception 'invalid_payload';end if;
  insert into app_private.ranked_best(owner,policy,score,pseudonym)
   values(p_owner,r.policy,n,'Captain-'||substr(encode(extensions.digest(p_owner::text||r.policy,'sha256'),'hex'),1,8))
  on conflict(owner,policy) do update set score=excluded.score,achieved_at=now()
   where excluded.score>app_private.ranked_best.score;
 end if;
 update app_private.ranked_runs set status=case when p_receipt->>'verified'='true' then 'verified' else 'rejected' end,
 receipt=p_receipt,initial_fingerprint='',lease_until=null where id=p_run;
 update app_private.replay_leases set token=null,expires_at=null where token=p_lease;
 return p_receipt;
end $$;
create function public.service_rank_status(p_owner uuid,p_run uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select jsonb_build_object('run',id,'status',case when expires_at<=now() and receipt is null then 'expired' else status end,
 'receipt',receipt,'expiresAt',expires_at) from app_private.ranked_runs where id=p_run and owner=p_owner
$$;
create function public.service_leaderboard(p_owner uuid,p_limit integer,p_offset integer) returns jsonb
language plpgsql stable security definer set search_path=pg_catalog,app_private as $$
declare rows jsonb; own jsonb;
begin
 if p_limit<1 or p_limit>50 or p_offset<0 or p_offset>1000 or p_limit is null or p_offset is null then raise exception 'invalid_payload';end if;
 with ranks as (select owner,pseudonym,score,row_number() over(order by score desc,achieved_at,owner) as rank
 from app_private.ranked_best where policy='ranked-endless-beta-v1')
 select coalesce(jsonb_agg(jsonb_build_object('name',pseudonym,'score',score,'rank',rank) order by rank),'[]'::jsonb)
 into rows from (select * from ranks order by rank limit p_limit offset p_offset) page;
 with ranks as (select owner,score,row_number() over(order by score desc,achieved_at,owner) as rank
 from app_private.ranked_best where policy='ranked-endless-beta-v1')
 select jsonb_build_object('score',score,'rank',rank) into own from ranks where owner=p_owner;
 return jsonb_build_object('policy','ranked-endless-beta-v1','rows',rows,'own',own,'serverTime',now());
end $$;
create function public.leaderboard_page(p_limit integer default 20,p_offset integer default 0) returns jsonb
language sql stable security definer set search_path=pg_catalog as $$
 select public.service_leaderboard(auth.uid(),p_limit,p_offset)
$$;
revoke all on function public.service_rank_issue(uuid,uuid,bigint,text),
 public.service_rank_claim(uuid,uuid,uuid,text,uuid),public.service_rank_finish(uuid,uuid,uuid,jsonb),
 public.service_rank_status(uuid,uuid),public.service_leaderboard(uuid,integer,integer) from public,anon,authenticated;
grant execute on function public.service_rank_issue(uuid,uuid,bigint,text),
 public.service_rank_claim(uuid,uuid,uuid,text,uuid),public.service_rank_finish(uuid,uuid,uuid,jsonb),
 public.service_rank_status(uuid,uuid),public.service_leaderboard(uuid,integer,integer) to service_role;
revoke all on function public.leaderboard_page(integer,integer) from public;
grant execute on function public.leaderboard_page(integer,integer) to anon,authenticated;
