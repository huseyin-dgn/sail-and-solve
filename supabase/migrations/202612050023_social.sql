-- GC-37: optional, invite-only social graph. No finance/gameplay mutation.
create table app_private.social_profiles (
 owner uuid primary key references auth.users(id) on delete cascade,
 public_id uuid not null unique default gen_random_uuid(),
 invite_code uuid not null unique default gen_random_uuid()
);
create table app_private.social_edges (
 low_owner uuid not null references auth.users(id) on delete cascade,
 high_owner uuid not null references auth.users(id) on delete cascade,
 id uuid not null unique default gen_random_uuid(),
 sender uuid not null,
 state text not null default 'pending' check(state in ('pending','accepted')),
 created_at timestamptz not null default now(),
 primary key(low_owner,high_owner),
 check(low_owner<high_owner and sender in(low_owner,high_owner))
);
create index social_edges_high on app_private.social_edges(high_owner);
create index social_edges_sender_pending on app_private.social_edges(sender) where state='pending';
create table app_private.social_blocks (
 blocker uuid not null references auth.users(id) on delete cascade,
 blocked uuid not null references auth.users(id) on delete cascade,
 id uuid not null unique default gen_random_uuid(),
 primary key(blocker,blocked), check(blocker<>blocked)
);
create index social_blocks_blocked on app_private.social_blocks(blocked);
alter table app_private.social_profiles enable row level security;
alter table app_private.social_edges enable row level security;
alter table app_private.social_blocks enable row level security;
revoke all on app_private.social_profiles,app_private.social_edges,app_private.social_blocks from public,anon,authenticated,service_role;

-- Closure also purges social information for held accounts, before Auth deletion.
create function app_private.social_close() returns trigger
language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if old.state='active' and new.state<>'active' then
  delete from app_private.social_edges where low_owner=new.id or high_owner=new.id;
  delete from app_private.social_blocks where blocker=new.id or blocked=new.id;
  delete from app_private.social_profiles where owner=new.id;
 end if;
 return new;
end $$;
create trigger social_close after update of state on app_private.financial_subjects
 for each row execute function app_private.social_close();
revoke all on function app_private.social_close() from public,anon,authenticated,service_role;

create function app_private.social_view(p_owner uuid) returns jsonb
language sql stable security definer set search_path=pg_catalog,app_private as $$
 with profile as (select * from app_private.social_profiles where owner=p_owner),
 peers as (
  select e.id,e.state,e.sender,case when e.low_owner=p_owner then e.high_owner else e.low_owner end peer
  from app_private.social_edges e where p_owner in(e.low_owner,e.high_owner)
 ), visible as (
  select e.*,p.public_id from peers e join app_private.social_profiles p on p.owner=e.peer
  join app_private.financial_subjects s on s.id=e.peer and s.state='active' and s.auth_owner=e.peer
  where not exists(select 1 from app_private.social_blocks b where
    (b.blocker=p_owner and b.blocked=e.peer) or (b.blocker=e.peer and b.blocked=p_owner))
 ), ranked as (
  select r.owner,r.score,r.achieved_at,p.public_id from app_private.ranked_best r
  join app_private.social_profiles p on p.owner=r.owner
  where r.policy='ranked-endless-beta-v1' and
   (r.owner=p_owner or r.owner in(select peer from visible where state='accepted'))
 ), board as (
  select *,row_number() over(order by score desc,achieved_at,owner) rank from ranked
 )
 select jsonb_build_object(
  'enabled',exists(select 1 from profile),
  'inviteCode',(select invite_code from profile),
  'connections',coalesce((select jsonb_agg(jsonb_build_object('id',id,'peer',public_id,
    'name','Player-'||left(public_id::text,8),'state',case when state='accepted' then 'accepted' when sender=p_owner then 'outgoing' else 'incoming' end)
    order by id) from visible),'[]'::jsonb),
  'blocked',coalesce((select jsonb_agg(jsonb_build_object('id',b.id,'name',
    case when p.public_id is null then 'Player' else 'Player-'||left(p.public_id::text,8) end) order by b.id)
    from app_private.social_blocks b left join app_private.social_profiles p on p.owner=b.blocked where b.blocker=p_owner
    and exists(select 1 from profile)),'[]'::jsonb),
  'leaderboard',coalesce((select jsonb_agg(jsonb_build_object('rank',rank,'score',score,
    'name','Player-'||left(public_id::text,8),'own',owner=p_owner) order by rank) from board),'[]'::jsonb),
  'policy','ranked-endless-beta-v1');
$$;
revoke all on function app_private.social_view(uuid) from public,anon,authenticated,service_role;

-- Single service-only RPC. The verified actor and session come from GameApi.
-- Pair locks follow UUID order; the bounded global mutation lock follows subject
-- locks. Closure takes the same subject lock before removing social rows.
create function public.service_social(p_owner uuid,p_session uuid,p_action text,p_target uuid default null)
returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare peer uuid; lo uuid; hi uuid; edge app_private.social_edges; own_profile app_private.social_profiles;
begin
 if p_owner is null or p_session is null or p_action is null or p_action not in
 ('view','enable','disable','rotate','send','accept','reject','cancel','remove','block','unblock') then
  raise exception 'invalid_payload';
 end if;
 if (p_action in('view','enable','disable','rotate')) <> (p_target is null) then raise exception 'invalid_payload'; end if;
 if not public.service_session_active(p_owner,p_session) or not exists(select 1 from auth.users
  where id=p_owner and email_confirmed_at is not null and not coalesce(is_anonymous,false)) then
  raise exception 'revoked_session';
 end if;
 -- Resolve only opaque social identifiers, never arbitrary Auth UUIDs.
 if p_action='send' then
  select owner into peer from app_private.social_profiles where invite_code=p_target;
 elsif p_action='block' then
  select owner into peer from app_private.social_profiles where public_id=p_target;
 elsif p_action='unblock' then
  select blocked into peer from app_private.social_blocks where id=p_target and blocker=p_owner;
 elsif p_action in('accept','reject','cancel','remove') then
  select case when low_owner=p_owner then high_owner else low_owner end into peer
  from app_private.social_edges where id=p_target and p_owner in(low_owner,high_owner);
 end if;
 if p_target is not null and (peer is null or peer=p_owner) then raise exception 'social_unavailable'; end if;
 if peer is not null then
  lo:=least(p_owner,peer); hi:=greatest(p_owner,peer);
  perform app_private.subject_lock(lo,false);
  perform app_private.subject_lock(hi,false);
 end if;
 perform app_private.subject_lock(p_owner,true);
 if not public.service_session_active(p_owner,p_session) then raise exception 'revoked_session'; end if;
 if peer is not null and not exists(select 1 from app_private.financial_subjects where id=peer and state='active' and auth_owner=peer) then
  raise exception 'social_unavailable';
 end if;
 perform app_private.budget('social/'||p_owner::text,30);
 perform app_private.budget('social/global',240);
 if p_action='view' then return app_private.social_view(p_owner); end if;
 perform pg_advisory_xact_lock(370023);
 select * into own_profile from app_private.social_profiles where owner=p_owner;
 if p_action='enable' then
  if own_profile.owner is null then
   if pg_database_size(current_database())>=350000000 or (select count(*) from app_private.social_profiles)>=10000 then raise exception 'operation_limit'; end if;
   insert into app_private.social_profiles(owner) values(p_owner);
  end if;
 elsif p_action='disable' then
  delete from app_private.social_edges where p_owner in(low_owner,high_owner);
  delete from app_private.social_profiles where owner=p_owner;
  -- Blocks survive opt-out/rejoin so the target cannot evade them by toggling.
 elsif own_profile.owner is null then raise exception 'social_unavailable';
 elsif p_action='rotate' then
  update app_private.social_profiles set invite_code=gen_random_uuid() where owner=p_owner;
 elsif p_action='send' then
  if not exists(select 1 from app_private.social_profiles where owner=peer and invite_code=p_target) or
   exists(select 1 from app_private.social_blocks where (blocker=p_owner and blocked=peer) or (blocker=peer and blocked=p_owner)) then
   raise exception 'social_unavailable';
  end if;
  if not exists(select 1 from app_private.social_edges where low_owner=lo and high_owner=hi) then
   if pg_database_size(current_database())>=350000000 or (select count(*) from app_private.social_edges)>=20000 or
    (select count(*) from app_private.social_edges where p_owner in(low_owner,high_owner))>=50 or
    (select count(*) from app_private.social_edges where peer in(low_owner,high_owner))>=50 or
    (select count(*) from app_private.social_edges where peer in(low_owner,high_owner) and sender<>peer and state='pending')>=20 or
    (select count(*) from app_private.social_edges where sender=p_owner and state='pending')>=20 then
    raise exception 'operation_limit';
   end if;
   insert into app_private.social_edges(low_owner,high_owner,sender) values(lo,hi,p_owner);
  end if;
 elsif p_action='block' then
  if not exists(select 1 from app_private.social_profiles where owner=peer and public_id=p_target) then raise exception 'social_unavailable'; end if;
  if not exists(select 1 from app_private.social_blocks where blocker=p_owner and blocked=peer) then
   if (select count(*) from app_private.social_blocks where blocker=p_owner)>=100 or
    (select count(*) from app_private.social_blocks)>=20000 then raise exception 'operation_limit'; end if;
   insert into app_private.social_blocks(blocker,blocked) values(p_owner,peer);
  end if;
  delete from app_private.social_edges where low_owner=lo and high_owner=hi;
 elsif p_action='unblock' then
  delete from app_private.social_blocks where id=p_target and blocker=p_owner and blocked=peer;
 else
  select * into edge from app_private.social_edges where id=p_target and low_owner=lo and high_owner=hi;
  if not found then raise exception 'social_unavailable'; end if;
  if p_action='accept' and edge.sender<>p_owner and edge.state in('pending','accepted') then
   if exists(select 1 from app_private.social_blocks where (blocker=p_owner and blocked=peer) or (blocker=peer and blocked=p_owner)) then raise exception 'social_unavailable'; end if;
   update app_private.social_edges set state='accepted' where id=edge.id;
  elsif (p_action='reject' and edge.state='pending' and edge.sender<>p_owner) or
   (p_action='cancel' and edge.state='pending' and edge.sender=p_owner) or
   (p_action='remove' and edge.state='accepted') then
   delete from app_private.social_edges where id=edge.id;
  else raise exception 'social_unavailable';
  end if;
 end if;
 return app_private.social_view(p_owner);
end $$;
revoke all on function public.service_social(uuid,uuid,text,uuid) from public,anon,authenticated;
grant execute on function public.service_social(uuid,uuid,text,uuid) to service_role;
