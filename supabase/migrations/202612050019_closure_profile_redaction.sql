-- Held financial value is not erased; public/profile metadata can be removed now.
create function app_private.closure_profile_redact() returns trigger language plpgsql security definer set search_path=pg_catalog as $$
begin
 if old.state='active' and new.state<>'active' and new.auth_owner is not null then
  update auth.users set raw_user_meta_data='{}'::jsonb where id=new.auth_owner;
 end if;
 return new;
end $$;
create trigger closure_profile_redact after update of state on app_private.financial_subjects
 for each row execute function app_private.closure_profile_redact();
revoke all on function app_private.closure_profile_redact() from public,anon,authenticated,service_role;
