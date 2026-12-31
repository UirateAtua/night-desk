class_name Ambience
extends Node
# S9: one bed of sound for each area, small sounds around you, and deeper down
# familiar noises from the wrong place and sudden total silence.

const ONES := {"entrance": ["drip"], "descent": ["drip", "creak"], "hollow": ["drip", "scrape"],
	"camp": ["creak"], "deep": ["clip", "step_ice", "thud"], "source": ["clip", "step_ice", "scrape"]}
const WRONG := ["deep", "source"]  # where the silence falls

var cave: Node
var area := ""
var beds := {}   # area id -> player
var next := 8.0
var hush := 45.0
var silent := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 9
	for id in ONES:
		var file: String = {"descent": "asset_drips", "deep": "asset_dungeon"}.get(id, "bed_" + id)
		var p: AudioStreamPlayer = cave.play(file, null, -60.0, 1.0, true)
		beds[id] = p

func step(delta: float) -> void:
	silent -= delta
	if area in WRONG:
		hush -= delta
		if hush <= 0.0:
			hush = rng.randf_range(40.0, 70.0)
			silent = 5.0
	for id in beds:
		var goal := -8.0 if id == area and silent <= 0.0 else -60.0
		beds[id].volume_db = goal if silent > 0.0 else move_toward(beds[id].volume_db, goal, 30.0 * delta)
	if area == "source" and silent <= 0.0 and rng.randf() < delta / 90.0:  # rarely
		cave.play("asset_laugh", cave.player.position + cave.player.basis.z * 14.0, -6.0, 0.8)
	next -= delta
	if next <= 0.0 and silent <= 0.0 and ONES.has(area):
		next = rng.randf_range(6.0, 14.0)
		var off := Vector3(rng.randf_range(-6, 6), 1.0, rng.randf_range(-6, 6))
		if area in WRONG:  # your own noises, from behind you
			off = cave.player.basis.z * 5.0 + Vector3(0, 1.0, 0)
		cave.play(ONES[area].pick_random(), cave.player.position + off, -4.0)
