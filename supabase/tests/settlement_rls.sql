begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(4);
select extensions.ok(not has_function_privilege('authenticated','public.service_closure_refund_right(uuid,uuid,uuid,text)','EXECUTE'), 'client cannot refund a right');
select extensions.ok(not has_function_privilege('anon','public.service_closure_refund_right(uuid,uuid,uuid,text)','EXECUTE'), 'anonymous cannot refund a right');
select extensions.ok(not has_function_privilege('service_role','public.gc34_grant_impl(uuid,uuid,text,text,uuid)','EXECUTE'), 'raw implementation bypass denied');
select extensions.ok(has_function_privilege('service_role','public.service_econ_provider_grant(uuid,uuid,text,text,uuid)','EXECUTE'), 'trusted existing settlement path remains available');
select * from extensions.finish();
rollback;
