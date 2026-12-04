"""Original synthesized development cues. No samples or external downloads.
All generated sound recordings are dedicated to the public domain (CC0-1.0).
"""
import json
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'apps/mobile/assets/audio'
ROOT.mkdir(parents=True, exist_ok=True)
RATE = 22050
ASSETS = []

def write(name, samples, purpose):
    path = ROOT / (name + '.wav')
    with wave.open(str(path), 'wb') as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, x)) * 16000)) for x in samples))
    ASSETS.append(dict(id=name, path=path.name, source='tools/generate_development_audio.py',
                       license='CC0-1.0', format='PCM16 mono 22050Hz WAV', purpose=purpose,
                       bytes=path.stat().st_size))

for name, freq, duration in [('click', 600, .07), ('select', 850, .12), ('metal', 230, .18),
                            ('move', 440, .16), ('invalid', 130, .17), ('complete', 660, .3),
                            ('horn', 196, .45), ('mechanic', 520, .25), ('undo', 330, .18),
                            ('achievement', 780, .4), ('reward', 980, .3),
                            ('win', 880, .6), ('lose', 180, .45)]:
    rng = random.Random(name)
    data = []
    for i in range(int(RATE * duration)):
        t = i / RATE
        envelope = min(t / .008, 1) * (1 - t / duration) ** 2
        noise = rng.uniform(-.12, .12) if name == 'metal' else 0
        tone = .6 * math.sin(2 * math.pi * freq * t) + .2 * math.sin(2 * math.pi * freq * 1.5 * t)
        data.append(envelope * (tone + noise))
    write(name, data, 'Development ' + name + ' feedback')

# Eight second original harmonic loops, zero-valued endpoints avoid clicks.
for name, notes in [('harbor', [261.6256, 329.6276, 391.9954, 329.6276]),
                    ('sailing', [220, 293.6648, 349.2282, 293.6648])]:
    data = []
    for i in range(RATE * 8):
        t = i / RATE
        beat = t % 2
        env = math.sin(math.pi * beat / 2) ** 2
        freq = notes[min(3, int(t // 2))]
        data.append(env * (.22 * math.sin(2 * math.pi * freq * t) + .1 * math.sin(2 * math.pi * freq * .5 * t)))
    write(name, data, 'Original development music loop')

(ROOT / 'manifest.json').write_text(json.dumps(dict(schema=1, assets=ASSETS,
    totalBytes=sum(a['bytes'] for a in ASSETS)), indent=2) + '\n')
(ROOT / 'LICENSE.txt').write_text('Original programmatically synthesized audio for Sail & Solve.\n'
    'CC0 1.0 Universal: https://creativecommons.org/publicdomain/zero/1.0/\n'
    'No external recordings, samples or compositions were used.\n')
print(f'{len(ASSETS)} assets, {sum(a["bytes"] for a in ASSETS)} bytes')
