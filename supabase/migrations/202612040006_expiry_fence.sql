create or replace function public.service_rank_finish(p_owner uuid,p_run uuid,p_lease uuid,p_receipt jsonb) returns jsonb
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
