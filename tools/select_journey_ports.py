"""One-time editorial selection. Review catalog.json before compiling assets.

Coordinates are copied verbatim (rounded to 6 decimals) from the WPI snapshot,
never inferred from names or generated as screen coordinates. The greedy spread
only selects source records; it never moves their geographic positions.
"""
from pathlib import Path
import json
import hashlib
import math
import shapefile
from shapely.geometry import shape, Point
from shapely.strtree import STRtree

ROOT = Path(__file__).resolve().parents[1]
snapshot = ROOT / 'build/journey_sources/ports.json'
ports = json.loads(snapshot.read_text(encoding='utf8'))
marine = shapefile.Reader(str(next((ROOT/'build/journey_sources/marine10').glob('*.shp'))))
water = [shape(s.__geo_interface__) for s in marine.shapes()]
water_index = STRtree(water)
# WPI includes river ports and Great Lakes. They are genuine ports but do not
# belong in these coastal scopes. Keep only records near mapped marine water.
coastal = set()
for p in ports:
    point = Point(p['lon'], p['lat'])
    if any(water[int(i)].distance(point) <= .35 for i in water_index.query(point.buffer(.35))):
        coastal.add(p['wpinumber'])
previous_file = ROOT/'content/journey/catalog.json'
previous = json.loads(previous_file.read_text(encoding='utf8')) if previous_file.exists() else {'regions':[]}
previous_labels = {r['id']: r.get('mapLabels',[]) for r in previous['regions']}

# IDs, localized titles, targets, geographic scope, initial camera.
regions = [
 ('turkey','Türkiye Kıyılarında','Along the Turkish Coast',20,'Türkiye: Marmara, Karadeniz, Ege ve Akdeniz kıyıları.','Turkey: Marmara, Black Sea, Aegean and Mediterranean coasts.',[25,35,43,43]),
 ('aegean','Ege’nin Mavi Ufukları','Blue Horizons of the Aegean',15,'Yunanistan’ın Ege kıyıları ve adaları; Türkiye hariç.','Greek Aegean coast and islands; excludes Turkey.',[22,34,30,42]),
 ('mediterranean','Akdeniz Limanlarında','Mediterranean Harbors',22,'Batı ve orta Akdeniz, Adriyatik ve Kuzey Afrika; Türkiye ve Ege hariç.','Western and central Mediterranean, Adriatic and North Africa; excludes Turkey and Aegean.',[-6,29,36,46]),
 ('northern_europe','Kuzey Avrupa Denizleri','Seas of Northern Europe',18,'Kuzey Denizi, Britanya, İrlanda ve Norveç; Baltık ve Arktik hariç.','North Sea, Britain, Ireland and Norway; excludes Baltic and Arctic.',[-12,48,15,66]),
 ('africa','Afrika’nın Sahil Rotaları','African Coastal Routes',20,'Sahra altı Afrika’nın Atlas ve Hint Okyanusu kıyıları; Akdeniz ve okyanus adaları hariç.','Sub-Saharan Atlantic and Indian Ocean coasts; excludes Mediterranean and ocean islands.',[-19,-36,52,17]),
 ('middle_east','Orta Doğu’nun Deniz Kapıları','Maritime Gateways of the Middle East',16,'Arap Yarımadası, Kızıldeniz’in Asya kıyısı ve Basra Körfezi.','Arabian Peninsula, Asian Red Sea coast and Persian Gulf.',[32,11,61,32]),
 ('indian','Hint Okyanusunun Derinliklerinde','Into the Indian Ocean',20,'Güney Asya ve Hint Okyanusu adaları; Afrika anakarası ve Arap Yarımadası hariç.','South Asia and Indian Ocean islands; excludes mainland Africa and Arabian Peninsula.',[45,-24,97,26]),
 ('southeast_asia','Güneydoğu Asya Boğazları','Straits of Southeast Asia',20,'Malakka, Endonezya, Filipinler ve Çinhindi kıyıları.','Malacca, Indonesia, Philippines and Indochina coasts.',[92,-12,142,24]),
 ('east_asia','Doğu Asya’nın Uzak Limanları','Distant Ports of East Asia',20,'Çin, Kore, Japonya ve Tayvan kıyıları.','China, Korea, Japan and Taiwan coasts.',[105,18,147,47]),
 ('oceania','Okyanusya Adaları Arasında','Among the Islands of Oceania',18,'Avustralya, Yeni Zelanda, Papua Yeni Gine ve Melanezya.','Australia, New Zealand, Papua New Guinea and Melanesia.',[110,-49,181,1]),
 ('pacific','Pasifik Limanlarında','Pacific Harbors',18,'Polinezya, Mikronezya ve Kuzey Amerika’nın Pasifik kıyıları; Melanezya ve And kıyıları hariç.','Polynesia, Micronesia and Pacific North America; excludes Melanesia and Andean coasts.',[130,-30,245,61]),
 ('atlantic','Atlas Okyanusu Yolculuğu','Atlantic Ocean Voyage',18,'Atlas Okyanusu adaları, Azorlar, Madeira, Kanarya ve Yeşil Burun; Karayipler hariç.','Atlantic islands, Azores, Madeira, Canaries and Cabo Verde; excludes Caribbean.',[-66,-18,-12,51]),
 ('baltic','Baltık Denizinin İzinde','In the Wake of the Baltic',16,'Baltık Denizi kıyıları; Kuzey Denizi ve Arktik hariç.','Baltic Sea coasts; excludes North Sea and Arctic.',[9,53,31,66]),
 ('caribbean','Karayiplerin Turkuaz Sularında','Turquoise Waters of the Caribbean',18,'Karayip adaları, Bahamalar ve Belize; kıta Atlas kıyıları hariç.','Caribbean islands, Bahamas and Belize; excludes mainland Atlantic coasts.',[-90,10,-59,28]),
 ('north_america','Kuzey Amerika’nın Doğu Rıhtımları','Eastern Wharves of North America',20,'ABD ve Kanada’nın doğu kıyıları; Karayipler, Büyük Göller ve Arktik hariç.','Eastern US and Canadian coasts; excludes Caribbean, Great Lakes and Arctic.',[-83,24,-51,61]),
 ('south_atlantic','Güney Amerika’nın Atlas Kıyıları','South America’s Atlantic Coast',18,'Brezilya, Uruguay, Arjantin ve Guyanalar; Karayip ve Pasifik hariç.','Brazil, Uruguay, Argentina and the Guianas; excludes Caribbean and Pacific.',[-69,-56,-33,8]),
 ('andes','And Dağlarından Pasifik’e','From the Andes to the Pacific',20,'Şili, Peru, Ekvador ve Kolombiya’nın Pasifik kıyıları.','Pacific Chile, Peru, Ecuador and Colombia.',[-82,-56,-66,8]),
 ('arctic','Kuzey Kutbunun Buzlu Geçitleri','Icy Passages of the Arctic',15,'Kuzey Kutup Dairesi’nin kuzeyindeki gerçek limanlar.','Real ports north of the Arctic Circle.',[-180,66,180,84]),
]

def qualifies(id, p):
    c, x, y = p['wpi_cc'], p['lon'], p['lat']
    if c is None: return False
    baltic = (c in ['Estonia','Latvia','Lithuania','Poland','Finland'] or
              c == 'Sweden' and x > 13 or c == 'Germany' and x > 10 or
              c == 'Denmark' and x > 12 or c == 'Russia' and 19 < x < 31 and y < 66)
    return {
      'turkey': c == 'Turkey',
      'aegean': c == 'Greece' and x > 23 and y > 35,
      'mediterranean': c in ['Italy','Malta','Croatia','Slovenia','Montenegro','Albania','Algeria','Tunisia','Libya','Monaco'] or c == 'Spain' and x > -5 and y < 42 or c == 'France' and y < 44 and x > 2 or c == 'Egypt' and y > 30,
      'northern_europe': c in ['United Kingdom','Ireland','Netherlands','Belgium'] or c in ['Norway','Germany','Denmark'] and not baltic and y < 66,
      'africa': c in ['Senegal','The Gambia','Guinea','Guinea-Bissau','Sierra Leone','Liberia',"Cote D'Ivoire",'Ghana','Togo','Benin','Nigeria','Cameroon','Gabon','Angola','Namibia','South Africa','Mozambique','Tanzania','Kenya','Somalia'],
      'middle_east': c in ['Saudi Arabia','Jordan','Yemen','Oman','United Arab Emirates','Qatar','Bahrain','Kuwait','Iraq','Iran'],
      'indian': c in ['India','Pakistan','Bangladesh','Sri Lanka','Maldives','Seychelles','Mauritius','Reunion','Madagascar','Comoros','British Indian Ocean Territory'],
      'southeast_asia': c in ['Singapore','Malaysia','Indonesia','Thailand','Vietnam','Cambodia','Burma','Brunei','Philippines','Timor-Leste'],
      'east_asia': c in ['China','Hong Kong','Macau','Taiwan','Japan','North Korea','South Korea'],
      'oceania': c in ['Australia','New Zealand','Papua New Guinea','Solomon Islands','Vanuatu','New Caledonia'],
      'pacific': c in ['Samoa','American Samoa','Tonga','Tuvalu','Kiribati','Cook Islands','French Polynesia','Niue','Federated States of Micronesia','Marshall Islands','Guam','Northern Mariana Islands','Midway Islands','Wake Island','Palau','Nauru'] or c in ['United States','Canada'] and x < -115 and y < 61,
      'atlantic': c in ['Cabo Verde','Bermuda','Saint Pierre and Miquelon','Saint Helena, Ascension, and Tristan da Cunha'] or c in ['Portugal','Spain'] and x < -13,
      'baltic': baltic and y < 66,
      'caribbean': c in ['Cuba','Jamaica','Haiti','Dominican Republic','Puerto Rico','The Bahamas','Belize','Aruba','Curacao','Sint Maarten','Dominica','Saint Lucia','Barbados','Grenada','Trinidad and Tobago','Antigua and Barbuda','Guadeloupe','Martinique','Cayman Islands','British Virgin Islands','U.S. Virgin Islands','Saint Kitts and Nevis','Turks and Caicos Islands','Caribbean Netherlands','Saint Vincent and the Grenadines (Windward Islands)'],
      'north_america': c in ['United States','Canada'] and x > -82 and y < 61 and ('Great Lakes' not in (p['regionname'] or '')) and not (y > 42 and x < -71),
      'south_atlantic': c in ['Brazil','Uruguay','Argentina','Guyana','Suriname','French Guiana'],
      'andes': c in ['Chile','Peru','Ecuador'] or c == 'Colombia' and x < -77,
      'arctic': y >= 66.563,
    }[id]

preferred = {
 'turkey': ['Istanbul','Canakkale','Izmir','Kusadasi','Bodrum','Marmaris','Fethiye','Antalya','Alanya','Mersin','Iskenderun','Sinop','Samsun','Trabzon','Rize','Zonguldak','Bandirma','Gemlik','Tekirdag','Ayvalik'],
 'aegean': ['Piraievs','Thessaloniki','Kavala','Alexandroupoli','Mitilini','Khios','Samos','Pithagorion','Limin Kos','Kalimnos','Lakki','Mikonos','Limin Sirou','Nisos Naxos','Rodhos'],
 'mediterranean': ['Barcelona','Marseille','Genova','Napoli','Venezia','Split','Dubrovnik','Valletta','Tunis','Algiers','Alexandria'],
 'northern_europe': ['London','Rotterdam','Antwerpen','Hamburg','Bergen','Oslo','Dublin'],
 'indian': ['Mumbai','Colombo','Male','Port Louis'],
 'east_asia': ['Shanghai','Hong Kong','Busan','Yokohama','Kobe'],
 'pacific': ['Honolulu','Papeete','Apia','Nuku Alofa','San Francisco','Vancouver'],
}
turkish = dict(zip(preferred['turkey'], ['İstanbul Boğazı','Çanakkale Boğazı','İzmir Körfezi','Kuşadası','Bodrum','Marmaris','Fethiye','Antalya Körfezi','Alanya','Mersin Limanı','İskenderun Körfezi','Sinop','Samsun','Trabzon','Rize','Zonguldak','Bandırma','Gemlik Körfezi','Tekirdağ','Ayvalık Adaları']))
result, used = [], set()
for id,tr,en,count,scope_tr,scope_en,bounds in regions:
    west,south,east,north = bounds
    def inside(p):
        x=p['lon']
        while x < west: x += 360
        return west <= x <= east and south <= p['lat'] <= north
    candidates = sorted([p for p in ports if p['wpinumber'] not in used and p['wpinumber'] in coastal and qualifies(id,p) and inside(p)],key=lambda p:p['wpinumber'])
    selected=[]
    for name in preferred.get(id,[]):
        found=next((p for p in candidates if p['main_port_name'].casefold()==name.casefold()),None)
        if found and found not in selected: selected.append(found)
    # Spread coastal stops across the explicitly bounded scope. Source coordinates
    # remain exact; the resulting records are checked in for editorial review.
    while len(selected)<count:
        pool=[p for p in candidates if p not in selected]
        if not pool: raise ValueError(f'{id}: only {len(selected)} available')
        def distance(p):
            return min(((p['lon']-q['lon']+180)%360-180)**2*math.cos(math.radians(p['lat']))**2+(p['lat']-q['lat'])**2 for q in selected) if selected else 1
        selected.append(max(pool,key=distance))
    locations=[]
    for p in selected:
        wpi=str(int(p['wpinumber'])); used.add(p['wpinumber'])
        locations.append(dict(id='wpi-'+wpi,sourceId='NGA-WPI:'+wpi,country=p['wpi_cc'],tr=turkish.get(p['main_port_name'],p['main_port_name']),en=p['main_port_name'],lat=round(p['lat'],6),lon=round(p['lon'],6)))
    result.append(dict(id=id,tr=tr,en=en,count=count,scopeTr=scope_tr,scopeEn=scope_en,bounds=bounds,coverAvailable=True,locations=locations,mapLabels=previous_labels.get(id,[])))

# Freeze current content-to-location bindings explicitly, independent of future
# list order. Existing campaign/level/version IDs are never modified.
manifest=json.loads((ROOT/'apps/mobile/lib/development/physical_production_manifest.g.dart').read_text().split("r'''")[1].split("'''")[0])
bindings={}
def bind(levels, region, start=0):
    locations=next(r['locations'] for r in result if r['id']==region)
    for row,p in zip(levels,locations[start:]): bindings[row['id'] if isinstance(row,dict) else row]=p['id']
bind(manifest['base']+manifest['extension'][:6],'turkey')
bind(manifest['extension'][6:13],'aegean')
bind(manifest['extension'][13:20],'mediterranean')
bind(manifest['extension'][20:],'northern_europe')
bind(['dense-simple','dense-medium','development-future-move','development-consequence','development-linked-cargo','development-cargo-balance','development-transformation','development-transformation-combined'],'turkey')
content=ROOT/'content/journey'; content.mkdir(parents=True,exist_ok=True)
(content/'catalog.json').write_text(json.dumps(dict(schema=1,coordinateSource='NGA World Port Index via US DOE NETL mirror',coordinateSnapshotSha256=hashlib.sha256(snapshot.read_bytes()).hexdigest(),regions=result,levelBindings=bindings),ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print([(r['id'],len(r['locations'])) for r in result])

