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

var anim: AnimationPlayer

func _ready() -> void:
	# Kept nearly black: a shape in the dark, not something to study.
	add_child(shape)
	var body := Prop.place(shape, "creature", Vector3.ZERO, 3.0, 0.0, true)
	Prop.tint(body, 0.22)
	anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	for id in ["939_Running", "939_Idle"]:
		anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	anim.play("939_Idle")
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
		anim.play("939_Idle")
		return false
	var goal := Vector3(target.x, 0, target.z)
	var route := level.path(level.cell_of(position), level.cell_of(goal), [])
	if not route.is_empty():
		goal = level.center(route[0])
	var next := position.move_toward(goal, SPEED * delta)
	for flare in flares:
		var at := Vector3(flare.global_position.x, 0, flare.global_position.z)
		if next.distance_to(at) < WARD and next.distance_to(at) < position.distance_to(at):
			anim.play("939_Idle")
			return false  # it waits at the edge of the light
	var toward := next - position
	if toward.length() > 0.001:
		rotation.y = atan2(toward.x, toward.z)
		anim.play("939_Running")
	position = next
	# Never quite still to the eye.
	shape.position.x = randf_range(-0.04, 0.04)
	shape.visible = randf() > 0.08
	return position.distance_to(Vector3(player_at.x, 0, player_at.z)) < REACH
