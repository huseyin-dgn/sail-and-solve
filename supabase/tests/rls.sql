begin;
create extension if not exists pgtap with schema extensions;
select extensions.plan(14);
select extensions.ok((select bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname='app_private' and c.relkind='r'),'all private tables have RLS');
select extensions.ok(not has_schema_privilege('anon','app_private','USAGE'),'unauthenticated cannot use private schema');
select extensions.ok(not has_schema_privilege('authenticated','app_private','USAGE'),'authenticated cannot bypass RPC');
select extensions.ok(not has_table_privilege('anon','app_private.cloud_versions','SELECT'),'anon cannot read backups');
select extensions.ok(not has_table_privilege('authenticated','app_private.cloud_versions','INSERT'),'client cannot insert backups directly');
select extensions.ok(not has_table_privilege('authenticated','app_private.ranked_best','INSERT'),'client cannot insert scores');
select extensions.ok(not has_table_privilege('authenticated','app_private.ranked_best','UPDATE'),'client cannot update scores');
select extensions.ok(not has_function_privilege('anon','public.cloud_get()','EXECUTE'),'unauthenticated cloud RPC denied');
select extensions.ok(has_function_privilege('authenticated','public.cloud_get()','EXECUTE'),'authenticated owner RPC allowed');
select extensions.ok(not has_function_privilege('authenticated','public.service_rank_issue(uuid,uuid,bigint,text)','EXECUTE'),'client cannot issue runs');
select extensions.ok(not has_function_privilege('authenticated','public.service_rank_finish(uuid,uuid,uuid,jsonb)','EXECUTE'),'client cannot verify runs');
select extensions.ok(not has_function_privilege('anon','public.service_session_active(uuid,uuid)','EXECUTE'),'session table is private');
select extensions.ok(has_function_privilege('anon','public.leaderboard_page(integer,integer)','EXECUTE'),'safe public leaderboard projection allowed');
select extensions.ok((select bool_and(array_to_string(proconfig,',') like '%search_path=%')
 from pg_proc p join pg_namespace n on p.pronamespace=n.oid
 where n.nspname='public' and p.proname in ('bind_local_profile','cloud_get','cloud_put','service_rank_issue',
 'service_rank_claim','service_rank_finish','service_rank_status','service_leaderboard','leaderboard_page','service_session_active')),
 'security definer entrypoints fix search_path');
select * from extensions.finish();
rollback;
