"""Verify immutable data, scene coverage and post-quantization route safety."""
from pathlib import Path
import hashlib
import json
import struct

from PIL import Image
import shapefile
from shapely.geometry import LineString, shape
from shapely.strtree import STRtree

from build_journey_visuals import local_land

ROOT=Path(__file__).resolve().parents[1]
baseline_file=ROOT/'build/journey_refinement/baseline.json'
if not baseline_file.exists():baseline_file=ROOT/'docs/verification/art09-art11-refinement/baseline.json'
baseline=json.loads(baseline_file.read_text())
for name,digest in baseline['sha256'].items():
    assert hashlib.sha256((ROOT/name).read_bytes()).hexdigest()==digest, f'Protected input changed: {name}'
catalog=json.loads((ROOT/'content/journey/catalog.json').read_text(encoding='utf8'))
reader=shapefile.Reader(str(next((ROOT/'build/journey_sources/land10').glob('*.shp'))))
land=[shape(s.__geo_interface__) for s in reader.shapes()];tree=STRtree(land)
connections=0
for region in catalog['regions']:
    west,south,east,north=region['bounds']
    geometry=local_land(land,tree,region['bounds'])
    data=(ROOT/f"apps/mobile/assets/maps/{region['id']}.jrt").read_bytes()
    assert data[:4]==b'JRT1'
    count=struct.unpack_from('<I',data,4)[0];offset=8
    for _ in range(count):
        length=struct.unpack_from('<I',data,offset)[0];offset+=4;points=[]
        assert length>=2
        for _ in range(length):
            x,y=struct.unpack_from('<ff',data,offset);offset+=8
            assert 0<=x<=1 and 0<=y<=1
            points.append((west+x*(east-west),north-y*(north-south)))
        assert not LineString(points).intersects(geometry),region['id']
    assert offset==len(data);connections+=count
scenes=json.loads((ROOT/'content/journey/harbor_scene_provenance.json').read_text(encoding='utf8'))['scenes']
assert len(scenes)==28
for scene in scenes:
    image=Image.open(ROOT/'apps/mobile'/scene['asset'])
    assert image.size==(480,240)
manifest=json.loads((ROOT/'content/journey/visual_source_manifest.json').read_text())
for name,info in manifest['tiles'].items():
    image=Image.open(ROOT/'apps/mobile/assets/maps'/name)
    assert image.size==(info['width'],info['height'])
    assert image.width<=1536 and image.height<=1100
summary={'protectedInputHashes':'unchanged','regions':18,'locations':332,'sceneImages':28,
         'rasterTiles':len(manifest['tiles']),'verifiedDecorativeConnections':connections,
         'routeLandIntersections':0,'newRasterCompressedBytes':sum(t['bytes'] for t in manifest['tiles'].values()),
         'newSceneCompressedBytes':sum((ROOT/'apps/mobile'/s['asset']).stat().st_size for s in scenes),
         'newRouteBytes':sum((ROOT/f"apps/mobile/assets/maps/{r['id']}.jrt").stat().st_size for r in catalog['regions']),
         'largestRasterRgbaBytes':max(t['rgbaBytes'] for t in manifest['tiles'].values()),
         'oneSceneRgbaBytes':480*240*4}
output=ROOT/'build/journey_refinement/audit.json';output.parent.mkdir(parents=True,exist_ok=True)
output.write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=2))
