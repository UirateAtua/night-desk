#!/usr/bin/env python3
"""python3 tools/restyle.py : gives the downloaded models one rusted look.
Reads art/models/*.glb (the originals) and writes models/*.glb with the texture
regraded to a rust ramp, stained and made coarser. The shapes are unchanged."""
import glob, io, json, os, random, struct
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RAMP = [bytes.fromhex(h) for h in "050608 1c120d 2e1d13 46301d 63472a 86653c ad8c58 cfb785".split()]
BLOOD = [bytes.fromhex(h) for h in "050608 1c120d 4a1210 4a1210 8c1d14 8c1d14".split()]

def restyle(png):
    im = Image.open(io.BytesIO(png)).convert("RGB").resize((256, 256), Image.BOX)
    rng = random.Random(5)
    stains = Image.new("L", (32, 32))
    stains.putdata([rng.randrange(256) for _ in range(32 * 32)])
    stains = stains.resize((256, 256), Image.BICUBIC).filter(ImageFilter.GaussianBlur(1)).load()
    px = im.load()
    for y in range(256):
        for x in range(256):
            r, g, b = px[x, y]
            light = (r * 3 + g * 6 + b) / 10 + rng.randrange(-14, 15)
            ramp = BLOOD if r > 2 * g and r > 60 else RAMP
            if stains[x, y] > 165:  # a rust bloom
                light *= 0.65
            px[x, y] = tuple(ramp[max(0, min(len(ramp) - 1, int(light * 2.1 / 255 * len(ramp))))])
    out = io.BytesIO()
    im.save(out, "PNG")
    return out.getvalue()

for path in sorted(glob.glob(os.path.join(ROOT, "art/models/*.glb"))):
    data = open(path, "rb").read()
    n = struct.unpack_from("<I", data, 12)[0]
    j = json.loads(data[20:20 + n])
    blob = data[28 + n:]
    view = j["bufferViews"][j["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    assert len(j["images"]) == 1 and j["images"][0]["bufferView"] == len(j["bufferViews"]) - 1, path
    png = restyle(blob[start:start + view["byteLength"]])
    view["byteLength"] = len(png)
    blob = blob[:start] + png + b"\0" * (-len(png) % 4)
    j["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(os.path.join(ROOT, "models", os.path.basename(path)), "wb") as f:
        f.write(struct.pack("<3I", 0x46546C67, 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<2I", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<2I", len(blob), 0x004E4942) + blob)
    print(os.path.basename(path))
