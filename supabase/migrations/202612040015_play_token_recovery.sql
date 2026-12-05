-- Additive development recovery. No production provider/SKU is enabled.
-- The encrypted token never enters cloud data, client RPCs or the ledger.
create table app_private.econ_play_tokens (
  intent uuid primary key references app_private.econ_intents(id),
  owner uuid not null references auth.users(id),
  identity text not null unique check (identity ~ '^[a-f0-9]{64}$'),
  sealed jsonb not null check (jsonb_typeof(sealed) = 'object' and octet_length(sealed::text) <= 22500),
  created_at timestamptz not null default now()
);
alter table app_private.econ_play_tokens enable row level security;
revoke all on app_private.econ_play_tokens from public, anon, authenticated, service_role;
create trigger econ_play_tokens_immutable before update or delete
  on app_private.econ_play_tokens for each row execute function app_private.econ_immutable();

create function public.service_econ_play_bind(
  p_owner uuid, p_intent uuid, p_identity text, p_sealed jsonb
) returns boolean language plpgsql security definer
set search_path = pg_catalog, app_private as $$
declare
  r app_private.econ_intents;
  t app_private.econ_play_tokens;
begin
  perform app_private.econ_owner(p_owner);
  select * into r from app_private.econ_intents
    where id = p_intent and owner = p_owner for update;
  if not found or r.kind <> 'iap' or r.product <> 'dev-credit-pack'
      or r.state not in ('pending', 'committed', 'finalized') then
    raise exception 'intent_unavailable';
  end if;
  if p_identity is null or p_identity !~ '^[a-f0-9]{64}$'
      or (r.provider_identity is not null and r.provider_identity <> p_identity)
      or p_sealed is null or jsonb_typeof(p_sealed) <> 'object'
      or octet_length(p_sealed::text) > 22500
      or p_sealed->'version' is distinct from '1'::jsonb
      or jsonb_typeof(p_sealed->'keyId') is distinct from 'string'
      or coalesce(p_sealed->>'keyId', '') !~ '^[A-Za-z0-9_-]{1,64}$'
      or jsonb_typeof(p_sealed->'nonce') is distinct from 'string'
      or coalesce(p_sealed->>'nonce', '') !~ '^[A-Za-z0-9+/]{16}$'
      or jsonb_typeof(p_sealed->'ciphertext') is distinct from 'string'
      or length(coalesce(p_sealed->>'ciphertext', '')) not between 24 and 21868
      or coalesce(p_sealed->>'ciphertext', '') !~ '^[A-Za-z0-9+/]+={0,2}$'
      or (p_sealed - array['version','keyId','nonce','ciphertext']) <> '{}'::jsonb then
    raise exception 'invalid_evidence';
  end if;
  select * into t from app_private.econ_play_tokens where intent = p_intent;
  if found then
    if t.owner <> p_owner or t.identity <> p_identity then
      raise exception 'operation_conflict';
    end if;
    return true;
  end if;
  -- Older committed receipts must retain global deduplication even if they
  -- predate this journal. A token cannot be reserved by another intent.
  if exists (select 1 from app_private.econ_provider_events
             where identity = p_identity and intent <> p_intent) then
    raise exception 'provider_identity_used';
  end if;
  begin
    insert into app_private.econ_play_tokens(intent, owner, identity, sealed)
      values (p_intent, p_owner, p_identity, p_sealed);
  exception when unique_violation then
    raise exception 'provider_identity_used';
  end;
  return true;
end $$;

create function public.service_econ_play_load(p_owner uuid, p_intent uuid)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, app_private as $$
declare t app_private.econ_play_tokens;
begin
  select * into t from app_private.econ_play_tokens
    where intent = p_intent and owner = p_owner;
  if not found then raise exception 'intent_unavailable'; end if;
  return jsonb_build_object('identity', t.identity, 'sealed', t.sealed);
end $$;

revoke all on function public.service_econ_play_bind(uuid,uuid,text,jsonb),
  public.service_econ_play_load(uuid,uuid) from public, anon, authenticated;
grant execute on function public.service_econ_play_bind(uuid,uuid,text,jsonb),
  public.service_econ_play_load(uuid,uuid) to service_role;

-- The existing daily cutoff must not inherit an arbitrary session timezone.
alter function public.service_econ_intent(uuid,uuid,text,integer,boolean)
  set timezone to 'UTC';

-- An expired ad intent cannot remain pending forever. Close it under the same
-- owner/intent locks as grant; never discard identity or a committed receipt.
create function public.service_econ_ad_status(p_owner uuid, p_intent uuid)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, app_private as $$
declare r app_private.econ_intents;
begin
  perform app_private.econ_owner(p_owner);
  select * into r from app_private.econ_intents
    where id = p_intent and owner = p_owner and kind = 'ad' for update;
  if not found then raise exception 'intent_unavailable'; end if;
  if r.state = 'pending' and r.expires_at <= clock_timestamp() then
    update app_private.econ_intents set state = 'rejected'
      where id = r.id returning * into r;
  end if;
  return jsonb_build_object('intent', r.id, 'state', r.state,
    'expiresAt', r.expires_at, 'receipt', r.receipt);
end $$;
revoke all on function public.service_econ_ad_status(uuid,uuid)
  from public, anon, authenticated;
grant execute on function public.service_econ_ad_status(uuid,uuid) to service_role;
