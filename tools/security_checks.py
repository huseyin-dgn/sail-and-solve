"""Bounded, redacted repository/history/artifact and OSV checks; no credentials printed."""
import argparse
import base64
import io
import json
import re
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

JWT = re.compile(rb'eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}')
PEM = re.compile(rb'-----BEGIN (?:RSA |EC )?PRIVATE KEY-----\r?\n(?:[A-Za-z0-9+/=]{32,}\r?\n)+-----END (?:RSA |EC )?PRIVATE KEY-----')
SECRET = re.compile(rb'sb_secret_[A-Za-z0-9_-]{20,}')


def findings(data):
    if data.startswith((b'\xff\xfe', b'\xfe\xff')):
        data = data.decode('utf-16').encode()
    result = []
    try:
        value = json.loads(data)
        if isinstance(value, dict):
            if isinstance(value.get('private_key'), str) and PEM.search(value['private_key'].encode()):
                result.append((1, 'JSON-private-key-material'))
            if set(value) == {'current', 'keys'} and isinstance(value['keys'], dict) and value['current'] in value['keys']:
                if any(isinstance(v, str) and len(base64.b64decode(v, validate=True)) == 32 for v in value['keys'].values()):
                    result.append((1, 'Play-encryption-key-ring'))
    except (ValueError, TypeError, RecursionError):
        pass
    for pattern, kind in [(PEM, 'private-key-material'), (SECRET, 'Supabase-secret-key')]:
        for match in pattern.finditer(data):
            result.append((data[:match.start()].count(b'\n') + 1, kind))
    for match in JWT.finditer(data):
        try:
            payload = match[0].split(b'.')[1]
            claims = json.loads(base64.urlsafe_b64decode(payload + b'=' * (-len(payload) % 4)))
            if claims.get('role') == 'service_role':
                result.append((data[:match.start()].count(b'\n') + 1, 'service-role-JWT'))
        except (ValueError, TypeError, AttributeError):
            pass
    return result


def git(*args):
    return subprocess.check_output(['git', *args])


def scan_repo(history):
    hits, checked, skipped = [], 0, 0
    paths = git('ls-files', '-z').decode().split('\0')
    # Include new task sources too. Never scan ignored private runtime configuration.
    paths += git('ls-files', '--others', '--exclude-standard', '-z').decode().split('\0')
    for name in sorted(set(filter(None, paths))):
        p = Path(name)
        if not p.is_file():
            continue
        if p.stat().st_size > 2 * 1024 * 1024:
            skipped += 1
            continue
        data = p.read_bytes()
        if b'\0' in data[:1024] and not data.startswith((b'\xff\xfe', b'\xfe\xff')):
            skipped += 1
            continue
        checked += 1
        for line, kind in findings(data):
            hits.append({'file': name, 'line': line, 'type': kind, 'value': '[REDACTED]'})
        if p.name == '.env':
            hits.append({'file': name, 'type': 'tracked-env-review', 'value': '[REDACTED]'})
    historical = 0
    if history:
        import threading
        candidates = []
        for row in git('rev-list', '--objects', '--all').decode().splitlines():
            if ' ' not in row:
                continue
            oid, name = row.split(' ', 1)
            if Path(name).suffix.lower() in {'.dart', '.py', '.ps1', '.sql', '.md', '.txt', '.log', '.json', '.yaml', '.yml', '.env', '.pem', '.key', '.p8', '.example'}:
                candidates.append((oid, name))
        metadata = subprocess.run(['git', 'cat-file', '--batch-check'],
            input=('\n'.join(oid for oid, _ in candidates)+'\n').encode(), capture_output=True, check=True).stdout.decode().splitlines()
        selected = []
        for entry, meta in zip(candidates, metadata):
            fields = meta.split()
            if len(fields)==3 and fields[1]=='blob' and int(fields[2]) <= 2*1024*1024:
                selected.append(entry)
            else:
                skipped += 1
        process = subprocess.Popen(['git', 'cat-file', '--batch'], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        def feed():
            process.stdin.write(('\n'.join(oid for oid, _ in selected)+'\n').encode())
            process.stdin.close()
        writer = threading.Thread(target=feed, daemon=True)
        writer.start()
        for oid, name in selected:
            header = process.stdout.readline().split()
            if len(header)!=3 or header[1]!=b'blob':
                process.kill()
                raise ValueError('Incomplete history stream')
            data = process.stdout.read(int(header[2]))
            if len(data)!=int(header[2]) or process.stdout.read(1)!=b'\n':
                process.kill()
                raise ValueError('Truncated history stream')
            historical += 1
            for line, kind in findings(data):
                commit = git('log', '--all', '--format=%H', '-1', '--find-object=' + oid, '--', name).decode().strip()
                hits.append({'file': name, 'blob': oid, 'commit': commit, 'line': line,
                             'type': kind, 'value': '[REDACTED]'})
        writer.join(timeout=10)
        if process.wait(timeout=10):
            raise ValueError('History scan incomplete')
    print(json.dumps({'scope': 'source/history', 'current_text_files': checked,
                      'historical_blobs': historical, 'skipped_binary_or_large': skipped,
                      'findings': hits}, indent=2))
    return not hits


def scan_artifact(path):
    problems = []
    def stream(source, label):
        tail = b''
        while chunk := source.read(1024 * 1024):
            data = tail + chunk
            for _, kind in findings(data):
                problems.append({'entry': label, 'type': kind, 'value': '[REDACTED]'})
            tail = data[-65536:]
    if path.suffix == '.apk':
        with zipfile.ZipFile(path) as z:
            for item in z.infolist():
                with z.open(item) as source:
                    stream(source, item.filename)
    else:
        with path.open('rb') as source:
            stream(source, path.name)
    print(json.dumps({'scope': 'artifact', 'file': str(path), 'findings': problems}))
    return not problems


def osv(maven_report=None):
    ecosystem = 'Maven' if maven_report else 'Pub'
    packages = []
    if maven_report:
        text = maven_report.read_text(encoding='utf-8-sig')
        packages = sorted({(m[1]+':'+m[2], m[4] or m[3]) for m in re.finditer(
            r'([\w.-]+):([\w.-]+):([0-9][\w.+-]*)(?: -> ([0-9][\w.+-]*))?', text)})
    else:
        lock = Path('pubspec.lock').read_text(encoding='utf-8')
        for match in re.finditer(r'^  (\w+):\n((?: {4}.*\n)+)', lock, re.M):
            body = match[2]
            version = re.search(r'^    version: "?([^"\n]+)', body, re.M)
            if '    source: hosted' in body and version:
                packages.append((match[1], version[1]))
    if not packages:
        raise ValueError('No locked hosted packages found')
    hits = []
    for start in range(0, len(packages), 50):
        group = packages[start:start + 50]
        payload = {'queries': [{'package': {'name': n, 'ecosystem': ecosystem}, 'version': v} for n, v in group]}
        req = urllib.request.Request('https://api.osv.dev/v1/querybatch',
                                     data=json.dumps(payload).encode(), headers={'Content-Type': 'application/json'})
        with urllib.request.urlopen(req, timeout=30) as response:
            raw = response.read(2 * 1024 * 1024 + 1)
            if len(raw) > 2 * 1024 * 1024:
                raise ValueError('OSV response limit')
            result = json.loads(raw)['results']
        if len(result) != len(group) or any(r.get('next_page_token') for r in result):
            raise ValueError('Incomplete OSV result')
        for (name, version), result in zip(group, result):
            for item in result.get('vulns', []):
                hits.append({'package': name, 'version': version, 'advisory': item['id']})
    print(json.dumps({'scope': ecosystem+' resolved dependencies', 'checked': len(packages),
                      'findings': hits, 'source': 'https://api.osv.dev/v1/querybatch'}, indent=2))
    return not hits


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--history', action='store_true')
    parser.add_argument('--osv', action='store_true')
    parser.add_argument('--artifact', type=Path)
    parser.add_argument('--maven-report', type=Path)
    args = parser.parse_args()
    try:
        ok = osv(args.maven_report) if args.osv or args.maven_report else scan_artifact(args.artifact) if args.artifact else scan_repo(args.history)
        sys.exit(0 if ok else 1)
    except Exception as error:
        # Never stringify exceptions carrying a response/request/credential.
        print(json.dumps({'status': 'INCOMPLETE', 'error_type': type(error).__name__}))
        sys.exit(2)
