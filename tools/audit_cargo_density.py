"""Read the compiled campaign without changing it or requiring Flutter."""
import argparse
import csv
import json
from pathlib import Path
import sys


def audit(root):
    source = root / 'apps/mobile/lib/development/physical_production_manifest.g.dart'
    manifest = json.loads(source.read_text(encoding='utf-8').split("r'''", 1)[1].rsplit("'''", 1)[0])
    for number, entry in enumerate(manifest['base'] + manifest['extension'], 1):
        state = json.loads(entry['fingerprint'])
        geometry = state['physicalLayout']
        placements = geometry['placements']
        ground = [p for p in placements if p[1] == 0]
        horizontal = sum(abs(p[4]) > abs(p[5]) for p in ground)
        vertical = sum(abs(p[5]) > abs(p[4]) for p in ground)
        yield dict(level=number, cargo=len(placements), ground=len(ground),
                   origins=len({(p[2], p[3]) for p in placements}),
                   layers=max(p[1] for p in placements)+1,
                   horizontal=horizontal, vertical=vertical,
                   ground_ratio=round(len(ground)/len(placements), 3),
                   configuration=entry['id'])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    rows = list(audit(args.root))
    writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)


if __name__ == '__main__':
    main()
