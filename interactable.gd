class_name Interactable
extends Area3D
# A box the player can aim at and press E on. Give it a prompt and what it does.
# `usable` may be left unset when the thing can always be used.

var prompt := "Use"
var action: Callable
var usable: Callable

static func make(parent: Node3D, pos: Vector3, size: Vector3, text: String, on_use: Callable, when := Callable()) -> Interactable:
	var it := Interactable.new()
	it.position = pos
	it.collision_layer = 2
	it.collision_mask = 0
	it.prompt = text
	it.action = on_use
	it.usable = when
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	it.add_child(shape)
	parent.add_child(it)
	return it

func can_use() -> bool:
	return not usable.is_valid() or usable.call()

func use() -> void:
	if can_use():
		action.call()
