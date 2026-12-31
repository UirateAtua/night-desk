#!/usr/bin/env python3
"""Writes rescue/route.json, the six areas. Edit here and run again."""
import json
from pathlib import Path

W, D = 42, 17
grid = [["#"] * W for _ in range(D)]

def carve(x, y, w=1, h=1):
    for j in range(y, y + h):
        for i in range(x, x + w):
            grid[j][i] = "."

# 1 Entrance: a low porch.
carve(1, 1, 4, 3)
# 2 Descent: one cell wide, low, doubling back.
carve(5, 2, 3, 1); carve(7, 3, 1, 3); carve(8, 5, 2, 1); carve(9, 6, 1, 3)
# 3 Hollow: a cavern.
carve(10, 5, 8, 8)
# 4 Camp.
carve(18, 7, 5, 4)
# 5 Deep passage: the junction is (25, 8). North and east is the way on; south is not.
carve(23, 8, 3, 1); carve(25, 4, 1, 4); carve(26, 4, 4, 1); carve(29, 5, 1, 2); carve(30, 6, 1, 1)
carve(25, 9, 1, 4); carve(26, 12, 3, 1)
carve(27, 2, 1, 2)  # behind the ice
# 6 Source: vast.
carve(31, 1, 10, 12)
grid[2][2] = "P"

def room(id, rect, preset, sound, height, lights):
    return {"id": id, "rect": rect, "preset": preset, "sound": sound, "height": height, "lights": lights}

def thing(kind, x, y, dx=0.0, dz=0.0):
    return {"kind": kind, "cell": [x, y], "at": [dx, dz]}

level = {
    "grid": ["".join(r) for r in grid],
    "rooms": [
        room("entrance", [1, 1, 5, 3], "cave_entrance", "static", 3.4, [[2, 1]]),
        room("descent", [5, 1, 5, 8], "cave_descent", "water_drip", 2.2, [[7, 3]]),
        room("hollow", [10, 5, 8, 8], "cave_hollow", "water_drip", 9.0, [[12, 7], [15, 10]]),
        room("camp", [18, 7, 5, 4], "cave_camp", "water_drip", 3.4, [[20, 8]]),
        room("deep", [23, 2, 8, 11], "cave_deep", "pipe_hum", 2.4, [[25, 6], [29, 5]]),
        room("source", [31, 1, 10, 12], "cave_source", "ambient_drone", 14.0, [[36, 6]]),
    ],
    "props": [], "items": {}, "events": [],
    "caller": [38, 6],
    "anchors": [{"id": "entrance", "cell": [3, 2], "side": "n"},
                {"id": "hollow", "cell": [11, 8], "side": "w"},
                {"id": "junction", "cell": [25, 8], "side": "e"}],
    "lure": [[25, 8], [25, 12], [28, 12]],
    "ice": [[27, 3]],
    "pickups": [{"kind": "flare", "cell": [4, 1]}, {"kind": "battery", "cell": [19, 10]},
                {"kind": "flare", "cell": [22, 7]}, {"kind": "flare", "cell": [21, 10]},
                {"kind": "battery", "cell": [27, 2]}, {"kind": "battery", "cell": [30, 6]},
                {"kind": "battery", "cell": [32, 11]}],
    "dressing": [
        thing("broken_kit", 1, 3, -0.4, 0.4), thing("spent_flare", 4, 3, 0.2, 0.3),
        thing("jacket", 9, 7, 0.5), thing("campfire", 14, 9), thing("tent", 16, 11),
        thing("pack", 13, 11, 0.4, 0.4), thing("rope_anchor", 11, 8, -0.7),
        thing("campfire", 20, 9), thing("tent", 19, 7, -0.3, -0.3), thing("tent", 22, 9, 0.4),
        thing("jacket", 21, 8, 0.3, 0.5), thing("recorder", 20, 10, 0.0, 0.5),
        thing("scrawl", 18, 7, 0.0, -0.9), thing("jacket", 28, 4, 0.0, -0.6), thing("broken_kit", 29, 6, 0.6),
        thing("jacket", 33, 3), thing("jacket", 35, 10), thing("pack", 37, 7), thing("broken_kit", 36, 4),
    ] + [thing("stalagmite", x, y, 0.65, 0.65) for x, y in
         [(11, 6), (13, 6), (16, 7), (12, 10), (15, 11), (16, 5), (33, 2), (39, 3), (34, 7), (32, 9), (38, 10), (36, 11), (40, 8)]]
     + [thing("column", x, y) for x, y in [(13, 8), (15, 7), (35, 5), (35, 8), (38, 8)]],
}
out = Path(__file__).resolve().parent.parent / "rescue/route.json"
out.write_text(json.dumps(level, indent=1) + "\n")
