"""Compile relief WebP tiles and conservative water-only decorative routes.

Build dependencies only: Pillow, NumPy, SciPy, pyshp, Shapely. No runtime API.
Requires the pinned NE2 raster and existing 1:10m Natural Earth land snapshot.
Never edits catalog, coordinate, JGM1, campaign, level or save identities.
"""
from pathlib import Path
import hashlib
import heapq
import json
import math
import struct
import zipfile

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance
from scipy.ndimage import distance_transform_edt, binary_dilation, map_coordinates
import shapefile
from shapely import contains_xy
from shapely.affinity import translate
from shapely.geometry import box, shape, Point, LineString
from shapely.ops import unary_union
from shapely.strtree import STRtree

ROOT=Path(__file__).resolve().parents[1]
BUILD=ROOT/'build/journey_refinement'
ASSETS=ROOT/'apps/mobile/assets/maps'
Image.MAX_IMAGE_PIXELS=200_000_000


def pieces(geometry):
    if geometry.geom_type=='Polygon': yield geometry
    elif hasattr(geometry,'geoms'):
        for g in geometry.geoms: yield from pieces(g)


def local_land(land,tree,bounds):
    west,south,east,north=bounds
    view=box(west,south,east,north)
    parts=[]
    for shift in (-360,0,360):
        for i in tree.query(translate(view,xoff=-shift)):
            g=translate(land[int(i)],xoff=shift)
            if g.intersects(view): parts.append(g.intersection(view))
    return unary_union(parts)


def raster_tile(source,land,bounds,width,path):
    west,south,east,north=bounds
    ratio=(east-west)*math.cos(math.radians((south+north)/2))/(north-south)
    height=max(128,min(1100,round(width/ratio)))
    # Periodic crop avoids a seam in the Pacific camera at 180 degrees.
    scale=source.width/360
    strips=[]
    for shift in (-360,0,360):
        left=max(west,-180+shift);right=min(east,180+shift)
        if right<=left: continue
        strip=source.crop((round((left-shift+180)*scale),round((90-north)*scale),round((right-shift+180)*scale),round((90-south)*scale)))
        strips.append((left,strip))
    strips.sort(key=lambda x:x[0])
    crop=Image.new('RGB',(sum(s.width for _,s in strips),strips[0][1].height))
    x=0
    for _,s in strips:crop.paste(s,(x,0));x+=s.width
    crop=crop.resize((width,height),Image.Resampling.LANCZOS)
    crop=ImageEnhance.Color(crop).enhance(1.65)
    crop=ImageEnhance.Contrast(crop).enhance(1.22)
    crop=ImageEnhance.Brightness(crop).enhance(1.08)
    # Emphasize the source's green land-cover hues without adding relief or
    # turning the source's tan deserts/steppe and white polar areas into forest.
    colors=np.array(crop,dtype=np.float32)
    green=(colors[:,:,1]>colors[:,:,0]*1.025)&(colors[:,:,1]>colors[:,:,2]*1.12)
    colors[green]*=np.array([.76,.96,.68],dtype=np.float32)
    crop=Image.fromarray(np.uint8(np.clip(colors,0,255)))
    mask=Image.new('L',(width,height));draw=ImageDraw.Draw(mask)
    def xy(coords):return [((x-west)/(east-west)*width,(north-y)/(north-south)*height) for x,y in coords]
    for polygon in pieces(land):
        draw.polygon(xy(polygon.exterior.coords),fill=255)
        for ring in polygon.interiors:draw.polygon(xy(ring.coords),fill=0)
    a=np.asarray(mask)>0
    distance=distance_transform_edt(~a,sampling=((north-south)/height,(east-west)/width*math.cos(math.radians((north+south)/2))))
    t=np.clip(1-np.exp(-distance/.38),0,1)[...,None]
    shallow=np.array([35,162,176]);deep=np.array([5,51,82])
    sea=np.uint8(shallow*(1-t)+deep*t)
    output=Image.composite(crop,Image.fromarray(sea),mask)
    output.save(path,quality=84,method=6)
    return {'width':width,'height':height,'bytes':path.stat().st_size,'rgbaBytes':width*height*4}


def find_path(water,start,end):
    height,width=water.shape
    def snap(p):
        y,x=p
        for radius in range(0,13):
            candidates=[]
            for yy in range(max(0,y-radius),min(height,y+radius+1)):
                for xx in range(max(0,x-radius),min(width,x+radius+1)):
                    if water[yy,xx]:candidates.append(((yy-y)**2+(xx-x)**2,(yy,xx)))
            if candidates:return min(candidates)[1]
        return None
    start,end=snap(start),snap(end)
    if start is None or end is None:return None
    queue=[(0,0,start)];cost={start:0};previous={}
    while queue:
        _,g,node=heapq.heappop(queue)
        if node==end:
            route=[node]
            while route[-1]!=start:route.append(previous[route[-1]])
            return route[::-1]
        if g!=cost[node]:continue
        y,x=node
        for dy,dx in ((0,1),(0,-1),(1,0),(-1,0),(1,1),(1,-1),(-1,1),(-1,-1)):
            yy,xx=y+dy,x+dx
            if not (0<=yy<height and 0<=xx<width and water[yy,xx]):continue
            if dy and dx and (not water[y,xx] or not water[yy,x]):continue
            distance=math.hypot(dy,dx);new=g+distance;next_node=(yy,xx)
            if new>=cost.get(next_node,float('inf')):continue
            cost[next_node]=new;previous[next_node]=node
            heuristic=math.hypot(end[0]-yy,end[1]-xx)
            heapq.heappush(queue,(new+heuristic,new,next_node))
    return None


def routes(land,region,path):
    # Share one source-coast compiler with route revisions, including the polar
    # transform and float32 safety check. A visual rebuild preserves catalog order.
    from reorder_journey_routes import MarineGraph, projected_land, encode_routes, crossing_count, length_km, untangle, apply_refinements
    requested=region['locations']
    region=dict(region,locations=sorted(requested,key=lambda p:p['id']))
    geometry=projected_land(region,land)
    resolution=json.loads((ROOT/'content/journey/route_order_seeds.json').read_text())['routeResolutions'].get(region['id'],600)
    graph=MarineGraph(region,geometry,resolution)
    ids={p['id']:i for i,p in enumerate(region['locations'])}
    order=[ids[p['id']] for p in requested]
    lines=[]; omitted=[]; pairs=[]; indices=[]
    for a,b in zip(order,order[1:]):
        pair=[region['locations'][a]['id'],region['locations'][b]['id']]
        line=graph.route(a,b)
        if line is None: omitted.append(pair+['No source-validated connected marine grid; narrow harbor/strait or inland endpoint'])
        else: lines.append(line); pairs.append(pair); indices.append((a,b))
    lines=untangle(graph,lines,indices)
    lines,pairs=apply_refinements(dict(region,locations=requested),geometry,lines,pairs)
    covered={tuple(p) for p in pairs}
    omitted=[p for p in omitted if tuple(p[:2]) not in covered]
    data=encode_routes(lines);path.write_bytes(data)
    return {'connections':len(lines),'omitted':omitted,'pairs':pairs,'sourceLandIntersections':0,'bytes':len(data),
            'crossings':crossing_count(lines),'lengthKm':round(length_km(region,lines),2),
            'sha256':hashlib.sha256(data).hexdigest(),'resolution':resolution,
            'projection':'northPolarAzimuthalEquidistant' if region['id']=='arctic' else 'equirectangular'}


def polar_point(x,y,south):
    radius=(90-y)/(90-south);theta=math.radians(x)
    return (.5+.5*radius*math.sin(theta),.5+.5*radius*math.cos(theta))


def polar_rings(land,south):
    rings=[]
    for polygon in pieces(land):
        for ring in [polygon.exterior,*polygon.interiors]:
            points=[];coordinates=list(ring.coords)
            for (x0,y0),(x1,y1) in zip(coordinates,coordinates[1:]):
                # A clipped latitude edge is an arc in a polar projection.
                # Densify before projecting; never replace it with a chord.
                count=max(1,math.ceil(max(abs(x1-x0),abs(y1-y0))))
                for step in range(count):
                    t=step/count;points.append(polar_point(x0+(x1-x0)*t,y0+(y1-y0)*t,south))
            points.append(points[0]);rings.append(points)
    return rings


def polar_geometry(rings,path):
    data=bytearray(b'JGM1')+struct.pack('<I',len(rings))
    for ring in rings:
        data+=struct.pack('<I',len(ring))
        for x,y in ring:data+=struct.pack('<ff',x,y)
    path.write_bytes(data)


def polar_tile(source,rings,south,width,path):
    scale=source.width/360
    crop=np.array(source.crop((0,0,source.width,math.ceil((90-south)*scale))))
    xx,yy=np.meshgrid((np.arange(width)+.5)/width*2-1,(np.arange(width)+.5)/width*2-1)
    radius=np.hypot(xx,yy);longitude=np.degrees(np.arctan2(xx,yy));latitude=90-radius*(90-south)
    sx=(longitude+180)*scale;sy=(90-latitude)*scale
    sampled=np.stack([map_coordinates(crop[:,:,i],[sy,sx],order=1,mode='nearest') for i in range(3)],axis=-1)
    image=Image.fromarray(sampled)
    image=ImageEnhance.Color(image).enhance(1.65);image=ImageEnhance.Contrast(image).enhance(1.22)
    image=ImageEnhance.Brightness(image).enhance(1.08)
    mask=Image.new('L',(width,width));draw=ImageDraw.Draw(mask)
    # Even-odd rings retain holes, matching the runtime JGM1 painter.
    coverage=np.zeros((width,width),dtype=bool)
    for ring in rings:
        ring_mask=Image.new('L',(width,width));ImageDraw.Draw(ring_mask).polygon([(x*width,y*width) for x,y in ring],fill=255)
        coverage^=np.asarray(ring_mask)>0
    distance=distance_transform_edt(~coverage,sampling=2*(90-south)/width)
    t=np.clip(1-np.exp(-distance/.38),0,1)[...,None]
    sea=np.uint8(np.array([35,162,176])*(1-t)+np.array([5,51,82])*t)
    output=Image.composite(image,Image.fromarray(sea),Image.fromarray(np.uint8(coverage)*255))
    output.save(path,quality=84,method=6)
    return {'width':width,'height':width,'bytes':path.stat().st_size,'rgbaBytes':width*width*4,'projection':'northPolarAzimuthalEquidistant'}


def main():
    catalog=json.loads((ROOT/'content/journey/catalog.json').read_text(encoding='utf8'))
    archive=BUILD/'NE2_LR_LC_SR_W_DR.zip'
    source_manifest=ROOT/'content/journey/visual_source_manifest.json'
    if not archive.exists():
        import requests
        BUILD.mkdir(parents=True,exist_ok=True)
        response=requests.get('https://naciscdn.org/naturalearth/10m/raster/NE2_LR_LC_SR_W_DR.zip',stream=True,timeout=60)
        response.raise_for_status()
        with archive.open('wb') as target:
            for chunk in response.iter_content(1024*1024):target.write(chunk)
    if source_manifest.exists():
        expected=json.loads(source_manifest.read_text())['sha256']
        if hashlib.sha256(archive.read_bytes()).hexdigest()!=expected:
            raise ValueError('Upstream relief archive changed; review before rebuilding')
    with zipfile.ZipFile(archive) as z:z.extractall(BUILD/'ne2')
    source=Image.open(next((BUILD/'ne2').glob('*.tif'))).convert('RGB')
    coastline=ROOT/'build/journey_sources/land10.zip'
    expected_land=next(s['sha256'] for s in json.loads((ROOT/'content/journey/source_manifest.json').read_text())['sources'] if s['file']=='land10.zip')
    if hashlib.sha256(coastline.read_bytes()).hexdigest()!=expected_land:raise ValueError('Source coastline changed')
    reader=shapefile.Reader(str(coastline))
    land=[shape(s.__geo_interface__) for s in reader.shapes()];tree=STRtree(land)
    manifest={'source':'Natural Earth II with Shaded Relief, Water and Drainages','version':(BUILD/'ne2/NE2_LR_LC_SR_W_DR.VERSION.txt').read_text().strip(),
              'url':'https://naciscdn.org/naturalearth/10m/raster/NE2_LR_LC_SR_W_DR.zip','sha256':hashlib.sha256(archive.read_bytes()).hexdigest(),'license':'public domain','tiles':{},'routes':{}}
    world_bounds=[-180,-85,180,85]
    world_land=local_land(land,tree,world_bounds)
    manifest['tiles']['world_relief.webp']=raster_tile(source,world_land,world_bounds,1024,ASSETS/'world_relief.webp')
    parameters=json.loads((ROOT/'content/journey/visual_parameters.json').read_text())
    polar_ids=[]
    for region in catalog['regions']:
        geometry=local_land(land,tree,region['bounds'])
        settings=parameters.get(region['id'],{})
        polar=settings.get('projection')=='northPolarAzimuthalEquidistant'
        if polar:polar_ids.append(region['id'])
        rings=polar_rings(geometry,region['bounds'][1]) if polar else None
        for lod,width in [('overview',768),('detail',1536)]:
            name=f"{region['id']}_relief_{lod}.webp"
            if polar:
                width=settings['overviewPixels' if lod=='overview' else 'detailPixels']
                manifest['tiles'][name]=polar_tile(source,rings,region['bounds'][1],width,ASSETS/name)
                simplified=geometry.simplify(.045 if lod=='overview' else .008,preserve_topology=True)
                polar_geometry(polar_rings(simplified,region['bounds'][1]),ASSETS/f"{region['id']}_polar_{lod}.jgm")
            else:manifest['tiles'][name]=raster_tile(source,geometry,region['bounds'],width,ASSETS/name)
        manifest['routes'][region['id']]=routes(geometry,region,ASSETS/f"{region['id']}.jrt")
        print(region['id'],manifest['routes'][region['id']]['connections'],flush=True)
    manifest['polarGeometry']={p.name:{'bytes':p.stat().st_size,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in ASSETS.glob('*_polar_*.jgm')}
    (ROOT/'content/journey/visual_source_manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
    scenes=json.loads((ROOT/'content/journey/harbor_scenes.json').read_text(encoding='utf8'))['scenes']
    lines=["// Generated by tools/build_journey_visuals.py.","part of 'journey_geography.dart';",'', 'const journeyHarborScenes = <String,String>{']
    lines += [f"  '{s['id']}': 'assets/art/harbor_{s['id']}.webp'," for s in scenes]
    lines += ['};',f'const journeyPolarRegionIds = <String>{{{", ".join(repr(id) for id in polar_ids)}}};']
    (ROOT/'apps/mobile/lib/presentation/journey/journey_visuals.g.dart').write_text('\n'.join(lines)+'\n')


if __name__=='__main__':main()
