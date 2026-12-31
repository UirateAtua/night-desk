#!/usr/bin/env python3
"""Writes rescue/route.json, the six areas. Edit here and run again.

The grid says where you can walk; rescue/rock.gd draws the rock round it. The
way runs west to east: a mouth, a winding squeeze, a great round hollow, a
sheltered chamber where the last team camped, a forking passage, and the source.
"""
import json
from pathlib import Path

W, D = 48, 20
grid = [["#"] * W for _ in range(D)]

def dot(x, y):
    grid[y][x] = "."

def walk(*points, wide=1):
    """A passage through these corners, stepping one side at a time so it stays connected."""
    x, y = points[0]
    for tx, ty in points[1:]:
        flat = abs(tx - x) >= abs(ty - y)
        while (x, y) != (tx, ty):
            for i in range(wide):
                dot(x, y + i) if flat else dot(x + i, y)
            if x != tx and (y == ty or abs(tx - x) >= abs(ty - y)):
                x += 1 if tx > x else -1
            else:
                y += 1 if ty > y else -1
        dot(x, y)

def cavern(cx, cy, rx, ry):
    """An irregular round chamber."""
    for y in range(D):
        for x in range(W):
            wobble = 1.0 + 0.13 * ((x * 7 + y * 13) % 5 - 2) / 2
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= wobble:
                dot(x, y)

# 1 Entrance: the mouth, funnelling in.
cavern(2.3, 10.2, 1.7, 2.0)
walk((3, 10), (5, 10))
# 2 Descent: one cell wide, low, winding, with one place to catch your breath.
walk((5, 10), (6, 10), (6, 8), (8, 8), (9, 7), (10, 7), (10, 9), (11, 9), (11, 11), (13, 11))
cavern(8, 7.4, 1.1, 1.0)
# 3 Hollow: a great round cavern.
cavern(17.2, 11.4, 4.3, 4.7)
# The neck up into the camp.
walk((20, 10), (22, 9), (22, 7), (23, 6))
# 4 Camp: sheltered, round, one way in and one way on.
cavern(25, 5, 2.8, 2.4)
# 5 Deep passage: down to a fork. East is the way on; south is not.
walk((27, 5), (29, 5), (29, 7), (30, 8), (30, 10), (31, 10))
walk((31, 10), (33, 10), (33, 8), (35, 8), (35, 10), (37, 10))
walk((31, 10), (31, 13), (32, 14), (32, 15), (34, 15))
cavern(34.3, 15.2, 1.2, 1.1)
walk((33, 8), (33, 6))  # behind the ice
# 6 Source: vast.
cavern(41.2, 10, 5.0, 7.2)
# The rock bulges a long way in the big caverns: a wall only one cell thick would
# be eaten through, so there are none.
for y in range(1, D - 1):
    for x in range(13, W - 1):
        if x >= 37 or x <= 21:
            if (grid[y][x - 1] != "#" and grid[y][x + 1] != "#") or (grid[y - 1][x] != "#" and grid[y + 1][x] != "#"):
                dot(x, y)
grid[10][2] = "P"

def room(id, rect, preset, sound, height, lights, bulge, drips, reach=7.0):
    return {"id": id, "rect": rect, "preset": preset, "sound": sound, "height": height, "lights": lights,
            "bulge": bulge, "drips": drips, "reach": reach}

def thing(kind, x, y, dx=0.0, dz=0.0, wall=""):
    out = {"kind": kind, "cell": [x, y], "at": [dx, dz]}
    if wall:
        out["wall"] = wall
    return out

level = {
    "organic": True,
    "grid": ["".join(r) for r in grid],
    "rooms": [
        room("entrance", [0, 7, 6, 7], "cave_entrance", "static", 3.4, [[1, 10], [5, 10]], [0.3, 0.9], 0.3),
        room("descent", [6, 5, 7, 8], "cave_descent", "water_drip", 2.3, [[8, 7], [11, 10]], [0.15, 0.55], 0.25),
        room("hollow", [13, 5, 9, 14], "cave_hollow", "water_drip", 9.0, [[14, 11], [18, 9], [19, 13]], [0.4, 1.4], 0.6, 11.0),
        room("camp", [22, 1, 7, 10], "cave_camp", "water_drip", 3.6, [[25, 5], [28, 5], [24, 3]], [0.3, 1.0], 0.2),
        room("deep", [29, 3, 8, 15], "cave_deep", "pipe_hum", 2.5, [[30, 10], [35, 9], [32, 14]], [0.15, 0.6], 0.3),
        room("source", [37, 0, 11, 20], "cave_source", "ambient_drone", 14.0, [[39, 6], [44, 9], [43, 14]], [0.5, 1.6], 0.65, 16.0),
    ],
    "props": [], "items": {}, "events": [],
    "caller": [43, 10],
    "anchors": [{"id": "entrance", "cell": [3, 9], "side": "n"},
                {"id": "hollow", "cell": [14, 11], "side": "w"},
                {"id": "junction", "cell": [31, 10], "side": "n"}],
    "lure": [[31, 10], [31, 13], [32, 14], [32, 15], [34, 15]],
    "ice": [[33, 7]],
    "pickups": [{"kind": "flare", "cell": [3, 11]}, {"kind": "flare", "cell": [26, 3]},
                {"kind": "flare", "cell": [27, 6]}, {"kind": "battery", "cell": [23, 4]},
                {"kind": "medkit", "cell": [26, 7]}, {"kind": "battery", "cell": [33, 6]},
                {"kind": "battery", "cell": [34, 15]}, {"kind": "battery", "cell": [38, 13]}],
}

# Each area tells its part: what was dropped where, and against which wall.
dressing = [
    # Entrance: you are not the first through this door.
    thing("mouth", 1, 10, wall="w"),
    thing("broken_kit", 2, 9, 0.0, 0.0, "n"), thing("spent_flare", 4, 10, 0.2, 0.5),
    # Descent: the first jacket, where someone stopped to rest.
    thing("jacket", 8, 7, 0.0, 0.0, "n"),
    # Hollow: a fire that looks a safe place to stop.
    thing("campfire", 16, 11), thing("pack", 16, 10, 0.5, 0.3), thing("tent", 15, 14, wall="s"),
    thing("rope_anchor", 14, 11, -0.7),
    # Camp: tents round the fire, backs to the wall.
    thing("campfire", 25, 5), thing("tent", 24, 3, wall="n"), thing("tent", 26, 3, wall="n"),
    thing("tent", 23, 6, wall="w"), thing("jacket", 26, 6, 0.3, 0.2), thing("recorder", 24, 6, 0.2, 0.3),
    thing("scrawl", 25, 7, wall="s"),
    # Deep passage and source: less and less of them.
    thing("jacket", 30, 9, wall="w"), thing("broken_kit", 33, 9, wall="e"),
    thing("pack", 39, 11, 0.3, 0.4), thing("jacket", 40, 9, -0.3, 0.2), thing("jacket", 42, 11),
    thing("broken_kit", 42, 9, 0.2, -0.4),
] + [thing("column", x, y, dx, dz) for x, y, dx, dz in [
    (15, 8, -0.7, -0.7), (20, 9, 0.7, -0.6), (20, 14, 0.6, 0.6), (15, 13, -0.6, 0.6),
    (39, 6, -0.7, -0.7), (44, 6, 0.7, -0.6), (45, 13, 0.7, 0.6), (39, 14, -0.6, 0.7), (37, 8, -0.5, -0.7)]]

# Models from assets/: (name, cell, offset, size in metres, yaw, height above floor, by longest side)
def model(name, x, y, dx=0.0, dz=0.0, size=1.0, yaw=0.0, up=0.0, long=True, wall="", hang=False):
    out = {"kind": "model", "model": name, "cell": [x, y], "at": [dx, dz], "size": size, "yaw": yaw, "up": up, "long": long}
    if wall:
        out["wall"] = wall
    if hang:
        out["hang"] = True
    return out

def icicles(name, x, y, size, yaw=0.0):  # from the roof
    return model(name, x, y, 0.2, 0.1, size, yaw, 0.0, False, hang=True)

dressing += [
    model("headlamp", 3, 10, 0.3, 0.4, 0.3, 1.0), model("rope_coil", 3, 9, 0.6, 0.0, 0.6),
    model("handprint", 10, 8, size=0.35, up=1.2, wall="w"),
    model("puddle", 8, 8, size=1.4), model("puddle", 11, 10, size=1.2, yaw=2.0), model("puddle", 30, 8, size=1.5),
    model("puddle", 18, 12, size=2.6, yaw=1.0),
    icicles("icicle", 1, 10, 0.9), icicles("icicle_b", 3, 11, 0.6), icicles("icicle", 7, 8, 0.4),
    icicles("icicle_b", 16, 8, 2.4), icicles("icicle_c", 19, 12, 2.2, 1.3), icicles("icicle", 17, 14, 2.8),
    icicles("icicle_b", 32, 15, 0.7), icicles("icicle_c", 41, 6, 4.0), icicles("icicle_b", 44, 11, 4.6, 2.1),
    icicles("icicle", 40, 13, 5.0),
    model("rope_coil", 14, 11, -0.4, 0.6, 0.7), model("rope_coil", 31, 10, 0.5, -0.5, 0.6),
    # Fallen rock, against the walls.
    model("cave_piece", 14, 14, size=2.6, yaw=2.4, wall="w"), model("modular", 20, 13, size=3.6, yaw=0.4, wall="e"),
    model("cave_piece", 44, 15, size=3.4, yaw=0.7, wall="s"), model("modular", 45, 7, size=5.0, yaw=2.0, wall="e"),
    # Lost in the roof of the source, only half seen.
    model("maze", 41, 10, size=18.0, yaw=0.6, up=11.5), model("sky_cave", 41, 10, size=7.0, up=8.0),
    model("body", 25, 6, -0.6, 0.4, 1.8, 0.8, 0.12, False),
    model("medkit", 35, 8, 0.5, -0.5, 0.45, 0.3), model("handprint", 34, 15, size=0.4, up=1.3, wall="e"),
    # A trail that thickens toward the voice.
    model("bones", 34, 15, -0.2, 0.3, 0.9), model("bones", 38, 10, 0.3, 0.5, 0.8, 1.0),
    model("bones", 40, 11, 0.0, 0.0, 1.2, 4.0), model("bones", 42, 9, 0.4, 0.3, 1.4, 2.2),
    model("bones", 44, 10, 0.0, 0.0, 1.5, 0.5), model("bones", 44, 11, -0.4, 0.2, 1.1, 3.0),
]
# Standing water and fallen stone from end to end, from the uploaded models.
dressing += [model("puddle", x, y, size=s, yaw=a) for x, y, s, a in [
    (3, 11, 1.3, 0.3), (6, 10, 0.9, 1.0), (16, 13, 2.0, 2.4), (19, 12, 1.4, 0.8), (22, 8, 1.0, 0.2),
    (33, 10, 1.4, 1.7), (32, 14, 1.2, 0.5), (39, 8, 2.8, 2.0), (41, 14, 2.4, 0.9), (44, 8, 2.0, 2.6)]]
dressing += [model(name, x, y, size=s, yaw=a, wall=w) for name, x, y, s, a, w in [
    ("cave_piece", 1, 11, 1.6, 0.4, "w"), ("cave_piece", 8, 7, 1.2, 1.9, "n"), ("cave_piece", 17, 7, 2.4, 0.9, "n"),
    ("cave_piece", 26, 4, 1.4, 2.2, "e"), ("cave_piece", 34, 16, 1.6, 1.1, "s"), ("cave_piece", 41, 4, 3.2, 0.2, "n"),
    ("cave_piece", 46, 10, 2.8, 2.9, "e")]]
level["dressing"] = dressing
level["watcher"] = [20, 11]  # someone standing at the far side of the hollow

for d in dressing:
    x, y = d["cell"]
    assert grid[y][x] != "#", d

out = Path(__file__).resolve().parent.parent / "rescue/route.json"
out.write_text(json.dumps(level, indent=1) + "\n")
if __name__ == "__main__":
    print("\n".join(level["grid"]))
