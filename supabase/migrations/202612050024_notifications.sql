-- GC-38 candidate: opt-in, session-bound friend activity notifications.
-- Local daily/reward reminders do not send progression to the server.
create table app_private.push_devices (
 session_id uuid primary key references auth.sessions(id) on delete cascade,
 owner uuid not null references auth.users(id) on delete cascade,
 token_hash text not null unique check(token_hash ~ '^[0-9a-f]{64}$'),
 sealed jsonb not null check(jsonb_typeof(sealed)='object' and octet_length(sealed::text)<=8192),
 language text not null check(language in ('tr','en')),
 utc_offset integer not null check(utc_offset between -840 and 840),
 quiet_start integer not null check(quiet_start between 0 and 1439),
 quiet_end integer not null check(quiet_end between 0 and 1439),
 expires_at timestamptz not null,
 watermark timestamptz not null default clock_timestamp(),
 last_attempt_at timestamptz,
 attempt_id uuid
);
create index push_devices_owner on app_private.push_devices(owner);
create index push_devices_expiry on app_private.push_devices(expires_at,session_id);
alter table app_private.push_devices enable row level security;
revoke all on app_private.push_devices from public,anon,authenticated,service_role;

-- Includes a five-minute delivery window: do not deliberately queue into quiet time.
-- Offset is an explicitly time-limited observation, not a permanent IANA timezone.
create function app_private.push_quiet(p_at timestamptz,p_offset integer,p_start integer,p_end integer)
returns boolean language sql stable set search_path=pg_catalog as $$
 select case when p_start=p_end then false else exists(
  select 1 from generate_series(0,5) g(n)
  cross join lateral (select (extract(hour from (p_at at time zone 'UTC')+make_interval(mins=>p_offset+n))::integer*60
   +extract(minute from (p_at at time zone 'UTC')+make_interval(mins=>p_offset+n))::integer) m) x
  where case when p_start<p_end then m>=p_start and m<p_end else m>=p_start or m<p_end end
 ) end
$$;
revoke all on function app_private.push_quiet(timestamptz,integer,integer,integer) from public,anon,authenticated,service_role;

create function app_private.push_close() returns trigger
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if old.state='active' and new.state<>'active' then
  delete from app_private.push_devices where owner=new.id;
 end if;
 return new;
end $$;
create trigger push_close after update of state on app_private.financial_subjects
 for each row execute function app_private.push_close();
revoke all on function app_private.push_close() from public,anon,authenticated,service_role;

create function public.service_push_device(p_owner uuid,p_session uuid,p_action text,p_config jsonb default null)
returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare d app_private.push_devices; h text; lang text; off integer; qs integer; qe integer; enc jsonb;
begin
 if p_owner is null or p_session is null or p_action is null or p_action not in ('view','register','disable')
  or (p_action='register')<>(p_config is not null) then raise exception 'invalid_payload'; end if;
 if not public.service_session_active(p_owner,p_session) or not exists(select 1 from auth.users
  where id=p_owner and email_confirmed_at is not null and not coalesce(is_anonymous,false)) then raise exception 'revoked_session'; end if;
 perform app_private.subject_lock(p_owner,true);
 if not public.service_session_active(p_owner,p_session) then raise exception 'revoked_session'; end if;
 perform app_private.budget('push-device/'||p_owner::text,20);
 perform app_private.budget('push-device/global',120);
 if p_action='disable' then
  delete from app_private.push_devices where session_id=p_session and owner=p_owner;
 elsif p_action='register' then
  if jsonb_typeof(p_config)<>'object' or not (p_config ?& array['hash','sealed','language','offset','quietStart','quietEnd'])
   or (select count(*) from jsonb_object_keys(p_config))<>6 then raise exception 'invalid_payload'; end if;
  h:=p_config->>'hash'; lang:=p_config->>'language'; enc:=p_config->'sealed';
  if h is null or h !~ '^[0-9a-f]{64}$' or lang is null or lang not in ('tr','en')
   or jsonb_typeof(enc) is distinct from 'object' or octet_length(enc::text)>8192
   or jsonb_typeof(p_config->'offset') is distinct from 'number'
   or jsonb_typeof(p_config->'quietStart') is distinct from 'number'
   or jsonb_typeof(p_config->'quietEnd') is distinct from 'number' then raise exception 'invalid_payload'; end if;
  begin off:=(p_config->>'offset')::integer; qs:=(p_config->>'quietStart')::integer; qe:=(p_config->>'quietEnd')::integer;
  exception when invalid_text_representation or numeric_value_out_of_range then raise exception 'invalid_payload'; end;
  if off is null or off not between -840 and 840 or qs is null or qs not between 0 and 1439 or qe is null or qe not between 0 and 1439 then raise exception 'invalid_payload'; end if;
  -- Subject lock precedes shared admission lock, matching closure/GC-37 order.
  perform pg_advisory_xact_lock(380024);
  select * into d from app_private.push_devices where session_id=p_session;
  if exists(select 1 from app_private.push_devices where token_hash=h and session_id<>p_session) then raise exception 'push_unavailable'; end if;
  if d.session_id is null and (pg_database_size(current_database())>=350000000
    or (select count(*) from app_private.push_devices)>=5000
    or (select count(*) from app_private.push_devices where owner=p_owner)>=3) then raise exception 'operation_limit'; end if;
  insert into app_private.push_devices(session_id,owner,token_hash,sealed,language,utc_offset,quiet_start,quiet_end,expires_at)
   values(p_session,p_owner,h,enc,lang,off,qs,qe,clock_timestamp()+interval '48 hours')
  on conflict(session_id) do update set token_hash=excluded.token_hash,sealed=excluded.sealed,language=excluded.language,
   utc_offset=excluded.utc_offset,quiet_start=excluded.quiet_start,quiet_end=excluded.quiet_end,expires_at=excluded.expires_at,
   -- A renewed expired lease never sends historical notifications.
   watermark=case when push_devices.expires_at<=clock_timestamp() then clock_timestamp() else push_devices.watermark end,
   attempt_id=null
  where push_devices.owner=p_owner;
 end if;
 select * into d from app_private.push_devices where session_id=p_session and owner=p_owner;
 return jsonb_build_object('registered',coalesce(d.expires_at>clock_timestamp(),false),
  'expiresAt',d.expires_at,'quietStart',d.quiet_start,'quietEnd',d.quiet_end);
end $$;
revoke all on function public.service_push_device(uuid,uuid,text,jsonb) from public,anon,authenticated;
grant execute on function public.service_push_device(uuid,uuid,text,jsonb) to service_role;

-- No client-controlled destination or message content. Existing pending edges are
-- the source of truth; no second social event table and no unbounded outbox.
create function app_private.push_pending(p_owner uuid,p_after timestamptz)
returns uuid language sql stable security definer set search_path=pg_catalog,app_private as $$
 select e.id from app_private.social_edges e
 join app_private.social_profiles target on target.owner=p_owner
 join app_private.social_profiles sender on sender.owner=e.sender
 join app_private.financial_subjects s on s.id=e.sender and s.state='active' and s.auth_owner=e.sender
 where p_owner in(e.low_owner,e.high_owner) and e.sender<>p_owner and e.state='pending'
 and e.created_at>greatest(p_after,now()-interval '24 hours') and e.created_at<=now()
 and not exists(select 1 from app_private.social_blocks b where (b.blocker=p_owner and b.blocked=e.sender)
  or (b.blocker=e.sender and b.blocked=p_owner))
 order by e.created_at,e.id limit 1
$$;
revoke all on function app_private.push_pending(uuid,timestamptz) from public,anon,authenticated,service_role;

-- Explicit operator-only claim. Mark attempted BEFORE network delivery, accepting
-- possible loss over duplicate/spam on ambiguous transport outcomes. No retries.
create function public.service_push_claim() returns jsonb
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare d app_private.push_devices; chosen uuid; edge uuid; attempt uuid:=gen_random_uuid(); t timestamptz:=clock_timestamp();
begin
 if (select quarantine from app_private.recovery_state where singleton) then raise exception 'restore_quarantine'; end if;
 perform app_private.budget('push-dispatch/global',30);
 select p.session_id into chosen from app_private.push_devices p
 join app_private.financial_subjects s on s.id=p.owner and s.state='active' and s.auth_owner=p.owner
 where p.expires_at>t and (p.last_attempt_at is null or p.last_attempt_at<t-interval '6 hours')
 and public.service_session_active(p.owner,p.session_id)
 and not app_private.push_quiet(t,p.utc_offset,p.quiet_start,p.quiet_end)
 and app_private.push_pending(p.owner,p.watermark) is not null
 order by p.last_attempt_at nulls first,p.session_id limit 1 for update of s skip locked;
 if chosen is null then return null; end if;
 select * into d from app_private.push_devices where session_id=chosen for update;
 if not found or d.expires_at<=t or not public.service_session_active(d.owner,d.session_id)
  or (d.last_attempt_at is not null and d.last_attempt_at>=t-interval '6 hours')
  or app_private.push_quiet(t,d.utc_offset,d.quiet_start,d.quiet_end) then return null; end if;
 edge:=app_private.push_pending(d.owner,d.watermark);
 if edge is null then return null; end if;
 update app_private.push_devices set last_attempt_at=t,watermark=t,attempt_id=attempt where session_id=chosen;
 return jsonb_build_object('owner',d.owner,'session',d.session_id,'hash',d.token_hash,'sealed',d.sealed,
  'language',d.language,'attempt',attempt,'edge',edge);
end $$;
revoke all on function public.service_push_claim() from public,anon,authenticated;
grant execute on function public.service_push_claim() to service_role;

-- Recheck immediately before provider request. A provider request already in
-- flight cannot be recalled, so payload contains no friend/account identifiers.
create function public.service_push_check(p_session uuid,p_attempt uuid,p_hash text,p_edge uuid) returns boolean
language sql stable security definer set search_path=pg_catalog,app_private as $$
 select not coalesce((select quarantine from app_private.recovery_state where singleton),true) and exists(
  select 1 from app_private.push_devices d join app_private.financial_subjects s on s.id=d.owner and s.state='active' and s.auth_owner=d.owner
  where d.session_id=p_session and d.attempt_id=p_attempt and d.token_hash=p_hash and d.expires_at>now()
   and d.last_attempt_at>now()-interval '1 minute' and public.service_session_active(d.owner,d.session_id)
   and not app_private.push_quiet(now(),d.utc_offset,d.quiet_start,d.quiet_end)
   and exists(select 1 from app_private.social_edges e join app_private.social_profiles p on p.owner=e.sender
     join app_private.social_profiles o on o.owner=d.owner join app_private.financial_subjects peer on peer.id=e.sender and peer.state='active' and peer.auth_owner=e.sender
     where e.id=p_edge and d.owner in(e.low_owner,e.high_owner) and e.sender<>d.owner and e.state='pending'
     and not exists(select 1 from app_private.social_blocks b where (b.blocker=d.owner and b.blocked=e.sender) or (b.blocker=e.sender and b.blocked=d.owner)))
 )
$$;
revoke all on function public.service_push_check(uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.service_push_check(uuid,uuid,text,uuid) to service_role;

create function public.service_push_forget(p_session uuid,p_attempt uuid,p_hash text) returns boolean
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 delete from app_private.push_devices where session_id=p_session and attempt_id=p_attempt and token_hash=p_hash;
 return found;
end $$;
revoke all on function public.service_push_forget(uuid,uuid,text) from public,anon,authenticated;
grant execute on function public.service_push_forget(uuid,uuid,text) to service_role;

create function public.service_push_cleanup(p_limit integer default 50) returns integer
language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare n integer;
begin
 if p_limit is null or p_limit<1 or p_limit>100 then raise exception 'invalid_payload'; end if;
 with expired as (select session_id from app_private.push_devices where expires_at<=clock_timestamp()
  order by expires_at,session_id limit p_limit for update skip locked)
 delete from app_private.push_devices where session_id in(select session_id from expired);
 get diagnostics n=row_count;
 return n;
end $$;
revoke all on function public.service_push_cleanup(integer) from public,anon,authenticated;
grant execute on function public.service_push_cleanup(integer) to service_role;
