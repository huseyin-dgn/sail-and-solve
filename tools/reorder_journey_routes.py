"""Offline catalog ordering and source-coast-validated JRT1 compiler.

No relief download. Stage every output, validate float32 routes, then publish
with rollback. Stable identities are checked against identity_lock.json.
"""
from pathlib import Path
import argparse
import hashlib
import json
import math
import struct
import tempfile

import numpy as np
import shapefile
from scipy.ndimage import binary_dilation
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra, connected_components
from shapely import contains_xy, segmentize
from shapely.geometry import LineString, Polygon, Point, shape
from shapely.ops import unary_union
from shapely.strtree import STRtree

from build_journey_visuals import local_land, polar_point

ROOT = Path(__file__).resolve().parents[1]
CONTENT = ROOT / 'content/journey'
MAPS = ROOT / 'apps/mobile/assets/maps'


def catalog_check(catalog):
    lock = json.loads((CONTENT / 'identity_lock.json').read_text(encoding='utf8'))
    ports = [p for r in catalog['regions'] for p in r['locations']]
    assert len(catalog['regions']) == 18 and len(ports) == 332
    assert len({p['id'] for p in ports}) == 332
    assert {p['id']: p for p in ports} == lock['locations'], 'Port identity/coordinates changed'
    assert catalog['levelBindings'] == lock['levelBindings'], 'Level binding changed'
    assert {p['id']:r['id'] for r in catalog['regions'] for p in r['locations']} == lock['locationRegions'], 'Port region changed'
    assert {r['id']: r['bounds'] for r in catalog['regions']} == lock['regionBounds']
    assert all(len(r['locations']) == r['count'] for r in catalog['regions'])


def project(region, lon, lat):
    w, s, e, n = region['bounds']
    if region['id'] == 'arctic':
        return polar_point(lon, lat, s)
    lon += 360 * round(((w + e) / 2 - lon) / 360)
    return ((lon - w) / (e - w), (n - lat) / (n - s))


def projected_land(region, geometry):
    def ring(coords):
        return [project(region, x, y) for x, y in coords]
    def polygon(p):
        # Densified latitude edges become arcs, not chords, in polar space.
        p = segmentize(p, .1) if region['id'] == 'arctic' else p
        return Polygon(ring(p.exterior.coords), [ring(r.coords) for r in p.interiors])
    parts = [geometry] if geometry.geom_type == 'Polygon' else geometry.geoms
    return unary_union([polygon(p) for p in parts if p.geom_type == 'Polygon'])


def decode_routes(data):
    if data[:4] != b'JRT1':
        raise ValueError('Invalid JRT1 header')
    count, = struct.unpack_from('<I', data, 4)
    offset = 8
    lines = []
    for _ in range(count):
        size, = struct.unpack_from('<I', data, offset)
        offset += 4
        if size < 2 or offset + size * 8 > len(data):
            raise ValueError('Invalid JRT1 line')
        points = [struct.unpack_from('<ff', data, offset + i * 8) for i in range(size)]
        if not all(math.isfinite(v) and 0 <= v <= 1 for p in points for v in p):
            raise ValueError('Invalid route coordinate')
        lines.append(LineString(points))
        offset += size * 8
    if offset != len(data):
        raise ValueError('Trailing JRT1 bytes')
    return lines


def encode_routes(lines):
    result = bytearray(b'JRT1') + struct.pack('<I', len(lines))
    for line in lines:
        result += struct.pack('<I', len(line.coords))
        for point in line.coords:
            result += struct.pack('<ff', *point)
    return bytes(result)


def crossing_count(lines):
    return sum(a.crosses(b) for i, a in enumerate(lines) for b in lines[i + 1:])


def haversine(a, b):
    lat1, lat2 = math.radians(a[1]), math.radians(b[1])
    dl = math.radians(b[0] - a[0]); dy = lat2 - lat1
    h = math.sin(dy / 2)**2 + math.cos(lat1) * math.cos(lat2) * math.sin(dl / 2)**2
    return 12742 * math.asin(min(1, math.sqrt(h)))


def length_km(region, lines, legacy=False):
    w, s, e, n = region['bounds']
    def inverse(x, y):
        if region['id'] == 'arctic' and not legacy:
            dx, dy = 2*x-1, 2*y-1
            return (math.degrees(math.atan2(dx, dy)), 90-math.hypot(dx, dy)*(90-s))
        return (w+x*(e-w), n-y*(n-s))
    return sum(haversine(inverse(*a), inverse(*b)) for line in lines
               for a, b in zip(line.coords, list(line.coords)[1:]))


class MarineGraph:
    def __init__(self, region, land, resolution=600):
        self.region, self.land = region, land
        w, s, e, n = region['bounds']
        aspect = 1 if region['id'] == 'arctic' else (e-w)*math.cos(math.radians((s+n)/2))/(n-s)
        self.width = max(64, round(resolution * min(1, aspect)))
        self.height = max(64, round(resolution * min(1, 1/aspect)))
        h, w = self.height, self.width
        xx, yy = np.meshgrid((np.arange(w)+.5)/w, (np.arange(h)+.5)/h)
        # Cover the whole cell footprint, including islands smaller than a
        # single grid cell. Center-only rasterization misses those coastlines.
        conservative_land = land.buffer(math.hypot(1/w, 1/h)/2, quad_segs=2)
        water = ~binary_dilation(contains_xy(conservative_land, xx, yy), iterations=1)
        if region['id'] == 'arctic':
            water &= (xx-.5)**2 + (yy-.5)**2 < .25
        self.water = water
        self.xx, self.yy = xx, yy
        ids = np.arange(w*h).reshape(h, w)
        rows, cols, weights = [], [], []
        for dy, dx in [(0, 1), (1, 0), (1, 1), (1, -1)]:
            y0, y1 = max(0, -dy), min(h, h-dy)
            x0, x1 = max(0, -dx), min(w, w-dx)
            a = (slice(y0, y1), slice(x0, x1)); b = (slice(y0+dy, y1+dy), slice(x0+dx, x1+dx))
            valid = water[a] & water[b]
            if dx and dy:
                valid &= water[y0:y1, x0+dx:x1+dx] & water[y0+dy:y1+dy, x0:x1]
            ai, bi = ids[a][valid], ids[b][valid]
            rows.extend([ai, bi]); cols.extend([bi, ai])
            weight = math.hypot(dx*aspect/w, dy/h)
            weights.extend([np.full(len(ai), weight)]*2)
        matrix = coo_matrix((np.concatenate(weights), (np.concatenate(rows), np.concatenate(cols))), shape=(w*h, w*h)).tocsr()
        self.matrix = matrix
        _, components = connected_components(matrix, directed=False)
        sizes = np.bincount(components[water.ravel()], minlength=components.max()+1)
        # Retain separate seas divided by unresolved straits (Black Sea,
        # Marmara, Baltic), while rejecting tiny isolated inland grid pockets.
        self.water = water & (sizes[components].reshape(h, w) >= max(16, sizes.max() * .005))
        self.nodes = [self.snap(project(region, p['lon'], p['lat'])) for p in region['locations']]
        starts = [node if node is not None else 0 for node in self.nodes]
        self.distances, self.previous = dijkstra(matrix, directed=False, indices=starts, return_predecessors=True)
        self.cache = {}

    def snap(self, point):
        x, y = point[0]*self.width-.5, point[1]*self.height-.5
        # Conservative offshore endpoint, bounded to 12 source-grid cells.
        candidates = []
        for yy in range(max(0, round(y)-12), min(self.height, round(y)+13)):
            for xx in range(max(0, round(x)-12), min(self.width, round(x)+13)):
                distance = (xx-x)**2 + (yy-y)**2
                if distance <= 144 and self.water[yy, xx]:
                    candidates.append((distance, yy*self.width+xx))
        return min(candidates)[1] if candidates else None

    def route(self, a, b):
        key = tuple(sorted((a, b)))
        if key in self.cache:
            return self.cache[key]
        a, b = key
        start, end = self.nodes[a], self.nodes[b]
        if start is None or end is None or start == end or not np.isfinite(self.distances[a, end]):
            self.cache[key] = None
            return None
        path = [end]
        while path[-1] != start:
            node = int(self.previous[a, path[-1]])
            if node < 0:
                self.cache[key] = None
                return None
            path.append(node)
        line = LineString([((i % self.width+.5)/self.width, (i//self.width+.5)/self.height) for i in path[::-1]])
        simplified = line.simplify(.45/max(self.width, self.height))
        if not simplified.intersects(self.land):
            line = simplified
        # Validate the actual exported float32 coordinates against source land.
        line = decode_routes(encode_routes([line]))[0]
        if line.intersects(self.land):
            line = None
        self.cache[key] = line
        return line

    def avoiding(self, a, b, obstacles):
        """Alternate marine path around existing routes; endpoints stay offshore."""
        start, end = self.nodes[a], self.nodes[b]
        if start is None or end is None: return None
        clearance = 1.25 / max(self.width, self.height)
        barrier = unary_union(obstacles).buffer(clearance)
        for node in [start, end]:
            point = Point((node % self.width+.5)/self.width, (node//self.width+.5)/self.height)
            barrier = barrier.difference(point.buffer(clearance*3))
        allowed = self.water & ~contains_xy(barrier, self.xx, self.yy)
        nodes = np.flatnonzero(allowed.ravel())
        indices = np.full(self.width*self.height,-1,dtype=np.int32); indices[nodes] = np.arange(len(nodes))
        if indices[start] < 0 or indices[end] < 0: return None
        matrix = self.matrix[nodes][:,nodes]
        distances, previous = dijkstra(matrix,directed=False,indices=int(indices[start]),return_predecessors=True)
        if not np.isfinite(distances[indices[end]]): return None
        path = [int(indices[end])]
        while path[-1] != indices[start]:
            path.append(int(previous[path[-1]]))
        coordinates = [((nodes[i] % self.width+.5)/self.width, (nodes[i]//self.width+.5)/self.height) for i in path[::-1]]
        line = LineString(coordinates)
        simplified = line.simplify(.3/max(self.width,self.height))
        if not simplified.intersects(self.land): line=simplified
        line=decode_routes(encode_routes([line]))[0]
        return None if line.intersects(self.land) else line


def untangle(graph, lines, pairs):
    """Resolve actual crossings with alternate water paths, retaining all links.

    Never hide an intersection by dropping a route. Reject excessive detours.
    """
    lines=list(lines)
    while True:
        count=crossing_count(lines)
        if count == 0: return lines
        best=None; best_score=(count,float('inf'))
        for i,line in enumerate(lines):
            crossed=[other for j,other in enumerate(lines) if j!=i and line.crosses(other)]
            if not crossed: continue
            obstacles=[[other for j,other in enumerate(lines) if j!=i]]+[[other] for other in crossed]
            for barriers in obstacles:
                replacement=graph.avoiding(*pairs[i],barriers)
                if replacement is None or replacement.length > line.length*1.6: continue
                candidate=lines[:i]+[replacement]+lines[i+1:]
                score=(crossing_count(candidate),sum(l.length for l in candidate))
                if score[0] < count and score < best_score: best,best_score=candidate,score
        if best is None: return lines
        lines=best


def apply_refinements(region, geometry, lines, pairs):
    """Replay source-validated missing links in either offline compiler."""
    path = CONTENT/'route_refinements.json'
    if not path.exists(): return lines, pairs
    saved = json.loads(path.read_text(encoding='utf8'))
    expected = next(s['sha256'] for s in json.loads((CONTENT/'source_manifest.json').read_text())['sources'] if s['file']=='land10.zip')
    if saved['sourceSha256'] != expected: raise ValueError('Refinement coastline snapshot changed')
    ordered = [(a['id'], b['id']) for a,b in zip(region['locations'], region['locations'][1:])]
    by_pair = {tuple(pair):line for pair,line in zip(pairs,lines)}
    for item in saved.get('regions',{}).get(region['id'],[]):
        pair = tuple(item['pair'])
        if pair not in ordered: raise ValueError('Refinement changes chapter order')
        line = decode_routes(encode_routes([LineString(item['points'])]))[0]
        if line.intersects(geometry): raise ValueError(f'Refined route intersects source land: {pair}')
        by_pair[pair] = line
    selected = [p for p in ordered if p in by_pair]
    result = [by_pair[p] for p in selected]
    if crossing_count(result): raise ValueError('Refinements introduce a route crossing')
    return result, [list(p) for p in selected]


def best_order(graph):
    # Presentation geography must never be reshuffled to maximize coarse-grid
    # connectivity. Separate the reviewed coastal itinerary from route solving.
    reviewed=json.loads((CONTENT/'route_order_seeds.json').read_text())['reviewedOrders'][graph.region['id']]
    ids={p['id']:i for i,p in enumerate(graph.region['locations'])}
    if len(reviewed)!=len(ids) or set(reviewed)!=set(ids):
        raise ValueError('Reviewed order is not an identity-preserving permutation')
    return [ids[id] for id in reviewed]


def publish(outputs):
    originals = {path: path.read_bytes() if path.exists() else None for path in outputs}
    try:
        for path, data in outputs.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
                temporary = Path(f.name); f.write(data)
            try:
                temporary.replace(path)
            finally:
                temporary.unlink(missing_ok=True)
    except BaseException:
        for path, data in originals.items():
            if data is None:
                path.unlink(missing_ok=True)
            else:
                path.write_bytes(data)
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--catalog-check', action='store_true')
    parser.add_argument('--resolution', type=int, help='Override reviewed per-region marine grid resolution')
    parser.add_argument('--apply', action='store_true', help='Publish validated staged outputs; default is preview only')
    args = parser.parse_args()
    catalog = json.loads((CONTENT/'catalog.json').read_text(encoding='utf8'))
    catalog_check(catalog)
    if args.catalog_check:
        print('PASS: 18 regions, 332 immutable locations, unchanged bindings and bounds')
        return
    source = ROOT/'build/journey_sources/land10.zip'
    expected = next(s['sha256'] for s in json.loads((CONTENT/'source_manifest.json').read_text())['sources'] if s['file'] == 'land10.zip')
    if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
        raise ValueError('Source land snapshot changed')
    reader = shapefile.Reader(str(source))
    land = [shape(s.__geo_interface__) for s in reader.shapes()]; tree = STRtree(land)
    outputs = {}; report = {}
    manifest = json.loads((CONTENT/'visual_source_manifest.json').read_text())
    for region in catalog['regions']:
        print('Compiling', region['id'], flush=True)
        region['locations'].sort(key=lambda p: p['id'])
        geometry = projected_land(region, local_land(land, tree, region['bounds']))
        resolution = args.resolution or json.loads((CONTENT/'route_order_seeds.json').read_text())['routeResolutions'].get(region['id'],600)
        graph = MarineGraph(region, geometry, resolution)
        order = best_order(graph)
        locations = region['locations']
        lines, omitted, pairs, indices = [], [], [], []
        for a, b in zip(order, order[1:]):
            line = graph.route(a, b)
            pair = [locations[a]['id'], locations[b]['id']]
            if line is None:
                omitted.append(pair + ['No source-validated connected marine grid; narrow harbor/strait or inland endpoint'])
            else:
                lines.append(line); pairs.append(pair); indices.append((a,b))
        lines = untangle(graph, lines, indices)
        lines, pairs = apply_refinements(dict(region, locations=[locations[i] for i in order]), geometry, lines, pairs)
        covered = {tuple(p) for p in pairs}
        omitted = [p for p in omitted if tuple(p[:2]) not in covered]
        data = encode_routes(lines)
        assert all(not line.intersects(geometry) for line in decode_routes(data))
        old = decode_routes((MAPS/f"{region['id']}.jrt").read_bytes())
        info = {'connections':len(lines), 'omitted':omitted, 'pairs':pairs,
                'sourceLandIntersections':0, 'bytes':len(data), 'crossings':crossing_count(lines),
                'lengthKm':round(length_km(region, lines), 2), 'sha256':hashlib.sha256(data).hexdigest(),
                'projection':'northPolarAzimuthalEquidistant' if region['id']=='arctic' else 'equirectangular',
                'resolution':resolution}
        report[region['id']] = {'before':{'connections':len(old), 'omitted':manifest['routes'][region['id']]['omitted'],
                                         'crossings':crossing_count(old), 'lengthKm':round(length_km(region, old, legacy=manifest['routes'][region['id']].get('projection') is None), 2),
                                         'projection':manifest['routes'][region['id']].get('projection', 'legacy equirectangular')},
                                'after':info, 'order':[locations[i]['en'] for i in order]}
        region['locations'] = [locations[i] for i in order]
        manifest['routes'][region['id']] = info
        outputs[MAPS/f"{region['id']}.jrt"] = data
        print(region['id'], info['connections'], 'links;', len(omitted), 'unresolved;', info['crossings'], 'crossings', flush=True)
    catalog_check(catalog)
    outputs[CONTENT/'catalog.json'] = (json.dumps(catalog, ensure_ascii=False, indent=2)+'\n').encode('utf8')
    outputs[CONTENT/'visual_source_manifest.json'] = (json.dumps(manifest, indent=2)+'\n').encode()
    # Preserve the first comparison; repeated runs remain reproducible.
    comparison = CONTENT/'route_revision_report.json'
    if comparison.exists():
        previous_report = json.loads(comparison.read_text(encoding='utf8'))
        for key in report:
            report[key]['before'] = previous_report[key]['before']
    outputs[comparison] = (json.dumps(report, ensure_ascii=False, indent=2)+'\n').encode('utf8')
    from build_journey_geography import catalog_dart
    outputs[ROOT/'apps/mobile/lib/presentation/journey/journey_catalog.g.dart'] = catalog_dart(catalog).encode('utf8')
    if args.apply:
        publish(outputs)
    else:
        preview = ROOT/'build/journey-finalization/route-preview.json'
        preview.parent.mkdir(parents=True, exist_ok=True)
        preview.write_text(json.dumps(report, ensure_ascii=False, indent=2)+'\n', encoding='utf8')
        print('Preview only; use --apply to publish validated outputs')


if __name__ == '__main__':
    main()
