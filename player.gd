class_name Player
extends CharacterBody3D
# First-person body: look, walk, sprint with stamina, head bob, flashlight and
# the ray that finds what the player is aiming at.

signal stepped

const WALK := 2.3
const SPRINT := 3.6
const REACH := 2.4
const ACCEL := 12.0     # m/s per second: a short lean into each step
const DECEL := 16.0
const DRAIN := 0.22     # stamina per second sprinting: about 4.5 s from full
const RECOVER := 0.16   # about 6 s back to full
const REST := 0.35      # once empty, this much must return before sprinting

var cam := Camera3D.new()
var torch := SpotLight3D.new()
var ray := RayCast3D.new()
var stamina := 1.0
var winded := false
var running := false
var speed_scale := 1.0  # below 1 when something drags at you
var frozen := false     # reading roots you to the spot
var bob := 0.0
var step_time := 0.0

func _ready() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.3
	shape.shape.height = 1.7
	shape.position.y = 0.85
	add_child(shape)
	cam.position.y = 1.6
	cam.fov = 72
	cam.current = true
	add_child(cam)
	torch.spot_range = 11
	torch.spot_angle = 28
	torch.light_energy = 1.8
	cam.add_child(torch)
	# Walls (layer 1) block the ray; usable things sit on layer 1 or 2.
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 3
	ray.collide_with_areas = true
	ray.add_exception(self)
	cam.add_child(ray)

func look(relative: Vector2) -> void:
	rotate_y(-relative.x * 0.0025)
	cam.rotation.x = clampf(cam.rotation.x - relative.y * 0.0025, -1.4, 1.4)

func aimed() -> Interactable:
	ray.force_raycast_update()
	return ray.get_collider() as Interactable

# Spends or restores stamina and says whether this tick is a sprint.
func sprint(wanted: bool, delta: float) -> bool:
	var running := wanted and not winded and stamina > 0.0
	stamina = clampf(stamina + (-DRAIN if running else RECOVER) * delta, 0.0, 1.0)
	if stamina == 0.0:
		winded = true
	elif stamina >= REST:
		winded = false
	return running

func move(delta: float) -> void:
	var dir := Vector3.ZERO
	if not frozen:
		var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		var z := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		dir = (basis * Vector3(x, 0, z)).normalized()
	running = sprint(dir != Vector3.ZERO and Input.is_physical_key_pressed(KEY_SHIFT), delta)
	var wanted := dir * (SPRINT if running else WALK) * speed_scale
	velocity = Vector3.ZERO if frozen else velocity.move_toward(wanted, (ACCEL if dir != Vector3.ZERO else DECEL) * delta)
	move_and_slide()
	# Head bob while walking, slow breathing when still.
	var pace := 13.0 if running else 9.0
	bob += delta * (pace if dir != Vector3.ZERO else 1.6)
	cam.position.y = 1.6 + sin(bob) * (0.035 if dir != Vector3.ZERO else 0.008)
	step_time -= delta
	if dir != Vector3.ZERO and step_time <= 0:
		stepped.emit()
		step_time = 0.38 if running else 0.55
