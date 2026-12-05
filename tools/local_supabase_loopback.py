"""Bind only this task's three published Supabase containers to loopback.
CLI v2 explicitly publishes 0.0.0.0, overriding Docker network defaults.
Named volumes and original container configuration are preserved; no DB reset.
"""
import http.client
import json
import subprocess

class Pipe:
    def __init__(self):
        self.file = open(r'\\.\pipe\dockerDesktopLinuxEngine', 'r+b', buffering=0)
    def sendall(self, data):
        self.file.write(data)
    def makefile(self, mode):
        return self.file
    def close(self):
        self.file.close()

def api(method, path, body=None):
    connection = http.client.HTTPConnection('localhost')
    connection.sock = Pipe()
    connection.request(method, '/v1.51' + path, body=None if body is None else json.dumps(body),
                       headers={'Content-Type': 'application/json'})
    response = connection.getresponse()
    data = response.read()
    status = response.status
    connection.close()
    if status >= 400:
        raise RuntimeError(f'Docker operation failed: {method} {path} ({status})')
    return json.loads(data) if data else None

def main():
    for service in ['db', 'inbucket', 'kong', 'rest']:
        name = f'supabase_{service}_sail-solve-gc29'
        info = api('GET', '/containers/' + name + '/json')
        bindings = info['HostConfig']['PortBindings'] or {}
        bounded=info['HostConfig'].get('LogConfig',{}) == {'Type':'local','Config':{'max-size':'5m','max-file':'3'}}
        if all(binding['HostIp'] == '127.0.0.1' for values in bindings.values() for binding in values) and bounded:
            continue
        for values in bindings.values():
            for binding in values:
                binding['HostIp'] = '127.0.0.1'
        config = info['Config']
        config['HostConfig'] = info['HostConfig']
        config['HostConfig']['LogConfig']={'Type':'local','Config':{'max-size':'5m','max-file':'3'}}
        if service in ['kong','rest']:
            values=dict(value.split('=',1) for value in config['Env'])
            if service=='kong':
                values.update({'KONG_PROXY_ACCESS_LOG':'off','KONG_ADMIN_ACCESS_LOG':'off'})
            else: values['PGRST_LOG_LEVEL']='error'
            config['Env']=[key+'='+value for key,value in values.items()]
        config['NetworkingConfig'] = {'EndpointsConfig': {
            info['HostConfig']['NetworkMode']: {'Aliases': info['NetworkSettings']['Networks'][info['HostConfig']['NetworkMode']].get('Aliases') or [name]}}}
        if info['HostConfig']['NetworkMode']!='sail-solve-gc29-loopback':
            raise RuntimeError('Unexpected task network; left untouched')
        old = name + '_pre_loopback'
        api('POST', '/containers/' + name + '/stop?t=20')
        api('POST', '/containers/' + name + '/rename?name=' + old)
        try:
            api('POST', '/containers/create?name=' + name, config)
            api('POST', '/containers/' + name + '/start')
        except Exception:
            # Keep the original stopped container/volumes for explicit recovery.
            raise RuntimeError(f'Recoverable container retained as {old}') from None
        api('DELETE', '/containers/' + old)  # No volume deletion.
        print(name + ': loopback/log limits applied; volumes retained')

if __name__ == '__main__':
    main()
