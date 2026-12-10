"""Fetch build-time public-domain inputs. Never called by the application.

Static archives are checked against content/journey/source_manifest.json.
WPI is a live mirror: catalog.json is the reviewed, pinned subset; fetching a
new snapshot does not edit it or remap existing gameplay IDs.
"""
from pathlib import Path
import hashlib
import json
import requests

ROOT = Path(__file__).resolve().parents[1]
destination = ROOT / 'build/journey_sources'
destination.mkdir(parents=True, exist_ok=True)
manifest = json.loads((ROOT/'content/journey/source_manifest.json').read_text())
expected = {r['file']: r['sha256'] for r in manifest['sources']}
urls = {
    'land110.zip': 'https://naciscdn.org/naturalearth/110m/physical/ne_110m_land.zip',
    'land10.zip': 'https://naciscdn.org/naturalearth/10m/physical/ne_10m_land.zip',
    'marine10.zip': 'https://naciscdn.org/naturalearth/10m/physical/ne_10m_geography_marine_polys.zip',
}
for name, url in urls.items():
    path = destination/name
    if not path.exists():
        response = requests.get(url, timeout=60)
        response.raise_for_status()
        path.write_bytes(response.content)
    actual = hashlib.sha256(path.read_bytes()).hexdigest()
    if actual != expected[name]:
        raise ValueError(f'{name}: upstream archive changed; review before rebuilding')
    print(name, actual)

if not (destination/'ports.json').exists():
    rows = []
    url = 'https://arcgis.netl.doe.gov/server/rest/services/Hosted/CCS_EJ_SJ_Data/FeatureServer/17/query'
    for offset in range(0, 20000, 2000):
        response = requests.get(url, params={
            'where': '1=1', 'outFields': 'wpinumber,main_port_name,alternate_name,wpi_cc,regionname',
            'returnGeometry': 'true', 'outSR': 4326, 'f': 'json',
            'resultRecordCount': 2000, 'resultOffset': offset, 'orderByFields': 'objectid',
        }, timeout=60)
        response.raise_for_status()
        data = response.json()
        if 'error' in data:
            raise ValueError(data['error'])
        rows.extend(dict(x['attributes'], lat=x['geometry']['y'], lon=x['geometry']['x']) for x in data['features'])
        if not data.get('exceededTransferLimit'):
            break
    (destination/'ports.json').write_text(json.dumps(rows, ensure_ascii=False), encoding='utf8')
    print('WPI refreshed. Review changes before running the one-time selector.')
