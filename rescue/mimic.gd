class_name Mimic
extends RefCounted
# S4: what comes over the calling frequency. Each stage follows the one before.
# 1 a call, 2 the same call to the second, 3 slightly wrong, 4 your own words,
# 5 your next words, before you say them.

const INTERVAL := 11.0
const GAP := 20.0  # the least time spent in a stage

var stage := 1
var heard_this := false
var age := 0.0
var sent := 0

func tick(delta: float, checkins: Array) -> void:
	age += delta
	if heard_this and age > GAP and stage < 5 and (stage != 3 or not checkins.is_empty()):
		stage += 1
		heard_this = false
		age = 0.0

func heard() -> void:
	heard_this = true

# How long until the next call. Only a living caller is irregular.
func wait() -> float:
	return INTERVAL + ([0.0, 1.7, -1.2][sent % 3] if stage == 1 else 0.0)

# `about` is what you look likely to do next.
func next(checkins: Array, about: String) -> Dictionary:
	sent += 1
	match stage:
		1: return {"clip": "call_a" if sent % 2 == 1 else "call_b", "pitch": 1.0}
		2: return {"clip": "call_a", "pitch": 1.0}
		3: return {"clip": "call_a", "pitch": 0.91}
		4: return {"clip": checkins.back(), "pitch": 1.0}
	return {"clip": "know_" + about, "pitch": 1.0}
