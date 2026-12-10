"""Refine only missing Journey links; preserve every accepted baseline line.

Offline source-coast validation, local grids and immutable chapter order.
No new relief or runtime network service. Default previews; --apply publishes.
"""
import argparse
import hashlib
import json
import heapq
import math

import shapefile
from shapely.affinity import affine_transform
from shapely.geometry import LineString, Point, box, shape
from shapely.strtree import STRtree
from shapely import constrained_delaunay_triangles
from shapely.ops import nearest_points

from build_journey_visuals import local_land
from reorder_journey_routes import (ROOT, CONTENT, MAPS, MarineGraph, catalog_check,
    crossing_count, decode_routes, encode_routes, length_km, project, projected_land, publish)


def tighten_water_path(line,coast,existing):
    """Remove triangle-center zigzags only when the chord remains clear water."""
    points=list(line.coords);chosen=[points[0]];i=0
    while i<len(points)-1:
        for j in range(len(points)-1,i,-1):
            chord=decode_routes(encode_routes([LineString([points[i],points[j]])]))[0]
            if not chord.intersects(coast) and not any(chord.crosses(other) for other in existing):
                chosen.append(points[j]);i=j;break
        else:raise ValueError('Validated water path lost its adjacent segment')
    return LineString(chosen)


def navmesh_solution(region,geometry,a,b,existing):
    """Exact source-water triangles retain narrow passages lost by raster grids."""
    pa=Point(project(region,a['lon'],a['lat']));pb=Point(project(region,b['lon'],b['lat']))
    coast=geometry
    if region['id']=='arctic':coast=coast.union(box(0,0,1,1).difference(Point(.5,.5).buffer(.5,quad_segs=256)))
    for avoid in [False,True]:
        dry=coast.buffer(1e-6)
        if avoid:
            for line in existing:
                barrier=line.buffer(2e-6)
                for p in [pa,pb]:barrier=barrier.difference(p.buffer(.0002))
                dry=dry.union(barrier)
        water=box(0,0,1,1).difference(dry)
        parts=[water] if water.geom_type=='Polygon' else list(water.geoms)
        choices=[]
        for part in parts:
            if part.geom_type!='Polygon' or part.area<1e-10:continue
            start=nearest_points(part,pa)[0];end=nearest_points(part,pb)[0]
            gaps=[length_km(region,[LineString([p,q])]) for p,q in [(pa,start),(pb,end)]]
            if max(gaps)<=3:choices.append((sum(gaps),part,start,end,gaps))
        if not choices:return None,None
        _,water,start,end,gaps=min(choices,key=lambda x:x[0])
        triangles=list(constrained_delaunay_triangles(water).geoms)
        if not triangles:continue
        index=STRtree(triangles)
        def node(point):
            return next((int(i) for i in index.query(point) if triangles[int(i)].covers(point)),int(index.nearest(point)))
        source,target=node(start),node(end)
        centers=[(t.centroid.x,t.centroid.y) for t in triangles]
        edges={};adj=[[] for _ in triangles]
        for i,triangle in enumerate(triangles):
            coords=list(triangle.exterior.coords)[:3]
            for x,y in zip(coords,coords[1:]+coords[:1]):
                key=tuple(sorted((x,y)))
                previous=edges.pop(key,None)
                if previous is None:edges[key]=i;continue
                middle=((x[0]+y[0])/2,(x[1]+y[1])/2)
                cost=math.dist(centers[i],middle)+math.dist(centers[previous],middle)
                adj[i].append((previous,cost,middle));adj[previous].append((i,cost,middle))
        queue=[(0,source)];costs={source:0};previous={}
        while queue:
            cost,current=heapq.heappop(queue)
            if current==target:break
            if cost!=costs[current]:continue
            for other,distance,middle in adj[current]:
                total=cost+distance
                if total>=costs.get(other,float('inf')):continue
                costs[other]=total;previous[other]=(current,middle);heapq.heappush(queue,(total,other))
        if target not in costs:continue
        points=[(end.x,end.y),centers[target]];current=target
        while current!=source:
            current,middle=previous[current];points.extend([middle,centers[current]])
        points.append((start.x,start.y));line=LineString(points[::-1])
        simplified=line.simplify(1e-6)
        if not simplified.intersects(coast):line=simplified
        line=decode_routes(encode_routes([line]))[0]
        if not line.intersects(coast):
            try:line=tighten_water_path(line,coast,existing)
            except ValueError:pass  # Retry with water barriers if no clear chord exists.
        if not line.intersects(coast) and not any(line.crosses(other) for other in existing):
            return line,{'method':'source-water constrained Delaunay mesh','triangles':len(triangles),'maximumOffshoreGapKm':max(gaps)}
    return None,None


def local_solution(region,geometry,a,b,existing):
    pa=project(region,a['lon'],a['lat']);pb=project(region,b['lon'],b['lat'])
    aspect=1 if region['id']=='arctic' else (region['bounds'][2]-region['bounds'][0])*math.cos(math.radians((region['bounds'][1]+region['bounds'][3])/2))/(region['bounds'][3]-region['bounds'][1])
    if region['id']=='arctic':geometry=geometry.union(box(0,0,1,1).difference(Point(.5,.5).buffer(.5,quad_segs=256)))
    span=max(abs(pa[0]-pb[0]),abs(pa[1]-pb[1]))
    for growth in [.15,.5]:
        margin=max(.015,span*growth)
        west=max(0,min(pa[0],pb[0])-margin);east=min(1,max(pa[0],pb[0])+margin)
        top=max(0,min(pa[1],pb[1])-margin);bottom=min(1,max(pa[1],pb[1])+margin)
        width=east-west;height=bottom-top
        if width<=0 or height<=0:continue
        local_aspect=aspect*width/height
        forward=[1/width,0,0,1/height,-west/width,-top/height]
        inverse=[width,0,0,height,west,top]
        land=affine_transform(geometry.intersection(box(west,top,east,bottom)),forward)
        locations=[{'id':p['id'],'lon':(xy[0]-west)/width*local_aspect,'lat':1-(xy[1]-top)/height} for p,xy in [(a,pa),(b,pb)]]
        local={'id':'local','bounds':[0,0,local_aspect,1],'locations':locations}
        for resolution in [384,768,1280]:
            graph=MarineGraph(local,land,resolution)
            line=graph.route(0,1)
            if line is None:continue
            candidate=decode_routes(encode_routes([affine_transform(line,inverse)]))[0]
            crossed=[other for other in existing if candidate.crosses(other)]
            if crossed:
                obstacles=[affine_transform(other,forward) for other in crossed]
                line=graph.avoiding(0,1,obstacles)
                if line is None:continue
                candidate=decode_routes(encode_routes([affine_transform(line,inverse)]))[0]
            if not candidate.intersects(geometry) and not any(candidate.crosses(other) for other in existing):
                return candidate,{'localBounds':[west,top,east,bottom],'resolution':resolution}
    return None,None


def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--apply',action='store_true');args=parser.parse_args()
    catalog=json.loads((CONTENT/'catalog.json').read_text(encoding='utf8'));catalog_check(catalog)
    manifest=json.loads((CONTENT/'visual_source_manifest.json').read_text())
    source=ROOT/'build/journey_sources/land10.zip'
    digest=next(s['sha256'] for s in json.loads((CONTENT/'source_manifest.json').read_text())['sources'] if s['file']=='land10.zip')
    if hashlib.sha256(source.read_bytes()).hexdigest()!=digest:raise ValueError('Source coastline changed')
    reader=shapefile.Reader(str(source));land=[shape(s.__geo_interface__) for s in reader.shapes()];tree=STRtree(land)
    refinements_path=CONTENT/'route_refinements.json'
    refinements=json.loads(refinements_path.read_text()) if refinements_path.exists() else {'source':'Natural Earth 1:10m land 5.1.1','sourceSha256':digest,'regions':{}}
    baseline=refinements.setdefault('baselineConnections',{key:info['connections'] for key,info in manifest['routes'].items()})
    report={};outputs={}
    for region in catalog['regions']:
        key=region['id'];info=manifest['routes'][key]
        lines=decode_routes((MAPS/f'{key}.jrt').read_bytes());pairs=info['pairs']
        original={tuple(pair):encode_routes([line]) for pair,line in zip(pairs,lines)}
        by_pair={tuple(pair):line for pair,line in zip(pairs,lines)}
        geometry=projected_land(region,local_land(land,tree,region['bounds']))
        ports={p['id']:p for p in region['locations']};added=[]
        for a,b,*_ in info['omitted']:
            print('Local source-coast refinement',key,a,b,flush=True)
            line,settings=navmesh_solution(region,geometry,ports[a],ports[b],list(by_pair.values()))
            if line is None:line,settings=local_solution(region,geometry,ports[a],ports[b],list(by_pair.values()))
            if line is None:continue
            by_pair[(a,b)]=line;added.append([a,b])
            refinements['regions'].setdefault(key,[]).append({'pair':[a,b],'points':list(line.coords),**settings})
        ordered=[(a['id'],b['id']) for a,b in zip(region['locations'],region['locations'][1:])]
        successful=[p for p in ordered if p in by_pair];lines=[by_pair[p] for p in successful]
        assert crossing_count(lines)==0
        assert all(not line.intersects(geometry) for line in lines)
        assert all(encode_routes([by_pair[p]])==data for p,data in original.items()),'Existing route altered'
        data=encode_routes(lines)
        info.update(connections=len(lines),pairs=[list(p) for p in successful],
                    omitted=[list(p)+['No source-validated local marine path; finer shoreline/river data required'] for p in ordered if p not in by_pair],
                    bytes=len(data),crossings=0,lengthKm=round(length_km(region,lines),2),sha256=hashlib.sha256(data).hexdigest())
        report[key]={'before':baseline[key],'after':len(lines),'added':[item['pair'] for item in refinements['regions'].get(key,[])],'remaining':info['omitted'],'baselineLinesUnchanged':True}
        outputs[MAPS/f'{key}.jrt']=data
        print(key,len(original),'->',len(lines),'links;',len(info['omitted']),'unresolved',flush=True)
    catalog_check(catalog)
    outputs[CONTENT/'visual_source_manifest.json']=(json.dumps(manifest,indent=2)+'\n').encode()
    outputs[refinements_path]=(json.dumps(refinements,indent=2)+'\n').encode()
    outputs[CONTENT/'route_completion_report.json']=(json.dumps(report,indent=2)+'\n').encode()
    path=ROOT/'build/journey-ux/route-preview.json';path.parent.mkdir(parents=True,exist_ok=True);path.write_text(json.dumps(report,indent=2)+'\n')
    if args.apply:publish(outputs)


if __name__=='__main__':main()
