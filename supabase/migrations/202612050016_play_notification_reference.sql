-- Narrow service-only lookup. No token/ciphertext or client owner claim.
create function public.service_econ_play_reference(p_identity text)
returns jsonb language plpgsql security definer
set search_path = pg_catalog, app_private as $$
declare t app_private.econ_play_tokens;
begin
  if p_identity is null or p_identity !~ '^[a-f0-9]{64}$' then
    raise exception 'invalid_evidence';
  end if;
  select * into t from app_private.econ_play_tokens where identity = p_identity;
  if not found then raise exception 'intent_unavailable'; end if;
  return jsonb_build_object('owner', t.owner, 'intent', t.intent);
end $$;
revoke all on function public.service_econ_play_reference(text)
  from public, anon, authenticated;
grant execute on function public.service_econ_play_reference(text) to service_role;
