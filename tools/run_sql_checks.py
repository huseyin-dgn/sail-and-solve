"""Fail on SQL errors, missing pgTAP plan, failed assertions or wrong count."""
import argparse
import re
import subprocess
from pathlib import Path

def validate_pg_tap(text, status):
    plan = re.search(r'\b1\.\.(\d+)\b', text)
    count = len(re.findall(r'^\s*ok \d+\b', text, re.M))
    if status or 'not ok' in text or re.search(r'#\s*(SKIP|TODO)', text, re.I) or not plan or count != int(plan[1]):
        raise ValueError('SQL assertion/plan failure')
    return count


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--container', default='supabase_db_sail-solve-gc29')
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    total = 0
    for file in sorted(Path('supabase/tests').glob('*.sql')):
        run = subprocess.run(['docker', 'exec', '-i', args.container, 'psql', '-U', 'postgres',
                              '-d', 'postgres', '-v', 'ON_ERROR_STOP=1'], input=file.read_bytes(), capture_output=True)
        text = run.stdout.decode('utf-8', errors='replace')
        if args.output:
            args.output.mkdir(parents=True, exist_ok=True)
            (args.output / (file.stem + '.log')).write_text(text, encoding='utf-8')
        try:
            count = validate_pg_tap(text, run.returncode)
        except ValueError:
            raise SystemExit('FAIL: ' + file.name + ' (inspect SQL evidence; credentials omitted)')
        print(f'PASS: {file.name}: {count} assertions')
        total += count
    print(f'Total: {total} SQL assertions')

if __name__ == "__main__":
    main()
