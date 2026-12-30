extends Node3D
# The opening of Night Desk: answer, redraw, take the stair key, get out.

const H := 3.0

var level: Level
var slots := {}  # "A", "B" -> grid cell
var phone_pos: Vector3
var key_pos: Vector3
var exit_pos: Vector3
var env: Environment
var room_id := ""
var lamps: Array = []  # [light, base energy, flicker chance]
var materials := {}
var bob := 0.0
var reverb := AudioEffectReverb.new()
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
	level = Level.read("res://levels/opening.json")
	for problem in Lint.errors(level):
		push_error("level: " + problem)
	var cells := level.find("A") + level.find("b")
	for i in cells.size():
		slots["AB"[i]] = cells[i]
	var bus := AudioServer.get_bus_index("World")
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "World")
	else:
		AudioServer.remove_bus_effect(bus, 0)
	AudioServer.add_bus_effect(bus, reverb)
	_build_world()
	_build_player()
	_build_enemy()
	_build_ui()
	for id in slots:
		walls[id] = {"body": _wall(slots[id]), "drawn": false}
		_set_wall(id, level.at(slots[id]) == "A")
	_sound("phone_ring", true)
	objective.text = "Answer the phone."
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# A look is a texture name, a plain Color, or "#rrggbb" for a glowing surface.
func _mat(look) -> StandardMaterial3D:
	if materials.has(look):
		return materials[look]
	var m := StandardMaterial3D.new()
	m.roughness = 0.95
	if look is Color:
		m.albedo_color = look
	elif look.begins_with("#"):
		m.albedo_color = Color(look)
		m.emission_enabled = true
		m.emission = Color(look)
	else:
		m.albedo_texture = load("res://textures/%s.png" % look)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.5, 0.5, 0.5)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	materials[look] = m
	return m

func _box(r: Rect2, y: float, height: float, look, solid := true) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.position = Vector3(r.get_center().x, y + height / 2, r.get_center().y)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(r.size.x, height, r.size.y)
	mesh.mesh = box
	mesh.material_override = _mat(look)
	body.add_child(mesh)
	if solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = box.size
		body.add_child(shape)
	add_child(body)
	return body

# A pencil wall is a thin slab across whichever way the passage runs.
func _wall(c: Vector2i) -> Node3D:
	var p := level.center(c)
	var across := level.at(c + Vector2i.LEFT) != "#"
	var size := Vector2(0.25, Level.CELL) if across else Vector2(Level.CELL, 0.25)
	return _box(Rect2(Vector2(p.x, p.z) - size / 2, size), 0, H, "paper")

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var k := Level.CELL
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if level.at(c) == "#":
				continue
			var room := level.room_at(c)
			var look: Dictionary = level.presets[room.get("preset", "hallway_dim")]
			_box(Rect2(x * k, y * k, k, k), -0.2, 0.2, look.floor)
			_box(Rect2(x * k, y * k, k, k), H, 0.2, "ceiling", false)
			var paint: String = look.wall
			if level.at(c + Vector2i.LEFT) == "#": _box(Rect2(x * k - 0.2, y * k, 0.2, k), 0, H, paint)
			if level.at(c + Vector2i.RIGHT) == "#": _box(Rect2((x + 1) * k, y * k, 0.2, k), 0, H, paint)
			if level.at(c + Vector2i.UP) == "#": _box(Rect2(x * k, y * k - 0.2, k, 0.2), 0, H, paint)
			if level.at(c + Vector2i.DOWN) == "#": _box(Rect2(x * k, (y + 1) * k, k, 0.2), 0, H, paint)
	for room in level.rooms:
		var look: Dictionary = level.presets[room.preset]
		for cell in room.lights:
			var at := level.center(Vector2i(cell[0], cell[1])) + Vector3(0, 2.6, 0)
			lamps.append([_light(at, Color(look.light), look.energy, 6), look.energy, look.flicker])
			_box(Rect2(at.x - 0.35, at.z - 0.1, 0.7, 0.2), H - 0.08, 0.06, "#" + look.light, false)
		_dust(room)
	_furnish()

func _furnish() -> void:
	var wood := "wood"
	var desk := level.center(level.find("T")[0])
	_prop(desk, Vector3(0, 0, 0), Vector3(1.6, 0.85, 0.8), wood, true)
	_prop(desk, Vector3(0.2, 0.85, 0.1), Vector3(0.35, 0.14, 0.25), "#4a1210")
	_prop(desk, Vector3(0.6, 0.85, -0.2), Vector3(0.15, 0.45, 0.15), "#ffd27a")
	_light(desk + Vector3(0.6, 1.5, 0), Color(1.0, 0.65, 0.3), 1.0, 5)
	phone_pos = desk + Vector3(0.2, 0.95, 0.1)
	var table := level.center(level.find("K")[0])
	_prop(table, Vector3(0.5, 0, 0), Vector3(0.7, 0.8, 1.0), wood, true)
	_prop(table, Vector3(0.4, 0.8, 0), Vector3(0.25, 0.06, 0.12), "#ffd27a")
	key_pos = table + Vector3(0.4, 0.9, 0)
	var door := level.center(level.find("X")[0]) - Vector3(Level.CELL / 2, 0, 0)
	_prop(door, Vector3(0.05, 0, 0), Vector3(0.08, 2.2, 1.4), "rust")
	_prop(door, Vector3(0.08, 2.35, 0), Vector3(0.05, 0.18, 0.5), "#8c1d14")
	_light(door + Vector3(0.6, 2.4, 0), Color(1.0, 0.1, 0.05), 0.8, 4)
	exit_pos = door + Vector3(0.1, 1.0, 0)
	for prop in level.props:
		var at := level.center(Vector2i(prop.cell[0], prop.cell[1]))
		var turn: float = Kit.SIDES[prop.side]
		for part in Kit.PROPS[prop.id]:
			var size: Vector3 = part[1].rotated(Vector3.UP, turn).abs()
			_prop(at, part[0].rotated(Vector3.UP, turn), size, part[2], part[3])

# size is width, height, depth; offset is from the cell centre to the prop's base.
func _prop(base: Vector3, offset: Vector3, size: Vector3, look, solid := false) -> void:
	var p := base + offset
	_box(Rect2(p.x - size.x / 2, p.z - size.z / 2, size.x, size.z), p.y, size.y, look, solid)

func _dust(room: Dictionary) -> void:
	var r: Array = room.rect
	var dust := CPUParticles3D.new()
	dust.amount = 8 * r[2] * r[3]
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(r[2], 1.3, r[3])
	dust.gravity = Vector3(0, -0.01, 0)
	dust.initial_velocity_max = 0.04
	dust.spread = 180
	var speck := QuadMesh.new()
	speck.size = Vector2(0.008, 0.008)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.48, 0.4)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	speck.material = m
	dust.mesh = speck
	dust.position = Vector3((r[0] + r[2] / 2.0) * Level.CELL, 1.4, (r[1] + r[3] / 2.0) * Level.CELL)
	add_child(dust)

func _light(pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	return l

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
	cam.current = true
	player.add_child(cam)
	torch = SpotLight3D.new()
	torch.spot_range = 11
	torch.spot_angle = 28
	torch.light_energy = 1.8
	cam.add_child(torch)
	player.position = level.center(level.find("P")[0]) + Vector3(0, 0.05, 0)
	player.rotation.y = deg_to_rad(-15)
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
		eye.material_override = _mat("#e8e8cc")
		enemy.add_child(eye)
	enemy.position = level.center(level.find("E")[0])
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
	var filter := CanvasLayer.new()
	var screen := ColorRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = ShaderMaterial.new()
	screen.material.shader = preload("res://post.gdshader")
	filter.add_child(screen)
	add_child(filter)
	var layer := CanvasLayer.new()
	layer.layer = 2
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

func _to_plan(cells: Vector2) -> Vector2:
	var grid := Vector2(level.grid[0].length(), level.grid.size())
	return plan.size / 2 + (cells - grid / 2) * minf(plan.size.x / (grid.x + 2), plan.size.y / (grid.y + 3))

func _plan_rect(c: Vector2i) -> Rect2:
	return Rect2(_to_plan(c), _to_plan(c + Vector2i.ONE) - _to_plan(c))

func _draw_plan() -> void:
	var font := ThemeDB.fallback_font
	plan.draw_rect(Rect2(Vector2.ZERO, plan.size), Color(0.85, 0.82, 0.7, 0.94))
	for y in level.grid.size():
		for x in level.grid[y].length():
			if level.at(Vector2i(x, y)) != "#":
				plan.draw_rect(_plan_rect(Vector2i(x, y)), Color(0.72, 0.7, 0.6))
	for id in walls:
		var r := _plan_rect(slots[id]).grow(-8)
		plan.draw_rect(r, Color(0.1, 0.12, 0.2) if walls[id].drawn else Color(0.2, 0.3, 0.7), walls[id].drawn, -1.0 if walls[id].drawn else 3.0)
	plan.draw_circle(_to_plan(Vector2(player.position.x, player.position.z) / Level.CELL), 7, Color(0.7, 0.1, 0.1))
	plan.draw_string(font, Vector2(30, 40), "PENCIL LINES: %d" % lines, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.BLACK)
	plan.draw_string(font, Vector2(30, plan.size.y - 30), "Click a blue or black square to draw or erase it.   Q closes.", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.BLACK)

func _plan_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id in walls:
			if _plan_rect(slots[id]).has_point(event.position):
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
		var blocked: bool = level.cell_of(player.position) == slots[id]
		blocked = blocked or (enemy.visible and level.cell_of(enemy.position) == slots[id])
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
	p.bus = "World"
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
	_sound("knock", false, level.center(level.find("E")[0]) + Vector3(0, 1, 0))
	_sound("scare_stinger")
	cam.fov = 88  # punch, eased back in _process
	say(["Two knocks. Behind you.", "FOREMAN: Don't run past her door. Draw it shut."])
	objective.text = "Get back to the exit in reception."

func target() -> String:
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	for item in [["phone", phone_pos], ["key", key_pos], ["exit", exit_pos]]:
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
	# Head bob while walking, slow breathing when still.
	bob += delta * (9.0 if dir != Vector3.ZERO else 1.6)
	cam.position.y = 1.6 + sin(bob) * (0.035 if dir != Vector3.ZERO else 0.008)
	step_time -= delta
	if dir != Vector3.ZERO and step_time <= 0:
		_sound("footstep_tile")
		step_time = 0.55
	if state == "hunted":
		_hunt(delta)

func _hunt(delta: float) -> void:
	var here := Vector3(player.position.x, 0, player.position.z)
	enemy_delay -= delta
	if enemy_delay > 0:
		return
	var blocked := []
	for id in walls:
		if walls[id].drawn:
			blocked.append(slots[id])
	var from := level.cell_of(enemy.position)
	var to := level.cell_of(here)
	var route := level.path(from, to, blocked)
	var goal := here
	if from != to:
		if route.is_empty():
			# A pencil wall holds her only for a while: she rubs it out.
			rub_time -= delta
			if rub_time <= 0:
				for id in walls:
					if walls[id].drawn:
						_set_wall(id, false)
						_sound("pencil_erase", false, enemy.position)
			return
		goal = level.center(route[0])
	if goal.distance_to(enemy.position) > 0.01:
		enemy.look_at(goal)
		enemy.position = enemy.position.move_toward(goal, 2.7 * delta)
	enemy_step_time -= delta
	if enemy_step_time <= 0:
		_sound("enemy_step", false, enemy.position)
		enemy_step_time = 0.45
	if enemy.position.distance_to(here) < 0.8:
		state = "caught"
		_sound("caught")
		objective.text = "She has you.  R to try again."

func _process(delta: float) -> void:
	var room := level.room_at(level.cell_of(player.position))
	if not room.is_empty() and room.id != room_id:
		_enter_room(room)
	cam.fov = lerpf(cam.fov, 72.0, minf(delta * 3.0, 1.0))
	for lamp in lamps:
		if lamp[2] > 0:
			lamp[0].light_energy = lamp[1] * (0.15 if randf() < lamp[2] else 1.0)
	say_time -= delta
	if say_time <= 0:
		subtitle.text = say_queue.pop_front() if not say_queue.is_empty() else ""
		say_time = 3.2
	var t := target()
	prompt.text = "" if plan_open else {"phone": "[E] Answer", "key": "[E] Take key", "exit": "[E] Open door"}.get(t, "")

func _enter_room(room: Dictionary) -> void:
	room_id = room.id
	var look: Dictionary = level.presets[room.preset]
	env.fog_light_color = Color(look.fog)
	env.fog_density = look.fog_density
	env.ambient_light_color = Color(look.ambient)
	env.ambient_light_energy = look.ambient_energy
	reverb.room_size = look.reverb
	reverb.wet = look.reverb * 0.3
	if sounds.has("room"):
		sounds["room"].queue_free()
	_sound(room.sound, true)
	sounds["room"] = sounds[room.sound]
