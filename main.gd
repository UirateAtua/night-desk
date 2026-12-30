extends Node3D
# The opening of Night Desk: answer, redraw, take the stair key, get out.


var level: Level
var slots := {}  # "A", "B" -> grid cell
var env: Environment
var room_id := ""
var flags := {}
var pencil := false
var anim: AnimationPlayer
var exit_door: Node3D
var exit_body: Node3D
var bob := 0.0
var reverb := AudioEffectReverb.new()
var player: CharacterBody3D
var cam: Camera3D
var torch: SpotLight3D
var enemy: Node3D
var walls := {}  # id -> {body, drawn}
var lines := 0
var state := "calm"  # calm, hunted, caught, escaped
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
	LevelBuilder.sharpen(self)
	fire("start")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# A pencil wall is a thin slab across whichever way the passage runs.
func _wall(c: Vector2i) -> Node3D:
	var across := level.at(c + Vector2i.LEFT) != "#"
	var size := Vector3(0.25, LevelBuilder.H, Level.CELL) if across else Vector3(Level.CELL, LevelBuilder.H, 0.25)
	return LevelBuilder.box(self, level.center(c) + Vector3(0, LevelBuilder.H / 2, 0), size, "paper")

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	if level.scene != "":
		add_child(load(level.scene).instantiate())  # baked and hand-tuned
	else:
		LevelBuilder.build(level, self)
	for room in level.rooms:
		_dust(room)
	if level.items.has("exit"):
		var mid := level.center(level.find(level.items.exit)[0])
		exit_door = Node3D.new()  # hinge
		exit_door.position = mid + Vector3(-Level.CELL / 2 + 0.1, 0, 0.5)
		add_child(exit_door)
		LevelBuilder.model(exit_door, "door_manor", Vector3(0, 0, -0.5), PI / 2, 1.1)
		exit_body = LevelBuilder.box(self, mid + Vector3(-Level.CELL / 2 + 0.1, 1.5, 0), Vector3(0.2, 3, Level.CELL), null)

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
	enemy = LevelBuilder.model(self, "patient", level.center(level.find("E")[0]))
	anim = enemy.find_children("*", "AnimationPlayer", true, false)[0]
	for id in ["idle", "walk"]:
		anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	anim.play("idle")
	enemy.visible = false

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
	if not pencil:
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

func use(item: String) -> void:
	fire("use:" + item)

func fire(on: String) -> void:
	for event in level.matching(on, flags.duplicate()):
		for action in event.do:
			_run(action)

func _run(action: Dictionary) -> void:
	if action.has("set"): flags[action.set] = true
	if action.has("say"): say(action.say)
	if action.has("objective"): objective.text = action.objective
	if action.has("sound"):
		var at = null
		if action.has("at"):
			at = level.center(level.find(action.at)[0]) + Vector3(0, 1, 0)
		_sound(action.sound, false, at)
	if action.has("loop"): _sound(action.loop, true)
	if action.has("stop") and sounds.has(action.stop):
		sounds[action.stop].queue_free()
		sounds.erase(action.stop)
	if action.has("pencil"): pencil = true
	if action.has("punch"): cam.fov = 88  # eased back in _process
	if action.has("wake_enemy"):
		state = "hunted"
		enemy.visible = true
		enemy_delay = action.wake_enemy
	if action.has("open"):
		exit_body.get_child(0).set_deferred("disabled", true)
		create_tween().tween_property(exit_door, "rotation:y", deg_to_rad(95), 0.8)
		_sound("door_clunk")
	if action.has("win"):
		state = "escaped"
		objective.text = action.win

# The usable item in front of the player that has something to do.
func target() -> String:
	if state in ["caught", "escaped"]:
		return ""
	var eye := cam.global_position
	var forward := -cam.global_basis.z
	for item in level.items:
		var at := level.center(level.find(level.items[item])[0]) + Vector3(0, 0.95, 0)
		if item == "exit":
			at.x -= Level.CELL / 2 - 0.15
		var to := at - eye
		if to.length() < 2.4 and forward.dot(to.normalized()) > 0.75 and not level.matching("use:" + item, flags).is_empty():
			return item
	return ""

func interact() -> void:
	var item := target()
	if item != "":
		use(item)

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
				if pencil: set_plan(not plan_open)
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
		if anim.current_animation != "walk":
			anim.play("walk")
		enemy.look_at(goal, Vector3.UP, true)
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
	for lamp in get_tree().get_nodes_in_group("lamp"):
		var chance: float = lamp.get_meta("flicker")
		if chance > 0:
			lamp.light_energy = lamp.get_meta("base") * (0.15 if randf() < chance else 1.0)
	say_time -= delta
	if say_time <= 0:
		subtitle.text = say_queue.pop_front() if not say_queue.is_empty() else ""
		say_time = 3.2
	var t := target()
	prompt.text = "" if plan_open else {"phone": "[E] Answer", "key": "[E] Take key", "exit": "[E] Open door"}.get(t, "[E] Use" if t != "" else "")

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
