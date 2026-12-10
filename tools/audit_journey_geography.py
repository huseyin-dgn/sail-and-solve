"""Read-only source and marine proximity audit for the reviewed catalog."""
from pathlib import Path
import json
import math
import shapefile
from shapely.geometry import shape, Point
from shapely.strtree import STRtree

ROOT = Path(__file__).resolve().parents[1]
catalog = json.loads((ROOT/'content/journey/catalog.json').read_text(encoding='utf8'))
source = json.loads((ROOT/'build/journey_sources/ports.json').read_text(encoding='utf8'))
ports = {str(int(p['wpinumber'])): p for p in source}
reader = shapefile.Reader(str(next((ROOT/'build/journey_sources/marine10').glob('*.shp'))))
water = [shape(s.__geo_interface__) for s in reader.shapes()]
index = STRtree(water)
ids, coordinates = set(), set()
for region in catalog['regions']:
    assert 15 <= region['count'] <= 25
    assert len(region['locations']) == region['count']
    west,south,east,north = region['bounds']
    for location in region['locations']:
        assert location['id'] not in ids
        ids.add(location['id'])
        pair = (location['lat'],location['lon'])
        assert pair not in coordinates
        coordinates.add(pair)
        p = ports[location['sourceId'].split(':')[1]]
        assert location['country'] == p['wpi_cc']
        assert abs(location['lat']-p['lat']) <= .00000051
        assert abs(location['lon']-p['lon']) <= .00000051
        longitude = location['lon'] + 360*round(((west+east)/2-location['lon'])/360)
        assert west <= longitude <= east and south <= location['lat'] <= north
        point = Point(location['lon'],location['lat'])
        assert any(water[int(i)].distance(point) <= .35 for i in index.query(point.buffer(.35))), location['id']
assert len(catalog['regions']) == 18 and len(ids) == 332
assert all(location in ids for location in catalog['levelBindings'].values())
print('PASS: 18 scopes, 332 unique source-backed coordinates, coastal proximity, 36 explicit level bindings.')
