class_name Door
extends Node3D
# A leaf hinged in a doorway cell. Solid when shut; the handle swings with it.

const WIDTH := 0.9

var cell: Vector2i
var open := false
var drifted := false  # it has crept ajar once already
var locked := false:
	set(value):
		locked = value
		_label()
var body: StaticBody3D
var handle: Interactable
var shut_turn := 0.0
var tween: Tween

# `turn` is PI / 2 when the passage runs along x.
static func make(parent: Node3D, at: Vector3, c: Vector2i, turn: float, on_use: Callable) -> Door:
	var door := Door.new()
	door.cell = c
	door.shut_turn = turn
	door.rotation.y = turn
	door.position = at + Vector3(-WIDTH / 2, 0, 0).rotated(Vector3.UP, turn)
	parent.add_child(door)
	var mid := Vector3(WIDTH / 2, 0, 0)
	LevelBuilder.model(door, "door_hospital", mid)
	door.body = LevelBuilder.box(door, mid + Vector3(0, 1.05, 0), Vector3(WIDTH, 2.1, 0.12), null)
	door.handle = Interactable.make(door, mid + Vector3(0, 1.05, 0), Vector3(WIDTH, 2.1, 0.2), "Open door", on_use)
	return door

func _label() -> void:
	if handle:
		handle.prompt = "Locked" if locked else ("Close door" if open else "Open door")

func set_open(value: bool) -> void:
	open = value
	_label()
	body.get_child(0).set_deferred("disabled", open)
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "rotation:y", shut_turn + (deg_to_rad(95) if open else 0.0), 0.6)

# Left a little open behind your back. Still shut as far as the game cares.
func drift() -> void:
	drifted = true
	rotation.y = shut_turn + deg_to_rad(22)
