#!/usr/bin/env python3
"""python3 tools/make_props.py : writes the office props into models/.
One 128px palette texture is shared by all of them, so they match.
Back of each model faces -Z, the floor is y=0."""
import io, json, math, os, random, struct
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PAL = [tuple(bytes.fromhex(h)) for h in json.load(open(os.path.join(ROOT, "levels/palette.json")))]
C = lambda h: tuple(bytes.fromhex(h))
TILES = ["steel", "dark", "red", "brass", "dial", "black", "grille", "lamp",
         "beige", "wood", "paper", "screen", "poster", "cabinet", "water", "cloth"]

def atlas():
    rng = random.Random(11)
    im = Image.new("RGB", (128, 128), C("3d4543"))
    d = ImageDraw.Draw(im)
    def mottle(i, base, spots, n):
        x, y = i % 4 * 32, i // 4 * 32
        d.rectangle([x, y, x + 31, y + 31], fill=C(base))
        for _ in range(n):
            px, py = x + rng.randrange(32), y + rng.randrange(32)
            w, h = rng.choice([(1, 1), (2, 1), (2, 2), (1, 4)])
            d.rectangle([px, py, min(px + w - 1, x + 31), min(py + h - 1, y + 31)], fill=C(rng.choice(spots)))
    mottle(0, "3d4543", ["2a3031", "55605a", "46301d", "63472a"], 140)
    mottle(1, "1b2023", ["101316", "2a3031", "2e1d13"], 90)
    mottle(2, "8c1d14", ["4a1210", "4a1210", "46301d"], 80)
    mottle(3, "86653c", ["63472a", "ad8c58", "46301d"], 90)
    mottle(5, "101316", ["050608", "1b2023"], 60)
    mottle(6, "2a3031", ["1b2023"], 40)
    for y in range(36, 64, 4):
        d.rectangle([67, y, 92, y + 1], fill=C("050608"))
    mottle(7, "e0661f", ["ffd27a", "8c1d14"], 40)
    # tile 4: a dial face
    d.rectangle([0, 32, 31, 63], fill=C("cfb785"))
    for _ in range(40):
        d.point((rng.randrange(32), 32 + rng.randrange(32)), fill=C("ad8c58"))
    for k in range(11):
        a = math.radians(150 + k * 24)
        d.line([16 + 10 * math.cos(a), 48 + 10 * math.sin(a), 16 + 13 * math.cos(a), 48 + 13 * math.sin(a)],
               fill=C("8c1d14" if k > 7 else "101316"))
    d.line([16, 48, 23, 41], fill=C("8c1d14"), width=2)
    d.rectangle([15, 47, 17, 49], fill=C("050608"))
    mottle(8, "ad8c58", ["86653c", "cfb785"], 70)
    mottle(9, "46301d", ["2e1d13", "63472a"], 60)
    mottle(10, "cfb785", ["ad8c58", "e8dcb6"], 50)
    for y in range(68, 94, 4):
        d.line([68, y, 68 + rng.randrange(10, 24), y], fill=C("46301d"))
    mottle(11, "142019", ["101316", "203128"], 40)
    for y in (70, 74, 78):
        d.line([100, y, 100 + rng.randrange(6, 20), y], fill=C("47614e"))
    mottle(12, "cfb785", ["ad8c58"], 40)  # a missing-person sheet
    d.rectangle([3, 99, 28, 102], fill=C("4a1210"))
    d.rectangle([8, 105, 23, 119], fill=C("3d4543"))
    d.ellipse([12, 107, 19, 115], fill=C("1c120d"))
    for y in (122, 125):
        d.line([5, y, 26, y], fill=C("46301d"))
    mottle(13, "55605a", ["3d4543", "737c72", "46301d"], 60)
    mottle(14, "737c72", ["9aa092", "55605a"], 60)
    mottle(15, "4a1210", ["2e1d13", "8c1d14"], 90)
    for y in range(128):
        for x in range(128):
            p = im.getpixel((x, y))
            im.putpixel((x, y), min(PAL[:24], key=lambda q: sum((a - b) ** 2 for a, b in zip(p, q))))
    out = io.BytesIO()
    im.save(out, "PNG")
    return out.getvalue()

def sub(a, b): return tuple(x - y for x, y in zip(a, b))
def add(a, b): return tuple(x + y for x, y in zip(a, b))
def mul(a, s): return tuple(x * s for x in a)
def cross(a, b): return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def norm(a):
    l = math.sqrt(sum(x * x for x in a)) or 1
    return mul(a, 1 / l)

class Model:
    def __init__(self): self.v = []
    def tri(self, pts, uvs, tile):
        n = norm(cross(sub(pts[1], pts[0]), sub(pts[2], pts[0])))
        i = TILES.index(tile)
        for p, (u, v) in zip(pts, uvs):
            self.v.append((p, n, ((i % 4 + .03 + .94 * u) / 4, (i // 4 + .03 + .94 * v) / 4)))
    def quad(self, a, b, c, d, tile, u=1.0, w=1.0):
        uv = [(0, w), (u, w), (u, 0), (0, 0)]
        self.tri([a, b, c], [uv[0], uv[1], uv[2]], tile)
        self.tri([a, c, d], [uv[0], uv[2], uv[3]], tile)
    def box(self, c, s, tile):
        x, y, z = c; a, b, d = (q / 2 for q in s)
        p = lambda i, j, k: (x + i * a, y + j * b, z + k * d)
        for f in [((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)), ((1,-1,-1),(-1,-1,-1),(-1,1,-1),(1,1,-1)),
                  ((1,-1,1),(1,-1,-1),(1,1,-1),(1,1,1)), ((-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)),
                  ((-1,1,1),(1,1,1),(1,1,-1),(-1,1,-1)), ((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1))]:
            self.quad(*[p(*q) for q in f], tile)
    def tube(self, a, b, r, tile, sides=8, cap=None):
        axis = norm(sub(b, a))
        e = norm(cross(axis, (0, 1, 0) if abs(axis[1]) < .9 else (1, 0, 0)))
        f = cross(axis, e)
        ring = [add(mul(e, r * math.cos(t)), mul(f, r * math.sin(t))) for t in (math.tau * i / sides for i in range(sides))]
        for i in range(sides):
            p, q = ring[i], ring[(i + 1) % sides]
            self.quad(add(a, p), add(a, q), add(b, q), add(b, p), tile)
            uv = lambda k: (.5 + .5 * math.cos(math.tau * k / sides), .5 + .5 * math.sin(math.tau * k / sides))
            self.tri([b, add(b, p), add(b, q)], [(.5, .5), uv(i), uv(i + 1)], cap or tile)
            self.tri([a, add(a, q), add(a, p)], [(.5, .5), uv(i + 1), uv(i)], tile)
    def path(self, pts, r, tile, sides=6):
        for a, b in zip(pts, pts[1:]):
            self.tube(a, b, r, tile, sides)
    def rivets(self, w, y0, y1, z):
        for x in (-w, 0, w):
            for y in (y0, y1):
                self.box((x, y, z), (.035, .035, .03), "brass")

    def save(self, name, png):
        pos = b"".join(struct.pack("<3f", *v[0]) for v in self.v)
        nrm = b"".join(struct.pack("<3f", *v[1]) for v in self.v)
        uv = b"".join(struct.pack("<2f", *v[2]) for v in self.v)
        blobs = [pos, nrm, uv, png + b"\0" * (-len(png) % 4)]
        views, off = [], 0
        for b in blobs:
            views.append({"buffer": 0, "byteOffset": off, "byteLength": len(b)}); off += len(b)
        n = len(self.v)
        j = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
             "nodes": [{"mesh": 0, "name": name}],
             "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "material": 0}]}],
             "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 1}}],
             "textures": [{"source": 0, "sampler": 0}], "samplers": [{"magFilter": 9728, "minFilter": 9728}],
             "images": [{"bufferView": 3, "mimeType": "image/png", "name": "office_atlas"}],
             "accessors": [
                 {"bufferView": 0, "componentType": 5126, "count": n, "type": "VEC3",
                  "min": [min(v[0][i] for v in self.v) for i in range(3)], "max": [max(v[0][i] for v in self.v) for i in range(3)]},
                 {"bufferView": 1, "componentType": 5126, "count": n, "type": "VEC3"},
                 {"bufferView": 2, "componentType": 5126, "count": n, "type": "VEC2"}],
             "bufferViews": views, "buffers": [{"byteLength": off}]}
        js = json.dumps(j).encode(); js += b" " * (-len(js) % 4)
        data = b"".join(blobs)
        with open(os.path.join(ROOT, "models", name + ".glb"), "wb") as f:
            f.write(struct.pack("<3I", 0x46546C67, 2, 28 + len(js) + len(data)))
            f.write(struct.pack("<2I", len(js), 0x4E4F534A) + js)
            f.write(struct.pack("<2I", len(data), 0x004E4942) + data)
        print(name, n // 3, "triangles")

def crt():
    m = Model()
    m.box((0, .035, .02), (.26, .07, .22), "beige")
    m.box((0, .25, 0), (.42, .34, .3), "beige")
    m.box((0, .25, -.2), (.3, .24, .12), "beige")
    m.box((0, .265, .155), (.34, .25, .01), "screen")
    m.box((.15, .11, .155), (.03, .015, .012), "lamp")
    m.box((0, .012, .27), (.38, .025, .13), "beige")
    for row in range(3):
        m.box((0, .028, .235 + row * .035), (.34, .008, .022), "black")
    return m

def office_chair():
    m = Model()
    for k in range(5):
        a = math.tau * k / 5
        end = (.28 * math.sin(a), .05, .28 * math.cos(a))
        m.tube((0, .09, 0), end, .022, "black", 5)
        m.box((end[0], .025, end[2]), (.05, .05, .05), "black")
    m.tube((0, .09, 0), (0, .46, 0), .035, "steel", 6)
    m.box((0, .49, 0), (.46, .08, .44), "cloth")
    m.path([(0, .49, -.2), (0, .66, -.27)], .025, "black")
    m.box((0, .82, -.27), (.42, .42, .07), "cloth")
    for x in (-.25, .25):
        m.path([(x * .85, .49, 0), (x, .66, 0)], .018, "black", 4)
        m.box((x, .67, 0), (.06, .03, .26), "black")
    return m

def cabinet_open():
    m = Model()
    m.box((0, .66, 0), (.46, 1.32, .5), "cabinet")
    for y in (.18, .5, 1.14):
        m.box((0, y, .256), (.4, .28, .012), "cabinet")
        m.box((0, y + .05, .27), (.14, .03, .02), "dark")
    m.box((0, .82, .252), (.4, .28, .006), "black")  # the drawer left out
    m.box((0, .82, .46), (.4, .28, .02), "cabinet")
    m.box((0, .87, .478), (.14, .03, .02), "dark")
    for x in (-.19, .19):
        m.box((x, .77, .35), (.015, .17, .2), "cabinet")
    m.box((0, .69, .35), (.38, .012, .2), "dark")
    for z, h in [(.3, .2), (.35, .17), (.4, .22)]:
        m.box((0, .7 + h / 2, z), (.34, h, .012), "paper")
    return m

def water_cooler():
    m = Model()
    m.box((0, .5, 0), (.34, 1.0, .34), "beige")
    m.box((0, .72, .175), (.24, .2, .012), "dark")
    for x, tile in [(-.06, "red"), (.06, "water")]:
        m.box((x, .77, .2), (.04, .05, .05), tile)
    m.box((0, .63, .21), (.22, .015, .08), "steel")
    m.tube((0, 1.0, 0), (0, 1.08, 0), .07, "water", 8)
    m.tube((0, 1.08, 0), (0, 1.45, 0), .15, "water", 8)
    return m

def wall_clock():
    m = Model()
    m.tube((0, .2, -.03), (0, .2, .03), .2, "wood", 12)
    m.tube((0, .2, .03), (0, .2, .034), .17, "dark", 12, cap="dial")
    return m

def poster():
    m = Model()
    m.quad((-.25, 0, 0), (.25, 0, 0), (.25, .7, 0), (-.25, .7, 0), "poster")
    for x in (-.21, .21):
        m.box((x, .66, .006), (.025, .025, .012), "brass")
    return m

def paper_pile():
    m = Model()
    rng = random.Random(3)
    for x, z, h in [(-.18, 0, .3), (.14, -.04, .18), (.05, .2, .06)]:
        y = 0.0
        while y < h:
            m.box((x + rng.uniform(-.02, .02), y + .012, z + rng.uniform(-.02, .02)), (.22, .022, .28), "paper")
            y += .03
    for _ in range(6):
        x, z = rng.uniform(-.45, .45), rng.uniform(-.05, .4)
        y = .004 + rng.random() * .004
        m.quad((x, y, z + .2), (x + .15, y, z + .24), (x + .19, y, z + .04), (x + .04, y, z), "paper")
    return m

def desk_phone():
    m = Model()
    m.box((0, .035, 0), (.34, .07, .26), "black")
    m.box((0, .095, -.03), (.28, .05, .16), "black")
    for x in (-.1, .1):
        m.box((x, .14, -.05), (.05, .05, .07), "black")
    m.box((0, .19, -.05), (.34, .045, .06), "black")
    for x in (-.17, .17):
        m.box((x, .175, -.05), (.09, .07, .09), "black")
    m.tube((0, .06, .08), (0, .085, .08), .06, "brass", 10)  # rotary dial, holes up
    for k in range(8):
        t = math.tau * k / 10
        m.tube((.042 * math.cos(t), .085, .08 + .042 * math.sin(t)), (.042 * math.cos(t), .089, .08 + .042 * math.sin(t)), .011, "black", 6)
    m.tube((0, .085, .08), (0, .09, .08), .018, "dial", 8)
    m.box((.12, .08, .09), (.03, .02, .03), "red")
    coil = []
    for i in range(97):
        t = i / 96; a = t * math.tau * 12
        coil.append((-.2 - .09 * math.sin(math.pi * t) + .022 * math.cos(a),
                     .17 - .155 * min(1, t * 2.5) + .022 * math.sin(a) * .6, -.05 + .14 * t + .022 * math.sin(a)))
    m.path(coil, .007, "black", 4)
    return m

png = atlas()
for name, make in [("desk_phone", desk_phone), ("crt", crt), ("office_chair", office_chair),
                   ("cabinet_open", cabinet_open), ("water_cooler", water_cooler),
                   ("wall_clock", wall_clock), ("poster", poster), ("paper_pile", paper_pile)]:
    make().save(name, png)
