import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from shapely.geometry import LineString, box

from reorder_journey_routes import (CONTENT, MarineGraph, catalog_check,
    crossing_count, decode_routes, encode_routes, project,
    projected_land, publish, untangle)
from build_journey_geography import catalog_dart


class RouteCompilerTest(unittest.TestCase):
    def test_catalog_identity_and_generated_order(self):
        catalog = json.loads((CONTENT/'catalog.json').read_text(encoding='utf8'))
        catalog_check(catalog)
        for region in catalog['regions']:
            region['locations'].reverse()
        catalog_check(catalog)
        dart = catalog_dart(catalog)
        for region in catalog['regions']:
            for index, port in enumerate(region['locations'], 1):
                self.assertIn(f'id: "{port["id"]}", regionId: "{region["id"]}", displayOrder: {index}', dart)
        altered = copy.deepcopy(catalog)
        altered['regions'][0]['locations'][0]['lon'] += .01
        with self.assertRaises(AssertionError): catalog_check(altered)
        altered = copy.deepcopy(catalog)
        altered['levelBindings'].clear()
        with self.assertRaises(AssertionError): catalog_check(altered)

    def test_float32_roundtrip_and_invalid_input(self):
        line = LineString([(.1,.2),(.3,.4)])
        decoded = decode_routes(encode_routes([line]))
        self.assertAlmostEqual(decoded[0].coords[0][0], .1, places=7)
        self.assertEqual(decode_routes(encode_routes([])), [])
        with self.assertRaises(ValueError): decode_routes(encode_routes([line])+b'x')
        with self.assertRaises(ValueError): decode_routes(encode_routes([LineString([(-1,0),(1,1)])]))

    def test_date_line_and_polar_transform(self):
        pacific = {'id':'pacific','bounds':[130,-30,245,61]}
        self.assertAlmostEqual(project(pacific, -179, 0)[0]-project(pacific, 179, 0)[0],2/115)
        arctic = {'id':'arctic','bounds':[-180,66,180,84]}
        self.assertEqual(project(arctic, 0, 90),(.5,.5))
        geometry = projected_land(arctic,box(-40,70,40,80))
        self.assertTrue(geometry.is_valid)
        self.assertGreater(len(geometry.exterior.coords),100)

    def test_marine_path_avoids_source_land(self):
        region={'id':'test','bounds':[0,0,1,1], 'locations':[
            {'id':'a','lon':.1,'lat':.5}, {'id':'b','lon':.9,'lat':.5}]}
        land=box(.4,.2,.6,.8)
        graph=MarineGraph(region,land,resolution=64)
        line=graph.route(0,1)
        self.assertIsNotNone(line)
        self.assertFalse(decode_routes(encode_routes([line]))[0].intersects(land))
        self.assertGreater(line.length,.8)

    def test_unresolved_inland_endpoint_is_not_fabricated(self):
        region={'id':'test','bounds':[0,0,1,1], 'locations':[
            {'id':'a','lon':.5,'lat':.5}, {'id':'b','lon':.9,'lat':.5}]}
        graph=MarineGraph(region,box(.15,.15,.85,.85),resolution=100)
        self.assertIsNone(graph.route(0,1))

    def test_shared_endpoint_is_not_a_route_crossing(self):
        first=LineString([(0,0),(1,1)])
        shared=LineString([(1,1),(1,0)])
        crossing=LineString([(0,1),(1,0)])
        self.assertEqual(crossing_count([first,shared]),0)
        self.assertEqual(crossing_count([first,crossing]),1)

    def test_crossing_is_resolved_without_losing_a_connection(self):
        region={'id':'test','bounds':[0,0,1,1],'locations':[
            {'id':'a','lon':.1,'lat':.1},{'id':'b','lon':.9,'lat':.9},
            {'id':'c','lon':.1,'lat':.9},{'id':'d','lon':.9,'lat':.1}]}
        graph=MarineGraph(region,box(2,2,3,3),resolution=64)
        lines=[graph.route(0,1),graph.route(2,3)]
        self.assertEqual(crossing_count(lines),1)
        result=untangle(graph,lines,[(0,1),(2,3)])
        self.assertEqual(len(result),2)
        self.assertEqual(crossing_count(result),0)

    def test_publish_rolls_back_after_replace_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            a=Path(directory)/'a'; b=Path(directory)/'b'
            a.write_bytes(b'original'); b.write_bytes(b'original-b')
            original=Path.replace; calls=[]
            def replace(path,target):
                calls.append(target)
                if len(calls)==2: raise OSError('simulated disk failure')
                return original(path,target)
            with patch.object(Path,'replace',replace):
                with self.assertRaises(OSError): publish({a:b'new',b:b'new-b'})
            self.assertEqual(a.read_bytes(),b'original')
            self.assertEqual(b.read_bytes(),b'original-b')


if __name__=='__main__': unittest.main()
