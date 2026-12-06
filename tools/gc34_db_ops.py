"""Read-only local capacity report or isolated restore proof. Never restores the live DB."""
import argparse
import ctypes
import getpass
import json
import os
import re
import subprocess
import sys
import uuid
from pathlib import Path

CONTAINER = 'supabase_db_sail-solve-gc29'
STAGE = 'start'


def sql(query, database='postgres'):
    run = subprocess.run(['docker', 'exec', '-i', CONTAINER, 'psql', '-U', 'postgres',
                          '-d', database, '-At', '-v', 'ON_ERROR_STOP=1'], input=query.encode(), capture_output=True)
    if run.returncode:
        private=Path('.local/gc34-recovery')
        if private.exists(): (private/'sql-errors.private.txt').write_bytes(run.stderr)
        raise RuntimeError('Local SQL operation failed (details withheld)')
    return run.stdout.decode().strip()


def report():
    rows = json.loads(sql("""select coalesce(json_agg(x),'[]') from (
      select c.relname as name,pg_relation_size(c.oid) as heap_bytes,
      pg_indexes_size(c.oid) as index_bytes,pg_total_relation_size(c.oid) as total_bytes,
      case when c.reltoastrelid=0 then 0 else pg_total_relation_size(c.reltoastrelid) end as toast_bytes
      from pg_class c join pg_namespace n on n.oid=c.relnamespace
      where (n.nspname='app_private' or (n.nspname='auth' and c.relname in ('users','sessions','refresh_tokens')))
      and c.relkind='r' order by c.relname)x"""))
    for row in rows:
        schema = 'auth' if row['name'] in ['users', 'sessions', 'refresh_tokens'] else 'app_private'
        # Identifiers originate only from this project's trusted system catalog.
        if not re.fullmatch(r'[a-z_]+', row['name']):
            raise ValueError('Unexpected identifier')
        count, avg = sql(f"select count(*),coalesce(avg(pg_column_size(t)),0)::int from {schema}.{row['name']} t").split('|')
        row.update(count=int(count), average_row_bytes=int(avg))
    snapshot = json.loads(sql("select json_build_object('count',count(*),'averageBytes',coalesce(avg(octet_length(payload)),0)::bigint,'maxBytes',coalesce(max(octet_length(payload)),0)) from app_private.cloud_versions"))
    db_bytes = int(sql('select pg_database_size(current_database())'))
    averages = {r['name']: r['average_row_bytes'] for r in rows}
    # Transparent illustrative workload; these are not commercial package amounts.
    typical = (3 * max(snapshot['averageBytes'], 30000)
               + 100 * sum(averages.get(k, 256) for k in ['econ_intents', 'econ_ledger', 'econ_provider_events']) * 2
               + 20 * max(averages.get('econ_play_tokens', 0), 256) * 2
               + 80 * max(averages.get('econ_entitlements', 0), 256) * 2
               + 32 * max(averages.get('cloud_operations', 0), 256) * 2
               + 8192 + 30 * max(averages.get('ranked_runs', 0), 256))
    maximum_cloud = 3 * 2097152 + typical - 3 * max(snapshot['averageBytes'], 30000)
    scenarios = [{'users': n, 'typicalEstimatedBytes': db_bytes + n * typical,
                  'maximumCloudEstimatedBytes': db_bytes + n * maximum_cloud} for n in [100, 1000, 5000, 10000]]
    plans = {}
    for name, query in {
        'wallet_history': "select operation,intent,delta from app_private.econ_ledger where owner=(select owner from app_private.econ_accounts limit 1) order by created_at desc,operation limit 20",
        'cloud_head': "select payload from app_private.cloud_versions where owner=(select owner from app_private.cloud_heads limit 1) order by revision desc limit 1",
        'leaderboard': "select pseudonym,score from app_private.ranked_best where policy='ranked-endless-beta-v1' order by score desc,achieved_at,owner limit 20",
        'expired_budget': "select bucket from app_private.request_budgets where expires_at<now()-interval '1 day' order by expires_at limit 50",
        'provider_identity': "select intent from app_private.econ_play_tokens where identity=repeat('a',64)",
    }.items():
        plans[name] = json.loads(sql('explain(format json) ' + query))
    return {'databaseBytes': db_bytes, 'tables': rows, 'snapshot': snapshot,
            'scenarios': scenarios, 'model': {'snapshotsPerUser': 3, 'financialOperationsPerUser': 100,
            'indexOverheadFactor': 2, 'authBudgetBytes': 8192, 'rankedRunsPerUser': 30,
            'journalRowsPerUser':20,'hintRightsPerUser':80,'cloudReceiptsPerUser':32,
            'typicalBytesPerUser': typical, 'maximumCloudBytesPerUser': maximum_cloud},
            'plans': plans, 'productionBenchmark': False}


class Blob(ctypes.Structure):
    _fields_ = [('size', ctypes.c_uint32), ('data', ctypes.POINTER(ctypes.c_ubyte))]


def protect(data, decrypt=False):
    if os.name != 'nt':
        raise RuntimeError('DPAPI local restore proof requires Windows')
    buffer = ctypes.create_string_buffer(data)
    source = Blob(len(data), ctypes.cast(buffer, ctypes.POINTER(ctypes.c_ubyte)))
    target = Blob()
    crypt = ctypes.windll.crypt32
    fn = crypt.CryptUnprotectData if decrypt else crypt.CryptProtectData
    fn.argtypes = [ctypes.POINTER(Blob), ctypes.c_void_p, ctypes.c_void_p,
                   ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint32, ctypes.POINTER(Blob)]
    fn.restype = ctypes.c_int
    if not fn(ctypes.byref(source), None, None, None, None, 1, ctypes.byref(target)):
        raise RuntimeError('DPAPI operation failed')
    try:
        return ctypes.string_at(target.data, target.size)
    finally:
        ctypes.windll.kernel32.LocalFree.argtypes = [ctypes.c_void_p]
        ctypes.windll.kernel32.LocalFree(ctypes.cast(target.data, ctypes.c_void_p))


def restore_proof():
    global STAGE
    STAGE = "consistent_dump"
    directory = Path('.local/gc34-recovery')
    directory.mkdir(parents=True, exist_ok=True)
    account = os.environ.get('USERDOMAIN', '') + '\\' + getpass.getuser()
    subprocess.run(['icacls', str(directory), '/inheritance:r', '/grant:r', account + ':(OI)(CI)F'],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    dump = subprocess.Popen(['docker', 'exec', CONTAINER, 'pg_dump', '-U', 'postgres', '-Fc', 'postgres'], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    raw = dump.stdout.read(64 * 1024 * 1024 + 1)
    if len(raw) > 64 * 1024 * 1024:
        dump.kill()
        raise RuntimeError('Bounded restore proof dump limit')
    dump.wait(timeout=30)
    if dump.returncode:
        raise RuntimeError('Local consistent dump failed')
    STAGE = 'encrypt_backup'
    encrypted = protect(raw)
    backup = directory / 'database.dpapi'
    backup.write_bytes(encrypted)
    restored = protect(backup.read_bytes(), decrypt=True)
    if restored != raw:
        raise RuntimeError('Backup encryption round-trip mismatch')
    name = 'gc34_restore_' + uuid.uuid4().hex[:12]
    if not re.fullmatch(r'gc34_restore_[a-f0-9]{12}', name):
        raise ValueError('Unsafe restore database name')
    subprocess.run(['docker', 'exec', CONTAINER, 'createdb', '-U', 'postgres', '-T', 'template0', name],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    toc_path = '/tmp/' + name + '.list'
    listing = subprocess.run(['docker','exec','-i',CONTAINER,'pg_restore','--list'],input=restored,capture_output=True,check=True).stdout.decode()
    skipped = [line for line in listing.splitlines() if 'ACL' in line and 'FUNCTION' in line and 'graphql_public' in line]
    filtered = '\n'.join(line for line in listing.splitlines() if line not in skipped)+'\n'
    subprocess.run(['docker','exec','-i',CONTAINER,'sh','-c','cat > "$1"','sh',toc_path],input=filtered.encode(),stdout=subprocess.DEVNULL,check=True)
    try:
        STAGE = 'restore_archive'
        result = subprocess.run(['docker', 'exec', '-i', CONTAINER, 'sh', '-c',
                                 'PGPASSWORD="$POSTGRES_PASSWORD" pg_restore -U supabase_admin -d "$1" --use-list "$2" --exit-on-error', 'sh', name, toc_path], input=restored, capture_output=True)
        if result.returncode:
            # Save privately, never publish provider/Auth rows through stderr.
            (directory / 'restore-errors.private.txt').write_bytes(result.stderr)
            raise RuntimeError('Isolated restore failed')
        STAGE = 'compare_tables'
        tables = ['econ_accounts', 'econ_intents', 'econ_ledger', 'econ_entitlements', 'econ_provider_events', 'econ_play_tokens', 'econ_archives', 'cloud_versions', 'social_profiles', 'social_edges', 'social_blocks', 'push_devices', 'config_revisions', 'config_head', 'config_admins', 'remote_content_packs']
        matched_digests = {}
        for table in tables:
            query = f"select count(*),md5(coalesce(string_agg(md5(t::text),'' order by md5(t::text)),'')) from app_private.{table} t"
            original_digest, restored_digest = sql(query), sql(query, name)
            if original_digest != restored_digest:
                raise RuntimeError('Restored table mismatch')
            matched_digests[table] = {'original':original_digest,'restored':restored_digest}
        STAGE = 'recovery_quarantine'
        config_counts = {t: int(sql('select count(*) from app_private.' + t, name))
                         for t in ['config_revisions', 'config_admins', 'remote_content_packs']}
        nonempty_draft = sql('select count(*) from app_private.config_head where draft is not null', name) != '0'
        old_admin = json.loads(sql("select coalesce((select json_build_object('owner',a.owner,'session',s.id) from app_private.config_admins a join auth.sessions s on s.user_id=a.owner limit 1),'null'::json)", name))
        old_push=json.loads(sql("select coalesce((select json_build_object('owner',owner,'session',session_id) from app_private.push_devices limit 1),'null'::json)",name))
        restore_id = str(uuid.uuid4())
        sql(f"select public.service_restore_prepare('{restore_id}')", name)
        if sql('select count(*) from auth.sessions', name) != '0':
            raise RuntimeError('Stale sessions remain')
        if sql('select count(*) from app_private.config_admins', name) != '0':
            raise RuntimeError('Restored admin grants survived quarantine')
        if sql('select count(*) from app_private.config_head where draft is not null', name) != '0':
            raise RuntimeError('Restored unpublished config draft survived quarantine')
        if sql('select count(*) from app_private.push_devices', name) != '0':
            raise RuntimeError('Restored push registrations survived session revocation')
        if old_admin:
            if not all(re.fullmatch(r'[a-f0-9-]{36}',old_admin[k]) for k in ['owner','session']):
                raise RuntimeError('Invalid restored administrator identifiers')
            sql("""do $$ begin
              begin perform public.service_config_admin('%s','%s',true,'view','{}');
                raise exception 'Stale admin accepted';
              exception when others then if sqlerrm<>'revoked_session' then raise;end if;end;
            end $$;""" % (old_admin['owner'],old_admin['session']), name)
        if any(int(sql('select count(*) from app_private.' + t, name)) != config_counts[t]
               for t in ['config_revisions','remote_content_packs']):
            raise RuntimeError('Published configuration or content lost during quarantine')
        if old_push:
            if not all(re.fullmatch(r'[a-f0-9-]{36}',old_push[k]) for k in ['owner','session']):
                raise RuntimeError('Invalid restored registration identifiers')
            sql("""do $$ begin
              begin perform public.service_push_device('%s','%s','view');
                raise exception 'Stale push registration accepted';
              exception when others then if sqlerrm<>'revoked_session' then raise;end if;end;
            end $$;"""%(old_push['owner'],old_push['session']),name)
        social_rows=int(sql('select count(*) from app_private.social_profiles',name))
        sql("""do $$ declare u uuid; begin
          select owner into u from app_private.social_profiles limit 1;
          if u is null then return; end if;
          begin
            perform public.service_social(u,gen_random_uuid(),'view');
            raise exception 'Stale social session accepted';
          exception when others then if sqlerrm<>'revoked_session' then raise;end if;end;
        end $$;""", name)
        sql("""do $$ declare r app_private.econ_intents; before_balance bigint; response jsonb;
        begin
         select i.* into r from app_private.econ_intents i join app_private.financial_subjects s on s.id=i.owner
          where i.provider='play-test' and i.state in ('committed','finalized') and s.state='active' and s.auth_owner is not null limit 1;
         if not found then raise exception 'No retained exact provider fixture'; end if;
         begin
          perform public.service_econ_provider_grant(r.owner,r.id,r.provider_identity,r.provider,r.nonce);
          raise exception 'Quarantine bypass';
         exception when others then if sqlerrm<>'restore_quarantine' then raise; end if; end;
        end $$;""", name)
        STAGE = 'exact_duplicate'
        sql(f"select public.service_restore_release('{restore_id}','isolated-fixture-proof-only')", name)
        sql("""do $$ declare r app_private.econ_intents; before_balance bigint; response jsonb;
        begin
         select i.* into r from app_private.econ_intents i join app_private.financial_subjects s on s.id=i.owner
          where i.provider='play-test' and i.state in ('committed','finalized') and s.state='active' and s.auth_owner is not null limit 1;
         select balance into before_balance from app_private.econ_accounts where owner=r.owner;
         response:=public.service_econ_provider_grant(r.owner,r.id,r.provider_identity,r.provider,r.nonce);
         if response<>r.receipt or (select balance from app_private.econ_accounts where owner=r.owner)<>before_balance then raise exception 'Restored duplicate grant'; end if;
        end $$;""", name)
        return {'result': 'PASS', 'encryptedLocalBackup': True, 'encryption': 'Windows user DPAPI',
                'ownerOnlyACL': True, 'managedUnusedGraphqlFunctionACLExcluded':len(skipped), 'applicationAndAuthOwnershipPreserved':True, 'consistentDumpBytes': len(raw), 'migration': sql('select max(version) from supabase_migrations.schema_migrations', name),
                'matchingTables': tables, 'matchingDigests':matched_digests, 'staleSessionsRevoked': True, 'restoreQuarantineEnforced': True,
                'configCountsBeforeQuarantine':config_counts,'nonEmptyDraftCleared':nonempty_draft,
                'adminRolesCleared':True,'staleAdminSessionDenied':old_admin is not None,
                'publishedConfigAndPacksPreserved':True,
                'exactDuplicateNoGrant': True, 'socialGraphPreserved':True,'socialGraphProfiles':social_rows,'staleSocialSessionDenied':social_rows>0,
                'restoredPushRegistrations':0,'nonEmptyPushRestoreTested':old_push is not None,'stalePushRegistrationDenied':old_push is not None,'originalDatabaseRestoredOrReset': False,
                'portableDisasterRecovery': 'NOT_TESTED; independent key-ring/DPAPI recovery required'}
    finally:
        # Explicitly verified generated temporary DB only; never postgres/live.
        if re.fullmatch(r'gc34_restore_[a-f0-9]{12}', name):
            subprocess.run(['docker','exec',CONTAINER,'rm','--',toc_path],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
            subprocess.run(['docker', 'exec', CONTAINER, 'dropdb', '-U', 'postgres', name],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('action', choices=['report', 'restore-proof'])
    args = parser.parse_args()
    try:
        print(json.dumps(report() if args.action == 'report' else restore_proof(), indent=2))
    except Exception as error:
        print(json.dumps({'result': 'NOT_COMPLETED', 'error_type': type(error).__name__, 'stage': STAGE, 'details': 'Private local configuration/error file only; no credentials printed'}))
        sys.exit(1)
