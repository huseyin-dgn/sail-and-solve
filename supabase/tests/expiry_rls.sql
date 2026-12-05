begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(3);
select extensions.ok(not has_function_privilege('anon','public.service_econ_expire_unfunded(uuid,uuid,integer)','EXECUTE'), 'anonymous expiry denied');
select extensions.ok(not has_function_privilege('authenticated','public.service_econ_expire_unfunded(uuid,uuid,integer)','EXECUTE'), 'client cannot expire another intent');
select extensions.ok(has_function_privilege('service_role','public.service_econ_expire_unfunded(uuid,uuid,integer)','EXECUTE'), 'bounded service-only expiry');
select * from extensions.finish();
rollback;
