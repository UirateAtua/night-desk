extends "res://rescue/cave.gd"
# S8: the walk in. Whiteout, wind that shoves, a compass, a call on the radio
# and the last team's tracks. Your own footprints fill in behind you.

const MOUTH := Vector3(45, 0, -55)  # bearing 040, about 70 m
const EDGE := 95.0
const PRINT_LIFE := 20.0

var wind_clock := 0.0
var prints: Array = []   # {node, left}
var last_print := Vector3.ZERO
var snow := CPUParticles3D.new()
var entering := false

func _ready() -> void:
	get_node("/root/PostFX").set_narrow(0.0)
	get_node("/root/PostFX").set_threat(0.0, true)
	add_child(thing)  # never wakes out here
	_build_field()
	player = Player.new()
	player.position = Vector3(0, 0.05, 0)
	player.rotation.y = -deg_to_rad(40)
	add_child(player)
	player.stepped.connect(play.bind("step_snow", null, -6.0))
	add_child(radio)
	_build_ui()
	breathing = play("mask_breath", null, -24.0, 1.0, true)
	play("wind", null, -4.0, 1.0, true)
	play("snow_gear", null, -14.0, 1.0, true)
	aim = "Find the survivors. The call comes from a cave, bearing 040."
	say("Base: the cave is north-east of you. The last team left tracks. (Radio: scroll or Z / X)", 9.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _build_field() -> void:
	var look: Dictionary = level_look()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(look.fog)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(look.ambient)
	env.ambient_light_energy = look.ambient_energy
	env.fog_enabled = true
	env.fog_light_color = Color(look.fog)
	env.fog_density = 0.13
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(220, 220)
	ground.mesh.subdivide_width = 110
	ground.mesh.subdivide_depth = 110
	ground.material_override = LevelBuilder.material("snow")
	add_child(ground)
	LevelBuilder.box(self, Vector3(0, -0.5, 0), Vector3(220, 1, 220), null)
	_scenery()
	# The last team's tracks wander toward it, and are gone for the last stretch.
	var step := MOUTH.normalized()
	var side := (-step).cross(Vector3.UP)
	for i in 80:
		var along := i * 0.75
		var off := side * (sin(along * 0.11) * 4.0 + (0.18 if i % 2 == 0 else -0.18))
		if fmod(along, 17.0) < 13.0:
			_print(step * along + off)
	snow.amount = 900
	snow.lifetime = 1.6
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(11, 3, 11)
	snow.direction = Vector3(1, -0.15, 0.35)
	snow.spread = 8.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 6.0
	snow.initial_velocity_max = 10.0
	var flake := QuadMesh.new()
	flake.size = Vector2(0.035, 0.035)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.material = white
	snow.mesh = flake
	add_child(snow)
	snow.set_meta("keep", true)

func _solid(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	LevelBuilder.box(self, at + Vector3(0, size.y / 2, 0), size, null).rotation.y = yaw

func _rock(id: String, at: Vector3, size: float, yaw: float) -> Node3D:
	var node := Prop.place(self, id, at, size, yaw, true)
	if id in ["massif", "maze"]:  # no textures of their own
		Prop.paint(node, LevelBuilder.material("rock"))
	return node

func _scenery() -> void:
	# Where you left the road: your truck, the team's carrier, a buried wreck.
	Prop.place(self, "ranger", Vector3(-3.5, 0, 2.5), 4.8, 0.5, true)
	_solid(Vector3(-3.5, 0, 2.5), Vector3(2.2, 1.6, 4.6), 0.5)
	Prop.place(self, "humvee", Vector3(5.5, -0.25, 1.0), 4.6, -0.9, true)
	_solid(Vector3(5.5, 0, 1.0), Vector3(2.2, 1.8, 4.4), -0.9)
	var wreck := Prop.place(self, "car", Vector3(16, -0.9, -24), 4.4, 2.0, true)
	wreck.rotation.z = 0.3
	Prop.place(self, "body", Vector3(-1.6, 0, 0.8), 1.8, 2.4)  # the man from base who sees you off
	Prop.place(self, "medkit", Vector3(-1.8, 0, 2.0), 0.4, 0.3, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	for i in 45:
		var at := Vector3(rng.randf_range(-60, 70), 0, rng.randf_range(-85, 30))
		if at.length() > 10.0 and at.distance_to(MOUTH) > 12.0:
			Prop.place(self, "snowtree", at, rng.randf_range(2.8, 4.5), rng.randf() * TAU)
			_solid(at, Vector3(0.4, 2.0, 0.4))
	for i in 22:  # rocks to lose your way between
		var at := Vector3(rng.randf_range(-60, 70), -0.3, rng.randf_range(-85, 30))
		if at.length() > 10.0 and at.distance_to(MOUTH) > 12.0:
			_rock("cave_piece", at, rng.randf_range(2.0, 4.5), rng.randf() * TAU)
			_solid(at, Vector3(1.4, 2.0, 1.4))
	# The mouth: rock heaped round a black way in, and the massif behind it.
	var back := -MOUTH.normalized()
	var side := back.cross(Vector3.UP)
	var face := atan2(back.x, back.z)
	for i in [-2, -1, 1, 2]:
		var at: Vector3 = MOUTH + side * (i * 2.3 + signf(i) * 1.5)
		_rock("cave_piece", at, 4.6 - absi(i) * 0.4, face + i * 0.7)
		_solid(at - back * 0.8, Vector3(2.0, 3.0, 2.0), face)
	_rock("cave_piece", MOUTH - back * 2.0 + Vector3(0, 2.4, 0), 6.0, face)
	for i in 3:
		Prop.place(self, ["icicle_b", "icicle_c", "icicle"][i], MOUTH + side * (i - 1) * 1.2 + back * 0.4 + Vector3(0, 2.0, 0), 1.0, face)
	LevelBuilder.box(self, MOUTH - back * 0.8 + Vector3(0, 1.3, 0), Vector3(2.8, 2.8, 1.0), "#050608", false).rotation.y = face
	_rock("massif", MOUTH - back * 14.0, 16.0, face)
	_rock("maze", MOUTH - back * 9.0 + Vector3(0, 6.0, 0), 20.0, face)
	_horizon()

# Mountains show faintly through the whiteout, so they are left out of the fog.
func _horizon() -> void:
	var far := StandardMaterial3D.new()
	far.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	far.disable_fog = true
	far.albedo_color = Color(level_look().fog).darkened(0.18)
	var names := ["mountain_a", "mountain_b", "mountain_c"]
	for i in 6:
		var a := TAU * i / 6.0
		var node := Prop.place(self, names[i % 3], Vector3(cos(a) * 175, -6, sin(a) * 175), 120.0, a * 2.0, true)
		Prop.paint(node, far)

func level_look() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://levels/presets.json")).blizzard

func _print(at: Vector3) -> Node3D:
	return LevelBuilder.box(self, Vector3(at.x, 0.012, at.z), Vector3(0.16, 0.012, 0.26), "#5d8aa8", false)

func heading() -> int:
	return roundi(fposmod(-rad_to_deg(player.rotation.y), 360.0)) % 360

func _physics_process(delta: float) -> void:
	if state != "play":
		return
	survival.cranking = Input.is_physical_key_pressed(KEY_C)
	survival.step(delta)
	player.frozen = survival.cranking
	player.speed_scale = survival.pace()
	player.move(delta)
	# Gusts shove you off your line.
	wind_clock += delta
	var gust := maxf(0.0, sin(wind_clock * 0.55)) * 0.9
	player.move_and_collide(Vector3(1, 0, 0.35) * gust * delta)
	var flat := Vector2(player.position.x, player.position.z).limit_length(EDGE)
	player.position = Vector3(flat.x, player.position.y, flat.y)
	snow.position = player.position + Vector3(0, 2, 0)
	_lamp()
	_carry()
	_tracks(delta)
	radio.update(player.cam.global_transform, MOUTH)
	call_wait -= delta
	if call_wait <= 0.0 and radio.clip == "":
		radio.receive({"clip": "call_a" if mimic.sent % 2 == 0 else "call_b", "pitch": 1.0})
		mimic.sent += 1
		call_wait = 8.0
	if survival.dead():
		_end("dead", "YOU FROZE\n" + survival.cause() + "\nR to try again")
	elif not entering and player.position.distance_to(MOUTH) < 3.5:
		entering = true
		get_tree().change_scene_to_file.call_deferred("res://rescue/route.tscn")

func _tracks(delta: float) -> void:
	if player.position.distance_to(last_print) > 0.7:
		last_print = player.position
		prints.append({"node": _print(player.position), "left": PRINT_LIFE})
	for p in prints.duplicate():
		p.left -= delta
		p.node.scale = Vector3.ONE * clampf(p.left / PRINT_LIFE * 2.0, 0.01, 1.0)
		if p.left <= 0.0:
			p.node.queue_free()
			prints.erase(p)

func _area() -> void:
	pass

func _process(delta: float) -> void:
	super(delta)
	if state == "play":
		hud.text += "   COMPASS %03d" % heading()
