import copy
import json
import unittest
from unittest.mock import patch
from shapely.geometry import LineString, box
from shapely.ops import unary_union
import reorder_journey_routes as compiler
from complete_journey_routes import navmesh_solution


class RefinementTest(unittest.TestCase):
    def test_exact_water_mesh_keeps_narrow_strait(self):
        region={'id':'test','bounds':[0,0,1,1]}
        coast=unary_union([box(.4,0,.6,.499),box(.4,.501,.6,1)])
        a={'lon':.2,'lat':.5};b={'lon':.8,'lat':.5}
        line,info=navmesh_solution(region,coast,a,b,[])
        self.assertIsNotNone(line)
        self.assertFalse(line.intersects(coast))
        self.assertEqual(info['maximumOffshoreGapKm'],0)
        self.assertLess(line.length,1)

    def test_mesh_rejects_deep_inland_endpoint(self):
        line,_=navmesh_solution({'id':'test','bounds':[0,0,10,10]},box(.1,.1,.6,.9),{'lon':3,'lat':5},{'lon':8,'lat':5},[])
        self.assertIsNone(line)

    def test_replay_rejects_changed_source_order_land_and_crossing(self):
        region={'id':'test','locations':[{'id':'a'},{'id':'b'},{'id':'c'}]}
        expected=next(s['sha256'] for s in json.loads((compiler.CONTENT/'source_manifest.json').read_text())['sources'] if s['file']=='land10.zip')
        data={'sourceSha256':expected,'regions':{'test':[{'pair':['a','b'],'points':[[.1,.2],[.9,.2]]}]}}
        original=LineString([(.2,.5),(.8,.5)])
        with patch.object(compiler.json,'loads',side_effect=[data,{'sources':[{'file':'land10.zip','sha256':expected}]}]):
            lines,pairs=compiler.apply_refinements(region,box(0,.8,1,1),[original],[['b','c']])
        self.assertEqual(pairs,[['a','b'],['b','c']]);self.assertEqual(compiler.encode_routes([lines[1]]),compiler.encode_routes([original]))
        for change,land in [('source',box(0,.8,1,1)),('order',box(0,.8,1,1)),('land',box(.4,0,.6,.3))]:
            bad=copy.deepcopy(data)
            if change=='source':bad['sourceSha256']='invalid'
            if change=='order':bad['regions']['test'][0]['pair']=['b','a']
            with patch.object(compiler.json,'loads',side_effect=[bad,{'sources':[{'file':'land10.zip','sha256':expected}]}]):
                with self.assertRaises(ValueError):compiler.apply_refinements(region,land,[],[])
        with patch.object(compiler.json,'loads',side_effect=[data,{'sources':[{'file':'land10.zip','sha256':expected}]}]):
            with self.assertRaisesRegex(ValueError,'crossing'):
                compiler.apply_refinements(region,box(0,.8,1,1),[LineString([(.5,.1),(.5,.4)])],[['b','c']])


if __name__=='__main__':unittest.main()
