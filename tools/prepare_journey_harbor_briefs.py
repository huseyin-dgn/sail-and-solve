"""Prepare exact outstanding scene inventory; never mark a brief as artwork."""
import json
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]


def main():
    content=ROOT/'content/journey'
    catalog=json.loads((content/'catalog.json').read_text(encoding='utf8'))
    scenes=json.loads((content/'harbor_scene_provenance.json').read_text(encoding='utf8'))['scenes']
    complete={s['id'] for s in scenes if (ROOT/'apps/mobile'/s['asset']).exists()}
    pending=[]
    for region in catalog['regions']:
        for number,port in enumerate(region['locations'],1):
            if port['id'] in complete: continue
            latitude=port['lat']
            if abs(latitude)>65:
                terrain='Cold high-latitude maritime landscape, sparse northern settlement, low tundra or rocky coast; snow and sea ice only where seasonally appropriate. No tropical vegetation.'
            elif region['id'] in ['turkey','aegean','mediterranean']:
                terrain='Mediterranean or adjacent regional coast, local stone or pale plaster waterfront architecture, modest harbor buildings, blue water and regionally appropriate hills; do not transplant Istanbul, Santorini or Bodrum landmarks.'
            elif abs(latitude)<24:
                terrain='Low-latitude maritime light, locally appropriate coastal vegetation and working waterfront; distinguish urban mainland ports, low coral atolls and high volcanic islands using the actual location. No generic resort substitution.'
            else:
                terrain='Temperate working waterfront, architecture and vegetation appropriate to the named country and this latitude. Preserve the actual bay, estuary, headland or open coastline; no unrelated famous skyline.'
            name=port['en'].lower()
            activity=('Working offshore terminal, cargo or tanker infrastructure; do not invent an old-town marina.'
                      if any(word in name for word in ['terminal','lng','oil','lpg'])
                      else 'Recognizable local harbor with modest local vessels and waterfront activity appropriate to this exact port; do not invent container cranes at a small fishing harbor.')
            brief=(f"Original scene of {port['en']}, {port['country']}, near WPI harbor anchor "
                   f"{port['lat']:.6f}, {port['lon']:.6f} ({port['sourceId']}); region: {region['en']}. "
                   f"{terrain} {activity} Use the source coast near this anchor as a geographical reference, "
                   "and verify local landmark placement from a trustworthy location reference before adding named monuments. "
                   "One coherent wide harbor view, identifying shoreline features in the left two thirds and water in the lower third. "
                   "Match existing Sail & Solve colorful polished hand-painted harbor art: warm sunlight, clear blue sky, "
                   "luminous turquoise/deep blue water, detailed but readable at card scale. Full bleed 2:1, "
                   "final 480x240 WebP quality 82. No UI, text, numbers, map, frame or watermark. "
                   "Generate a new scene; never reuse, recolor, crop or rename another port's image.")
            pending.append({'id':port['id'],'regionId':region['id'],'displayOrder':number,
                            'tr':port['tr'],'en':port['en'],'country':port['country'],
                            'latitude':latitude,'longitude':port['lon'],
                            'targetAsset':f"assets/art/harbor_{port['id']}.webp",
                            'status':'not_generated','referenceReviewRequired':True,'prompt':brief})
    output={'existingVerifiedScenes':len(complete),'missingScenes':len(pending),
            'note':'Briefs are not completed images. Generate independently, inspect, optimize and register both manifests and Dart mapping before use.',
            'groups':{r['id']:[p['id'] for p in pending if p['regionId']==r['id']] for r in catalog['regions']},
            'scenes':pending}
    (content/'missing_harbor_briefs.json').write_text(json.dumps(output,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print(f"{len(complete)} scenes available; {len(pending)} exact pending location briefs")


if __name__=='__main__': main()
