"""Read-only audit using checked-in identities and pinned source coast data.

No ignored historical baseline, fixed scene count or relief download required.
"""
from pathlib import Path
import hashlib
import json

from PIL import Image
import shapefile
from shapely.geometry import shape
from shapely.strtree import STRtree

from build_journey_visuals import local_land
from reorder_journey_routes import catalog_check, projected_land, decode_routes, crossing_count, length_km

ROOT=Path(__file__).resolve().parents[1]

def main():
    catalog=json.loads((ROOT/'content/journey/catalog.json').read_text(encoding='utf8'))
    catalog_check(catalog)
    source=ROOT/'build/journey_sources/land10.zip'
    expected=next(s['sha256'] for s in json.loads((ROOT/'content/journey/source_manifest.json').read_text())['sources'] if s['file']=='land10.zip')
    assert hashlib.sha256(source.read_bytes()).hexdigest()==expected
    reader=shapefile.Reader(str(source))
    land=[shape(s.__geo_interface__) for s in reader.shapes()];tree=STRtree(land)
    manifest=json.loads((ROOT/'content/journey/visual_source_manifest.json').read_text())
    result={}
    for region in catalog['regions']:
        geometry=projected_land(region,local_land(land,tree,region['bounds']))
        data=(ROOT/f"apps/mobile/assets/maps/{region['id']}.jrt").read_bytes()
        lines=decode_routes(data);info=manifest['routes'][region['id']]
        assert all(not line.intersects(geometry) for line in lines),region['id']
        assert len(lines)==info['connections']
        assert len(lines)+len(info['omitted'])==len(region['locations'])-1
        expected_pairs=[(a['id'],b['id']) for a,b in zip(region['locations'],region['locations'][1:])]
        assert sorted(tuple(p[:2]) for p in info['pairs']+info['omitted'])==sorted(expected_pairs)
        assert hashlib.sha256(data).hexdigest()==info['sha256']
        assert crossing_count(lines)==info['crossings']
        result[region['id']]={'connections':len(lines),'omitted':len(info['omitted']),
                              'crossings':crossing_count(lines),'lengthKm':round(length_km(region,lines),2)}
    scenes=json.loads((ROOT/'content/journey/harbor_scene_provenance.json').read_text(encoding='utf8'))['scenes']
    registered=json.loads((ROOT/'content/journey/harbor_scenes.json').read_text(encoding='utf8'))['scenes']
    assert {s['id'] for s in scenes}=={s['id'] for s in registered}
    ids={p['id'] for r in catalog['regions'] for p in r['locations']}
    assert len({s['id'] for s in scenes})==len(scenes) and all(s['id'] in ids for s in scenes)
    digests={};pixels={}
    for scene in scenes:
        path=ROOT/'apps/mobile'/scene['asset']
        with Image.open(path) as image:
            assert image.size==(480,240) and image.format=='WEBP'
            pixel_digest=hashlib.sha256(image.convert('RGB').tobytes()).hexdigest()
            assert pixel_digest not in pixels,f'Duplicate decoded harbor image: {path}'
            pixels[pixel_digest]=scene['id']
        digest=hashlib.sha256(path.read_bytes()).hexdigest()
        assert scene.get('sha256',digest)==digest,f'Harbor provenance hash mismatch: {path}'
        assert digest not in digests, f'Duplicate harbor image: {path}'
        digests[digest]=scene['id']
    for name,info in manifest['tiles'].items():
        path=ROOT/'apps/mobile/assets/maps'/name
        with Image.open(path) as image: assert image.size==(info['width'],info['height'])
        assert path.stat().st_size==info['bytes']
    summary={'regions':len(catalog['regions']),'locations':len(ids),'identityAndBindings':'unchanged',
             'sceneImages':len(scenes),'missingScenes':sorted(ids-{s['id'] for s in scenes}),
             'routeLandIntersections':0,'routes':result,
             'assetBytes':sum(p.stat().st_size for p in (ROOT/'apps/mobile/assets').rglob('*') if p.is_file())}
    output=ROOT/'build/journey-finalization/audit.json';output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(json.dumps(summary,indent=2)+'\n')
    print(json.dumps(summary,indent=2))

if __name__=='__main__':main()
