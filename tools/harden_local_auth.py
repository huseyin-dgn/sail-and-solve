"""Apply the repo's reauthentication setting only to the existing task Auth container."""
import time
import urllib.request
from local_supabase_loopback import api

name = 'supabase_auth_sail-solve-gc29'
info = api('GET', '/containers/' + name + '/json')
if info['HostConfig']['NetworkMode'] != 'sail-solve-gc29-loopback':
    raise SystemExit('Unexpected task Auth network; left untouched')
setting = 'GOTRUE_SECURITY_UPDATE_PASSWORD_REQUIRE_REAUTHENTICATION'
current = dict(v.split('=', 1) for v in info['Config']['Env'])
bounded = info['HostConfig'].get('LogConfig', {}) == {'Type':'local','Config':{'max-size':'5m','max-file':'3'}}
if current.get(setting) != 'true' or not bounded:
    current[setting] = 'true'
    config = info['Config']
    config['Env'] = [k + '=' + v for k, v in current.items()]
    config['HostConfig'] = info['HostConfig']
    config['HostConfig']['LogConfig'] = {'Type': 'local', 'Config': {'max-size': '5m', 'max-file': '3'}}
    config['NetworkingConfig'] = {'EndpointsConfig': {
        info['HostConfig']['NetworkMode']: {'Aliases': [name]}}}
    old = name + '_gc34_previous'
    api('POST', '/containers/' + name + '/stop?t=20')
    api('POST', '/containers/' + name + '/rename?name=' + old)
    try:
        api('POST', '/containers/create?name=' + name, config)
        api('POST', '/containers/' + name + '/start')
    except Exception:
        raise SystemExit('Recoverable task Auth retained as ' + old) from None
    api('DELETE', '/containers/' + old)  # No volume removal; same PostgreSQL.
for attempt in range(30):
    try:
        with urllib.request.urlopen('http://127.0.0.1:54321/auth/v1/health', timeout=2) as r:
            if r.status == 200:
                break
    except Exception:
        if attempt == 29:
            raise SystemExit('Task Auth health unavailable; investigate local logs privately') from None
        time.sleep(.5)
print('PASS: task Auth recent-proof password-change setting enabled; existing DB/keys preserved.')
