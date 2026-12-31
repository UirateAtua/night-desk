class_name Flare
extends Node3D
# S2: a road flare. No battery: harsh red light, hard shadows, heat, then gone.

const BURN := 45.0

var left := BURN
var velocity := Vector3.ZERO
var thrown := false
var lamp := OmniLight3D.new()

func _ready() -> void:
	LevelBuilder.box(self, Vector3.ZERO, Vector3(0.04, 0.04, 0.18), "#c0101c", false)
	lamp.light_color = Color("ff2410")
	lamp.omni_range = 8.0
	lamp.shadow_enabled = true
	lamp.position.y = 0.12
	add_child(lamp)

func throw(toward: Vector3) -> void:
	thrown = true
	velocity = toward * 7.0 + Vector3(0, 2.0, 0)

func _physics_process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		queue_free()
		return
	# Sputters, and fades over its last seconds.
	lamp.light_energy = 2.6 * clampf(left / 8.0, 0.0, 1.0) * randf_range(0.8, 1.1)
	if not thrown or velocity == Vector3.ZERO:
		return
	velocity.y -= 9.8 * delta
	var to := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		return
	global_position = hit.position + hit.normal * 0.05
	velocity = Vector3.ZERO if hit.normal.y > 0.7 else velocity.bounce(hit.normal) * 0.3
