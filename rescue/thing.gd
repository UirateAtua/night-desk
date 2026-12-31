class_name Thing
extends Node3D
# S7: it is never explained. It goes where it last heard you. A burning flare
# holds it back, and if you give it nothing to hear it loses you.

const SPEED := 2.7       # faster than a walk, slower than a sprint
const GRACE := 3.0       # it does not move at once
const FORGET := 8.0      # seconds of silence before it gives up
const WARD := 5.0        # how close to a flare it will come
const REACH := 1.0

# How far each noise carries, in metres.
const HEARS := {"walk": 9.0, "run": 40.0, "crank": 16.0, "radio": 12.0, "call": 40.0}

var state := "waiting"   # waiting, hunting, gone
var target := Vector3.ZERO
var quiet := 0.0
var wait := 0.0
var shape := Node3D.new()

func _ready() -> void:
	# A tall dark something. No face, no outline that settles.
	for part in [[Vector3(0, 1.1, 0), Vector3(0.45, 1.5, 0.3)], [Vector3(0.1, 2.1, 0), Vector3(0.22, 0.55, 0.22)],
			[Vector3(-0.38, 0.85, 0), Vector3(0.1, 1.7, 0.1)], [Vector3(0.42, 1.0, 0), Vector3(0.1, 1.5, 0.1)],
			[Vector3(-0.14, 0.2, 0), Vector3(0.14, 0.6, 0.14)], [Vector3(0.18, 0.2, 0), Vector3(0.12, 0.6, 0.12)]]:
		LevelBuilder.box(shape, part[0], part[1], "#050608", false)
	add_child(shape)
	visible = false

func begin(from: Vector3, heard_at: Vector3) -> void:
	if state != "waiting":
		return
	state = "hunting"
	position = from
	target = heard_at
	wait = GRACE
	quiet = 0.0
	visible = true

func noise(at: Vector3, kind: String) -> void:
	if state == "hunting" and position.distance_to(at) <= HEARS[kind]:
		target = at
		quiet = 0.0

# Says whether it has you.
func step(delta: float, level: Level, player_at: Vector3, flares: Array) -> bool:
	if state != "hunting":
		return false
	quiet += delta
	wait -= delta
	if quiet > FORGET:
		state = "gone"
		visible = false
		return false
	if wait > 0.0:
		return false
	var goal := Vector3(target.x, 0, target.z)
	var route := level.path(level.cell_of(position), level.cell_of(goal), [])
	if not route.is_empty():
		goal = level.center(route[0])
	var next := position.move_toward(goal, SPEED * delta)
	for flare in flares:
		var at := Vector3(flare.global_position.x, 0, flare.global_position.z)
		if next.distance_to(at) < WARD and next.distance_to(at) < position.distance_to(at):
			return false  # it waits at the edge of the light
	position = next
	# Never quite still to the eye.
	shape.position.x = randf_range(-0.04, 0.04)
	shape.visible = randf() > 0.08
	return position.distance_to(Vector3(player_at.x, 0, player_at.z)) < REACH
