alter table app_private.econ_intents drop constraint econ_intents_state_check;
alter table app_private.econ_intents add constraint econ_intents_state_check check(state in ('pending','committed','finalized','reversed','review','canceled','rejected'));
create function public.service_econ_cancel_verified(p_owner uuid,p_intent uuid) returns jsonb language plpgsql security definer set search_path=pg_catalog,app_private as $$
declare r app_private.econ_intents;
begin
 perform app_private.econ_owner(p_owner);
 select * into r from app_private.econ_intents where id=p_intent and owner=p_owner and kind='iap' for update;
 if not found then raise exception 'intent_unavailable';end if;
 if r.state='pending' then
  update app_private.econ_intents set state='canceled' where id=r.id;
  return jsonb_build_object('state','canceled');
 elsif r.state in ('committed','finalized') then
  -- Race with an already committed grant: never drop that paid record.
  update app_private.econ_accounts set restricted=true where owner=p_owner;
  update app_private.econ_intents set state='review' where id=r.id;
  return jsonb_build_object('state','review');
 end if;
 return jsonb_build_object('state',r.state);
end $$;
create function app_private.econ_provider_pending_guard() returns trigger language plpgsql security definer set search_path=pg_catalog,app_private as $$
begin
 if not exists(select 1 from app_private.econ_intents where id=new.intent and owner=new.owner and state='pending') then raise exception 'intent_unavailable';end if;
 return new;
end $$;
create trigger econ_provider_pending_guard before insert on app_private.econ_provider_events for each row execute function app_private.econ_provider_pending_guard();
revoke all on function app_private.econ_provider_pending_guard() from public,anon,authenticated,service_role;
revoke all on function public.service_econ_cancel_verified(uuid,uuid) from public,anon,authenticated;
grant execute on function public.service_econ_cancel_verified(uuid,uuid) to service_role;
