"""Regenerate the temporary, original nautical icon. Requires Pillow for tooling only.

This geometric placeholder is not the final professional game logo.
Run from any directory; no app identifiers or external assets are involved.
"""
import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
image = Image.new('RGB', (1024, 1024), '#32B9DB')
draw = ImageDraw.Draw(image)
draw.ellipse((176, 176, 848, 848), fill='#83D9ED')
draw.ellipse((680, 276, 768, 364), fill='#FFCC48')
draw.line((488, 288, 488, 650), fill='#23445A', width=24)
draw.polygon([(458, 304), (458, 596), (272, 596)], fill='#FFF4D8')
draw.polygon([(520, 374), (520, 596), (708, 596)], fill='#FFF4D8')
draw.polygon([(272, 636), (744, 636), (664, 728), (352, 728)], fill='#23445A')
draw.polygon([(300, 652), (716, 652), (690, 682), (326, 682)], fill='#FF805D')
draw.arc((300, 712, 440, 788), 10, 170, fill='#FFF4D8', width=16)
draw.arc((440, 712, 580, 788), 10, 170, fill='#FFF4D8', width=16)
draw.arc((580, 712, 720, 788), 10, 170, fill='#FFF4D8', width=16)

def save(relative, size):
    target = ROOT / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.Resampling.LANCZOS).save(target)

for density, size in {'mdpi':48, 'hdpi':72, 'xhdpi':96, 'xxhdpi':144, 'xxxhdpi':192}.items():
    save(f'android/app/src/main/res/mipmap-{density}/ic_launcher.png', size)
contents = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json'
for entry in json.loads(contents.read_text())['images']:
    size = round(float(entry['size'].split('x')[0]) * float(entry['scale'].removesuffix('x')))
    save('ios/Runner/Assets.xcassets/AppIcon.appiconset/' + entry['filename'], size)
for name, size in {'Icon-192.png':192, 'Icon-512.png':512, 'Icon-maskable-192.png':192, 'Icon-maskable-512.png':512}.items():
    save('web/icons/' + name, size)
save('web/favicon.png', 32)
