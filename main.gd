extends Node3D
# The opening of Night Desk: answer, redraw, take the stair key, get out.

const H := 3.0
# Walkable floor, in metres on the X/Z plane.
const ROOMS := [Rect2(-4, -4, 8, 8), Rect2(4, -1, 14, 2), Rect2(18, -3, 5, 6), Rect2(10, -5, 2, 4)]
# Pencil walls you can draw or erase. A: reception doorway. B: her doorway.
const SLOTS := {"A": Rect2(4.0, -1, 0.25, 2), "B": Rect2(10, -1.25, 2, 0.25)}
const PHONE := Vector3(-1.0, 0.95, -1.6)
const KEY := Vector3(21.8, 0.9, 0)
const EXIT := Vector3(-3.9, 1.0, 0)

var player: CharacterBody3D
var cam: Camera3D
var torch: SpotLight3D
var enemy: Node3D
var walls := {}  # id -> {body, drawn}
var lines := 0
var state := "ringing"  # ringing, survey, hunted, caught, escaped
var plan_open := false
var enemy_delay := 0.0
var rub_time := 0.0
var trail: Array[Vector3] = []
var say_queue: Array = []
var say_time := 0.0
var step_time := 0.0
var enemy_step_time := 0.0
var subtitle: Label
var prompt: Label
var objective: Label
var plan: Control
var sounds := {}

func _ready() -> void:
	_build_world()
	_build_player()
	_build_enemy()
	_build_ui()
	for id in SLOTS:
		walls[id] = {"body": _box(SLOTS[id], 0, H, Color(0.55, 0.52, 0.42)), "drawn": false}
	_set_wall("A", true)
	_set_wall("B", false)
	_sound("ambient_drone", true)
	_sound("phone_ring", true)
	objective.text = "Answer the phone."
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	if glow:
		m.emission_enabled = true
		m.emission = color
	return m

func _box(r: Rect2, y: float, height: float, color: Color, solid := true, glow := false) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.position = Vector3(r.get_center().x, y + height / 2, r.get_center().y)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(r.size.x, height, r.size.y)
	mesh.mesh = box
	mesh.material_override = _mat(color, glow)
	body.add_child(mesh)
	if solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box.size
		body.add_child(shape)
	add_child(body)
	return body

func is_floor(p: Vector2) -> bool:
	return ROOMS.any(func(r): return r.has_point(p))

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.3, 0.4)
	env.ambient_light_energy = 0.25
	env.fog_enabled = true
	env.fog_light_color = Color(0.01, 0.015, 0.02)
	env.fog_density = 0.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Floor and ceiling tiles; a wall goes on every edge that borders solid ground.
	for x in range(-4, 23):
		for z in range(-5, 4):
			var c := Vector2(x + 0.5, z + 0.5)
			if not is_floor(c):
				continue
			var shade := 0.16 if (x + z) % 2 == 0 else 0.13
			_box(Rect2(x, z, 1, 1), -0.2, 0.2, Color(shade, shade, shade * 0.9))
			_box(Rect2(x, z, 1, 1), H, 0.2, Color(0.1, 0.1, 0.1), false)
			var paint := Color(0.2, 0.27, 0.24) if x < 4 else Color(0.27, 0.25, 0.2)
			if not is_floor(c + Vector2.LEFT): _box(Rect2(x - 0.2, z, 0.2, 1), 0, H, paint)
			if not is_floor(c + Vector2.RIGHT): _box(Rect2(x + 1, z, 0.2, 1), 0, H, paint)
			if not is_floor(c + Vector2.UP): _box(Rect2(x, z - 0.2, 1, 0.2), 0, H, paint)
			if not is_floor(c + Vector2.DOWN): _box(Rect2(x, z + 1, 1, 0.2), 0, H, paint)
	var wood := Color(0.24, 0.14, 0.08)
	_box(Rect2(-2.2, -2.2, 2.4, 1.0), 0, 0.85, wood)  # desk
	_box(Rect2(-1.2, -1.75, 0.35, 0.25), 0.85, 0.14, Color(0.5, 0.05, 0.04), false)  # phone
	_box(Rect2(-1.9, -1.9, 0.4, 0.3), 0.86, 0.01, Color(0.75, 0.72, 0.6), false)  # paperwork
	_box(Rect2(-0.5, -2.0, 0.15, 0.15), 0.85, 0.45, Color(1.0, 0.7, 0.35), false, true)  # lamp
	for i in 4:
		_box(Rect2(-3.9, 1.2 + i * 0.65, 0.6, 0.6), 0, 1.9, Color(0.17, 0.2, 0.2))  # lockers
	_box(Rect2(-4.0, -0.7, 0.08, 1.4), 0, 2.2, Color(0.1, 0.07, 0.05), false)  # exit door
	_box(Rect2(-3.95, -0.25, 0.05, 0.5), 2.35, 0.18, Color(0.9, 0.1, 0.05), false, true)
	_box(Rect2(21.6, -0.5, 0.7, 1.0), 0, 0.8, wood)  # records table
	_box(Rect2(21.7, -0.1, 0.25, 0.12), 0.8, 0.06, Color(1.0, 0.8, 0.2), false, true)  # key
	_light(Vector3(-0.4, 1.5, -1.7), Color(1.0, 0.65, 0.3), 1.6, 6)
	_light(Vector3(-3.4, 2.4, 0), Color(1.0, 0.1, 0.05), 0.8, 4)
	_light(Vector3(12.5, 2.8, 0), Color(0.6, 0.75, 0.7), 0.6, 5)
	_light(Vector3(20.5, 2.6, 0), Color(0.7, 0.7, 0.55), 1.0, 6)

func _light(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)

func _build_player() -> void:
	player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.3
	shape.shape.height = 1.7
	shape.position.y = 0.85
	player.add_child(shape)
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 72
	player.add_child(cam)
	torch = SpotLight3D.new()
	torch.spot_range = 11
	torch.spot_angle = 28
	torch.light_energy = 1.8
	cam.add_child(torch)
	player.position = Vector3(1.0, 0.05, 0.8)
	player.rotation.y = deg_to_rad(40)
	add_child(player)
	# Low internal resolution for a grainy, old-console picture.
	get_viewport().scaling_3d_scale = 0.4

func _build_enemy() -> void:
	enemy = Node3D.new()
	var dark := _mat(Color(0.015, 0.015, 0.02))
	for part in [[Vector3(0, 0.95, 0), Vector3(0.42, 1.5, 0.25)], [Vector3(0.08, 1.9, 0), Vector3(0.26, 0.34, 0.26)],
			[Vector3(-0.32, 0.85, 0), Vector3(0.09, 1.35, 0.09)], [Vector3(0.32, 0.85, 0), Vector3(0.09, 1.35, 0.09)]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[1]
		mesh.mesh = box
		mesh.position = part[0]
		mesh.material_override = dark
		enemy.add_child(mesh)
	for x in [0.02, 0.14]:
		var eye := MeshInstance3D.new()
		eye.mesh = SphereMesh.new()
		eye.mesh.radius = 0.018
		eye.mesh.height = 0.036
		eye.position = Vector3(x, 1.93, -0.14)
		eye.material_override = _mat(Color(0.9, 0.9, 0.8), true)
		enemy.add_child(eye)
	enemy.position = Vector3(11, 0, -4.3)
	enemy.rotation.y = PI
	enemy.visible = false
	add_child(enemy)

func _label(size: int, preset: int, offset: float) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.set_anchors_and_offsets_preset(preset)
	l.offset_top += offset
	l.offset_bottom += offset
	return l

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	objective = _label(20, Control.PRESET_TOP_WIDE, 16)
	prompt = _label(22, Control.PRESET_CENTER, 50)
	prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	subtitle = _label(26, Control.PRESET_BOTTOM_WIDE, -90)
	plan = Control.new()
	plan.set_anchors_preset(Control.PRESET_FULL_RECT)
	plan.visible = false
	plan.draw.connect(_draw_plan)
	plan.gui_input.connect(_plan_input)
	for n in [plan, objective, prompt, subtitle]:
		layer.add_child(n)

func _to_plan(p: Vector2) -> Vector2:
	return plan.size / 2 + (p - Vector2(9.5, -1)) * minf(plan.size.x / 32.0, plan.size.y / 16.0)

func _plan_rect(r: Rect2) -> Rect2:
	return Rect2(_to_plan(r.position), _to_plan(r.end) - _to_plan(r.position))

func _draw_plan() -> void:
	var font := ThemeDB.fallback_font
	plan.draw_rect(Rect2(Vector2.ZERO, plan.size), Color(0.85, 0.82, 0.7, 0.94))
	for r in ROOMS:
		plan.draw_rect(_plan_rect(r), Color(0.72, 0.7, 0.6))
	for id in walls:
		var r := _plan_rect(SLOTS[id]).grow(5)
		plan.draw_rect(r, Color(0.1, 0.12, 0.2) if walls[id].drawn else Color(0.2, 0.3, 0.7), walls[id].drawn, -1.0 if walls[id].drawn else 2.0)
	var me := Vector2(player.position.x, player.position.z)
	plan.draw_circle(_to_plan(me), 7, Color(0.7, 0.1, 0.1))
	plan.draw_string(font, Vector2(30, 40), "PENCIL LINES: %d" % lines, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.BLACK)
	plan.draw_string(font, Vector2(30, plan.size.y - 30), "Click a blue or black line to draw or erase it.   Q closes.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.BLACK)

func _plan_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id in walls:
			if _plan_rect(SLOTS[id]).grow(24).has_point(event.position):
				toggle_wall(id)
				return

func _set_wall(id: String, drawn: bool) -> void:
	walls[id].drawn = drawn
	var body: StaticBody3D = walls[id].body
	body.visible = drawn
	body.get_child(1).set_deferred("disabled", not drawn)

func toggle_wall(id: String) -> bool:
	if state == "ringing":
		return false
	if walls[id].drawn:
		_set_wall(id, false)
		lines += 1
		_sound("pencil_erase")
	else:
		var zone: Rect2 = SLOTS[id].grow(0.35)
		var blocked := zone.has_point(Vector2(player.position.x, player.position.z))
		blocked = blocked or (enemy.visible and zone.has_point(Vector2(enemy.position.x, enemy.position.z)))
		if lines == 0 or blocked:
			say(["No line left." if lines == 0 else "Someone is standing on the line."])
			return false
		lines -= 1
		_set_wall(id, true)
		rub_time = 8.0
		_sound("pencil_draw")
	_sound("wall_grind")
	plan.queue_redraw()
	return true

func say(text: Array) -> void:
	say_queue = text.duplicate()
	say_time = 0.0

func _sound(id: String, loop := false, at = null) -> void:
	var p: Node = AudioStreamPlayer.new() if at == null else AudioStreamPlayer3D.new()
	var stream: AudioStreamWAV = load("res://audio/%s.wav" % id).duplicate()
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
		sounds[id] = p
	else:
		p.finished.connect(p.queue_free)
	p.stream = stream
	add_child(p)
	if at != null:
		p.position = at
	p.play()

func answer_phone() -> void:
	state = "survey"
	sounds["phone_ring"].queue_free()
	_sound("radio_click")
	say(["FOREMAN: You picked up? That line's dead.",
		"FOREMAN: Stair key's in records. Get it and get out.",
		"FOREMAN: Door's bricked on your plan? Rub it out. (Q)"])
	objective.text = "Get the stair key from records."

func take_key() -> void:
	state = "hunted"
	enemy.visible = true
	enemy_delay = 4.0
	_sound("knock", false, Vector3(11, 1, -4))
	_sound("scare_stinger")
	say(["Two knocks. Behind you.", "FOREMAN: Don't run past her door. Draw it shut."])
	objective.text = "Get back to the exit in reception."

func target() -> String:
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	for item in [["phone", PHONE], ["key", KEY], ["exit", EXIT]]:
		var to: Vector3 = item[1] - eye
		if to.length() < 2.4 and forward.dot(to.normalized()) > 0.8:
			if (item[0] == "phone" and state == "ringing") or (item[0] == "key" and state == "survey") or item[0] == "exit":
				return item[0]
	return ""

func interact() -> void:
	match target():
		"phone": answer_phone()
		"key": take_key()
		"exit":
			if state == "hunted":
				state = "escaped"
				_sound("door_clunk")
				objective.text = "You got out.  R to play again."
			else:
				say(["Locked. The stair key is in records."])

func set_plan(open: bool) -> void:
	plan_open = open
	plan.visible = open
	plan.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * 0.0025)
		cam.rotation.x = clampf(cam.rotation.x - event.relative.y * 0.0025, -1.4, 1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: get_tree().reload_current_scene()
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_Q:
				if state in ["survey", "hunted"]: set_plan(not plan_open)
			KEY_E:
				if not plan_open: interact()
			KEY_F: torch.visible = not torch.visible
	if event is InputEventMouseButton and event.pressed and not plan_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	if state in ["caught", "escaped"]:
		if plan_open: set_plan(false)
		return
	var dir := Vector3.ZERO
	if not plan_open:  # reading the plan roots you to the spot
		var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		var z := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		dir = (player.basis * Vector3(x, 0, z)).normalized()
	player.velocity = dir * (3.6 if Input.is_physical_key_pressed(KEY_SHIFT) else 2.3)
	player.move_and_slide()
	step_time -= delta
	if dir != Vector3.ZERO and step_time <= 0:
		_sound("footstep_tile")
		step_time = 0.55
	if state == "hunted":
		_hunt(delta)

func _clear_line(a: Vector3, b: Vector3) -> bool:
	# Sample the path so she never cuts through rock or a drawn wall.
	var from := Vector2(a.x, a.z)
	var to := Vector2(b.x, b.z)
	for i in range(int(from.distance_to(to) / 0.15) + 1):
		var p := from.move_toward(to, i * 0.15)
		if not is_floor(p):
			return false
		for id in walls:
			if walls[id].drawn and SLOTS[id].grow(0.1).has_point(p):
				return false
	return true

func _hunt(delta: float) -> void:
	var here := Vector3(player.position.x, 0, player.position.z)
	if trail.is_empty() or trail[-1].distance_to(here) > 0.5:
		trail.append(here)
	enemy_delay -= delta
	if enemy_delay > 0:
		return
	# A pencil wall holds her only for a while: she rubs it out.
	if walls["A"].drawn or walls["B"].drawn:
		rub_time -= delta
		if rub_time <= 0:
			for id in walls:
				if walls[id].drawn:
					_set_wall(id, false)
					_sound("pencil_erase", false, enemy.position)
	var goal = null
	if _clear_line(enemy.position, here):
		goal = here
	else:  # follow the newest point of your trail she can reach
		for i in range(trail.size() - 1, -1, -1):
			if trail[i].distance_to(enemy.position) > 0.3 and _clear_line(enemy.position, trail[i]):
				goal = trail[i]
				break
	if goal == null and enemy.position.z < -0.3:
		goal = Vector3(11, 0, -0.2)  # out of her room
	if goal != null and _clear_line(enemy.position, goal):
		enemy.look_at(goal)
		enemy.position = enemy.position.move_toward(goal, 2.7 * delta)
		enemy_step_time -= delta
		if enemy_step_time <= 0:
			_sound("enemy_step", false, enemy.position)
			enemy_step_time = 0.45
	if enemy.position.distance_to(here) < 0.7:
		state = "caught"
		_sound("caught")
		objective.text = "She has you.  R to try again."

func _process(delta: float) -> void:
	say_time -= delta
	if say_time <= 0:
		subtitle.text = say_queue.pop_front() if not say_queue.is_empty() else ""
		say_time = 3.2
	var t := target()
	prompt.text = "" if plan_open else {"phone": "[E] Answer", "key": "[E] Take key", "exit": "[E] Open door"}.get(t, "")
