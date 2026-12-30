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
var doors := {}  # cell -> Door
var door_wait := 0.0
var reading := false
var wrong := 0         # story steps taken; the building keeps count
var wrong_tape := 0.0  # the least the tape is chewed from now on
var wrong_pitch := 1.0
var note_now := ""     # what the note says now, if it has changed
var tones: Array = []  # the bed and room hums, which sag as things get worse
var heard_step := 0.0  # seconds the room tone stays ducked after her step
var hand := Hand.new()
var breathing: AudioStreamPlayer
var base_fov := 72.0
var punch := 0.0
var focus := 0.0
var sway := FastNoiseLite.new()
var sway_time := 0.0
var lead := 1          # strokes left in the pencil
var passes := 0        # times you have come into the service passage
var lurking := false   # waiting in the alcove
var lurk_time := 0.0
var ambushed := false
var pace := 2.7
var held := false      # she is up against one of your lines
var dread := 0.0       # hidden: how badly your nerve has gone, 0 to 1
var stall := 0.0       # seconds since the story last moved on
var pulse := 0.0
var spell := 0.0       # seconds until the next false alarm may happen
var blackout := 0.0    # seconds the flashlight stays dead
var player: Player
var cam: Camera3D
var enemy: Node3D
var enemy_block: StaticBody3D  # solid only while she stands dormant
var noticed := false
var neck := HeadLook.new()
var watch_time := 0.0
var still_time := 0.0  # how long the player has stood still during the hunt
var last_here := Vector3.ZERO
var visited := {}  # room id -> true
var game_over: CanvasLayer
var hud: CanvasLayer
var walls := {}  # id -> {body, drawn}
var lines := 0
var state := "calm"  # calm, hunted, caught, escaped
var plan_open := false
var enemy_delay := 0.0
var rub_time := 0.0
var say_queue: Array = []
var say_time := 0.0
var enemy_step_time := 0.0
var subtitle: Label
var prompt: Label
var objective: Label
var plan: Control
var note: Label
var note_panel: PanelContainer
var breath: ProgressBar
var sounds := {}
var heart: AudioStreamPlayer  # both silent until she is a danger
var hiss: AudioStreamPlayer
# Decibels. Her steps and the scares sit well above the room tone.
const MIX := {
	"ambient_drone": -8.0, "fluorescent_buzz": -13.0, "pipe_hum": -11.0, "water_drip": 0.0,
	"footstep_tile": -10.0, "enemy_step": 1.0, "knock": 2.0, "scare_stinger": 2.0,
	"pencil_draw": -6.0, "pencil_erase": -6.0, "wall_grind": -9.0, "radio_click": -6.0,
	"phone_ring": -3.0, "door_clunk": -2.0, "caught": 0.0,
}
const LEAD_MAX := 2
const STALL := 45.0  # this long with nothing done starts to tell
const BED := -20.0  # a drone under every room, so silence never goes flat

func _ready() -> void:
	get_node("/root/PostFX").set_narrow(0.0)
	get_node("/root/PostFX").set_threat(0.0, true)  # the filter outlives a restart
	level = Level.read("res://levels/opening.json")
	for problem in Lint.errors(level):
		push_error("level: " + problem)
	var cells := level.find("A") + level.find("b") + level.find("c")
	for i in cells.size():
		slots["ABC"[i]] = cells[i]
	Mix.setup(level)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Hum"), 0.0)
	_build_world()
	_build_player()
	_build_enemy()
	_build_ui()
	for id in slots:
		walls[id] = {"body": _wall(slots[id]), "drawn": false}
		_set_wall(id, level.at(slots[id]) == "A")
	_build_usables()
	LevelBuilder.retro(self)
	var bed: AudioStreamPlayer = _sound("ambient_drone", true)
	bed.volume_db = BED
	bed.bus = "Hum"
	sounds.erase("ambient_drone")  # the bed is never stopped by an event
	tones.append(bed)
	_room_tones()
	breathing = _fear_loop("breath")
	heart = _fear_loop("heartbeat")
	hiss = _fear_loop("static")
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
	player = Player.new()
	player.position = level.center(level.find("P")[0]) + Vector3(0, 0.05, 0)
	player.rotation.y = deg_to_rad(-15)
	add_child(player)
	player.stepped.connect(_sound.bind("footstep_tile"))
	cam = player.cam

# Everything that can be aimed at: the level's items, its doors and its notes.
func _build_usables() -> void:
	var k := Level.CELL
	var boxes := {  # offset from the cell centre, size, prompt
		"phone": [Vector3(0.2, 0.95, 0.1), Vector3(0.6, 0.4, 0.5), "Answer"],
		"key": [Vector3(0.45, 0.95, 0), Vector3(0.5, 0.4, 0.5), "Take key"],
		"exit": [Vector3(-k / 2 + 0.25, 1.1, 0), Vector3(0.1, 2.2, 1.1), "Open door"],
	}
	for item in level.items:
		var box: Array = boxes[item]
		var at: Vector3 = level.center(level.find(level.items[item])[0]) + box[0]
		Interactable.make(self, at, box[1], box[2], use.bind(item),
			func(): return not level.matching("use:" + item, flags).is_empty())
	for spot in level.sharpeners:
		var toward := Vector3(0, 0, -1).rotated(Vector3.UP, Kit.SIDES[spot.side]).round()
		var at := level.center(Vector2i(spot.cell[0], spot.cell[1])) + toward * 0.93 + Vector3(0, 1.3, 0)
		LevelBuilder.box(self, at, Vector3(0.16, 0.2, 0.12), "rust", false)
		LevelBuilder.box(self, at - toward * 0.07, Vector3(0.05, 0.05, 0.02), "#cfb785", false)
		Interactable.make(self, at - toward * 0.05, Vector3(0.4, 0.4, 0.3), "Sharpen pencil", sharpen,
			func(): return pencil and lead < LEAD_MAX)
	for c in level.find("D"):
		var across := level.at(c + Vector2i.LEFT) != "#"
		doors[c] = Door.make(self, level.center(c), c, PI / 2 if across else 0.0, toggle_door.bind(c))
		doors[c].locked = level.locked(c, flags)
	for paper in get_tree().get_nodes_in_group("note"):
		if is_ancestor_of(paper):
			var at: Vector3 = paper.transform * LevelBuilder.bounds(paper).get_center()
			Interactable.make(self, at + Vector3(0, 0.08, 0), Vector3(0.55, 0.2, 0.55), "Read", read_note.bind(paper.get_meta("note")))

func sharpen() -> void:
	lead = LEAD_MAX
	_sound("pencil_draw")
	say(["The point is sharp again."])

func toggle_door(c: Vector2i) -> void:
	var door: Door = doors[c]
	if door.locked:
		say(["Locked. There is a keyhole."])
		_sound("radio_click", false, door.position + Vector3(0, 1, 0))
		return
	if door.open and (level.cell_of(player.position) == c or (enemy.visible and level.cell_of(enemy.position) == c)):
		say(["Something is in the way."])
		return
	door.set_open(not door.open)
	_sound("door_clunk", false, door.position + Vector3(0, 1, 0))

func read_note(text: String) -> void:
	reading = true
	player.frozen = true
	note.text = (note_now if note_now != "" else text) + "\n\n[E] Close"
	note_panel.visible = true

func close_note() -> void:
	reading = false
	player.frozen = plan_open
	note_panel.visible = false

func _build_enemy() -> void:
	enemy = LevelBuilder.model(self, "patient", level.center(level.find("E")[0]))
	anim = enemy.find_children("*", "AnimationPlayer", true, false)[0]
	for id in ["idle", "walk"]:
		anim.get_animation(id).loop_mode = Animation.LOOP_LINEAR
	anim.play("idle")
	enemy.rotation.y = PI  # her back to the door until she notices you
	enemy.find_children("*", "Skeleton3D", true, false)[0].add_child(neck)
	enemy_block = LevelBuilder.box(self, enemy.position + Vector3(0, 0.9, 0), Vector3(0.6, 1.8, 0.6), null)

# Before the key: look at her, or come close, and she turns round to watch.
func can_see_her() -> bool:
	var eye := cam.global_position
	var chest := enemy.position + Vector3(0, 1.3, 0)
	var to := chest - eye
	var looking := to.length() < 14.0 and -cam.global_basis.z.dot(to.normalized()) > 0.95
	if not looking and to.length() > 4.0:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, chest, 1, [player.get_rid(), enemy_block.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _watch(delta: float) -> void:
	if not noticed and can_see_her():
		noticed = true
		_her_step()
	if noticed:  # the head comes round first, then slowly the rest of her
		var to := player.position - enemy.position
		var face := atan2(to.x, to.z)
		neck.yaw = move_toward(neck.yaw, clampf(wrapf(face - enemy.rotation.y, -PI, PI), -1.5, 1.5), 1.2 * delta)
		watch_time += delta
		if watch_time > 0.6:
			enemy.rotation.y = rotate_toward(enemy.rotation.y, face, 1.3 * delta)

# Placed in 3D so you can tell which way she is, and dulled through walls.
func _her_step() -> AudioStreamPlayer3D:
	var p: AudioStreamPlayer3D = _sound("enemy_step", false, enemy.position + Vector3(0, 0.2, 0))
	p.unit_size = 4.0
	p.panning_strength = 2.0
	p.add_to_group("steps")
	heard_step = 0.7
	return p

# Anything solid between your ears and the sound, short of the sound itself.
func behind_wall(at: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(cam.global_position, at, 1, [player.get_rid(), enemy_block.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.position.distance_to(at) > 0.7

# Sends a placed sound to its room's reverb, muffled if something is in the way.
func route(p: AudioStreamPlayer3D) -> void:
	var bus: String = p.get_meta("bus")
	p.bus = bus + "_muffled" if behind_wall(p.position) else bus

func _room_bus(at: Vector3) -> String:
	return level.room_at(level.cell_of(at)).get("id", "World")

# Every room hums from its own lamp, so you hear the next one through the wall.
func _room_tones() -> void:
	for room in level.rooms:
		if room.sound == "ambient_drone":
			continue  # that is the bed, already everywhere
		var lamp: Array = room.lights[0]
		var p: AudioStreamPlayer3D = _sound(room.sound, true, level.center(Vector2i(lamp[0], lamp[1])) + Vector3(0, 2.2, 0))
		sounds.erase(room.sound)
		p.unit_size = 3.0
		p.max_distance = 16.0
		p.set_meta("bus", "Hum")
		tones.append(p)

# The room tone drops away under her steps and the phone, so those read.
func _duck(delta: float) -> void:
	heard_step -= delta
	var bus := AudioServer.get_bus_index("Hum")
	var goal := -10.0 if heard_step > 0.0 or sounds.has("phone_ring") else -8.0 * dread
	AudioServer.set_bus_volume_db(bus, move_toward(AudioServer.get_bus_volume_db(bus), goal, 30.0 * delta))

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
	layer.layer = 2
	add_child(layer)
	hud = layer
	_build_game_over()
	var held := CanvasLayer.new()
	held.layer = 0  # under the VHS filter, like the rest of the world
	add_child(held)
	hand.player = player
	hand.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held.add_child(hand)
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
	note_panel = PanelContainer.new()
	note_panel.visible = false
	note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("e8dcb6")
	sheet.set_content_margin_all(40)
	note_panel.add_theme_stylebox_override("panel", sheet)
	note = Label.new()
	note.custom_minimum_size = Vector2(440, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 22)
	note.add_theme_color_override("font_color", Color("1c120d"))
	note_panel.add_child(note)
	layer.add_child(note_panel)
	note_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	note_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	note_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	breath = ProgressBar.new()
	breath.show_percentage = false
	breath.max_value = 1.0
	breath.step = 0.0
	breath.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	breath.offset_left = -90
	breath.offset_right = 90
	breath.offset_top = -28
	breath.offset_bottom = -20
	layer.add_child(breath)

# Layer 0 sits under the VHS filter, so the whole screen reads as tape.
func _build_game_over() -> void:
	game_over = CanvasLayer.new()
	game_over.layer = 0
	game_over.visible = false
	add_child(game_over)
	var back := ColorRect.new()
	back.color = Color("120303")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_over.add_child(back)
	var title := _label(96, Control.PRESET_HCENTER_WIDE, -60)
	title.text = "SHE HAS YOU"
	title.add_theme_color_override("font_color", Color("cfb785"))
	game_over.add_child(title)
	var again := _label(28, Control.PRESET_HCENTER_WIDE, 60)
	again.text = "R  to try again      M  for the menu"
	again.add_theme_color_override("font_color", Color("8c1d14"))
	game_over.add_child(again)

func _caught() -> void:
	state = "caught"
	_sound("caught")
	heart.stop()
	hiss.stop()
	hud.visible = false
	game_over.visible = true
	get_node("/root/PostFX").set_threat(1.0, true)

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
		var ink := Color(0.7, 0.1, 0.1) if held else Color(0.1, 0.12, 0.2)  # red: she is at it
		plan.draw_rect(r, ink if walls[id].drawn else Color(0.2, 0.3, 0.7), walls[id].drawn, -1.0 if walls[id].drawn else 3.0)
	plan.draw_circle(_to_plan(Vector2(player.position.x, player.position.z) / Level.CELL), 7, Color(0.7, 0.1, 0.1))
	plan.draw_string(font, Vector2(30, 40), "PENCIL LINES: %d     LEAD: %d" % [lines, lead], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.BLACK)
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
		if lines == 0 or lead == 0 or blocked:
			var why := "Someone is standing on the line."
			if lines == 0: why = "No line left."
			elif lead == 0: why = "The pencil is blunt. Sharpen it."
			say([why])
			return false
		lines -= 1
		lead -= 1
		_set_wall(id, true)
		rub_time = 8.0
		_sound("pencil_draw")
	_sound("wall_grind", false, level.center(slots[id]) + Vector3(0, 1.5, 0))
	plan.queue_redraw()
	return true

func say(text: Array) -> void:
	say_queue = text.duplicate()
	say_time = 0.0

# A dry loop outside the room reverb: these are in your head, not the building.
func _fear_loop(id: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = _sound(id, true)
	sounds.erase(id)
	p.bus = "Master"
	p.volume_db = -60.0
	return p

# How badly the tape is chewed: all the way when hunted or within 6 m of her.
func threat() -> float:
	if state == "escaped":
		return 0.0
	return 1.0 if state != "calm" or enemy.position.distance_to(player.position) < 6.0 else 0.0

# 0 while she is no threat, up to 1 as she closes in.
func danger() -> float:
	if state != "hunted":
		return 0.0
	return clampf(1.0 - (enemy.position.distance_to(player.position) - 2.0) / 14.0, 0.15, 1.0)

func _fear(delta: float) -> void:
	var near := maxf(danger(), dread - 0.35)  # your own pulse, even with her far off
	var heart_db := lerpf(-22.0, 2.0, near) if near > 0.0 else -60.0
	var hiss_db := lerpf(-34.0, -10.0, near) if near > 0.0 else -60.0
	if state == "calm" and noticed and can_see_her():
		hiss_db = -26.0  # the tape does not like her
	heart.volume_db = move_toward(heart.volume_db, heart_db, 40.0 * delta)
	heart.pitch_scale = lerpf(1.0, 1.7, near)
	hiss.volume_db = move_toward(hiss.volume_db, hiss_db, 60.0 * delta)

func _sound(id: String, loop := false, at = null) -> Node:
	var p: Node = AudioStreamPlayer.new() if at == null else AudioStreamPlayer3D.new()
	var stream: AudioStreamWAV = load("res://audio/%s.wav" % id).duplicate()
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
		sounds[id] = p
	else:
		p.finished.connect(p.queue_free)
	p.stream = stream
	p.volume_db = MIX.get(id, 0.0)
	add_child(p)
	if at == null:  # yours or in your head: only the tail of the room you are in
		p.bus = room_id if room_id != "" else "World"
	else:
		p.position = at
		p.set_meta("bus", _room_bus(at))
		p.add_to_group("placed")
		route(p)
	p.play()
	return p

func use(item: String) -> void:
	fire("use:" + item)

func fire(on: String) -> void:
	for event in level.matching(on, flags.duplicate()):
		for action in event.do:
			_run(action)

func _run(action: Dictionary) -> void:
	if action.has("set"):
		var new := not flags.has(action.set)
		flags[action.set] = true
		stall = 0.0
		for c in doors:
			doors[c].locked = level.locked(c, flags)
		if new:
			_worsen()
	if action.has("say"): say(action.say)
	if action.has("objective"): objective.text = action.objective
	if action.has("sound"):
		_sound(action.sound, false, _spot(action))
	if action.has("loop"):
		var p: Node = _sound(action.loop, true, _spot(action))
		if p is AudioStreamPlayer3D:
			p.unit_size = 6.0
	if action.has("stop") and sounds.has(action.stop):
		sounds[action.stop].queue_free()
		sounds.erase(action.stop)
	if action.has("pencil"): pencil = true
	if action.has("punch"): punch = 16.0  # eased back in _camera
	if action.has("wake_enemy"):
		state = "hunted"
		enemy_block.get_child(0).set_deferred("disabled", true)
		enemy_delay = action.wake_enemy
	if action.has("open"):
		exit_body.get_child(0).set_deferred("disabled", true)
		create_tween().tween_property(exit_door, "rotation:y", deg_to_rad(95), 0.8)
		_sound("door_clunk", false, exit_body.position)
	if action.has("win"):
		state = "escaped"
		objective.text = action.win

# Each step of the story leaves the building a little more wrong. What changes
# at each step is written in the level file.
func _worsen() -> void:
	wrong += 1
	for stage in level.wrongness:
		if int(stage.at) != wrong:
			continue
		var lamps: Dictionary = stage.get("lamps", {})
		for lamp in get_tree().get_nodes_in_group("lamp"):
			if is_ancestor_of(lamp) and lamps.has(lamp.get_meta("room", "")):
				lamp.set_meta("wrong", lamps[lamp.get_meta("room")])
		for c in stage.get("ajar", []):
			var door: Door = doors[Vector2i(c[0], c[1])]
			if not door.open:
				door.drift()
		note_now = stage.get("note", note_now)
		wrong_tape = stage.get("tape", wrong_tape)
		wrong_pitch = stage.get("pitch", wrong_pitch)

func lamp_out(lamp: Node) -> bool:
	return lamp.get_meta("dead", false) or lamp.get_meta("wrong", "on") in ["off", "dead"]

# Where an event's sound comes from, or null for one with no place.
func _spot(action: Dictionary) -> Variant:
	return level.center(level.find(action.at)[0]) + Vector3(0, 1, 0) if action.has("at") else null

# The usable thing the player is aiming at, or null.
func target() -> Interactable:
	if state in ["caught", "escaped"] or reading or plan_open:
		return null
	var it := player.aimed()
	return it if it != null and it.can_use() else null

func interact() -> void:
	if reading:
		close_note()
		return
	var it := target()
	if it != null:
		it.use()

func set_plan(open: bool) -> void:
	plan_open = open
	player.frozen = open or reading
	plan.visible = open
	plan.queue_redraw()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_R: get_tree().reload_current_scene()
			KEY_M:
				if state in ["caught", "escaped"]:
					get_tree().change_scene_to_file("res://menu.tscn")
			KEY_ESCAPE:
				if reading: close_note()
				else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_Q:
				if pencil and not reading: set_plan(not plan_open)
			KEY_E:
				if not plan_open: interact()
			KEY_F:
				if blackout <= 0.0: player.torch.visible = not player.torch.visible
	if event is InputEventMouseButton and event.pressed and not plan_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	for p in get_tree().get_nodes_in_group("placed"):
		if is_ancestor_of(p):
			route(p)
	if state in ["caught", "escaped"]:
		if plan_open: set_plan(false)
		if reading: close_note()
		return
	player.move(delta)
	if state == "calm":
		_watch(delta)
	elif state == "hunted":
		_hunt(delta)

func _hunt(delta: float) -> void:
	var here := Vector3(player.position.x, 0, player.position.z)
	# Stop, and after half a second so do her footsteps. She does not.
	still_time = still_time + delta if here.distance_to(last_here) < 0.001 else 0.0
	last_here = here
	neck.yaw = move_toward(neck.yaw, 0.0, 3.0 * delta)
	enemy_delay -= delta
	if enemy_delay > 0:
		return
	var blocked := []
	for id in walls:
		if walls[id].drawn:
			blocked.append(slots[id])
	for c in doors:
		if doors[c].locked:
			blocked.append(c)
	var from := level.cell_of(enemy.position)
	var to := level.cell_of(here)
	var route := level.path(from, to, blocked)
	var goal := here
	if lurking:
		_lurk(delta, here)
		return
	var stopped := from != to and route.is_empty()
	if stopped and not held:
		say(["Something scratches at your line."])
	held = stopped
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
		if doors.has(route[0]) and not doors[route[0]].open:
			toggle_door(route[0])
			door_wait = 1.0
	door_wait -= delta
	if door_wait > 0:
		if anim.current_animation != "idle":
			anim.play("idle")
		return
	if goal.distance_to(enemy.position) > 0.01:
		if anim.current_animation != "walk":
			anim.play("walk")
		enemy.look_at(goal, Vector3.UP, true)
		enemy.position = enemy.position.move_toward(goal, pace * delta)
	enemy_step_time -= delta
	if enemy_step_time <= 0 and still_time <= 0.5:
		_her_step()
		enemy_step_time = 0.45
	if enemy.position.distance_to(here) < 0.8:
		_caught()

func _process(delta: float) -> void:
	var room := level.room_at(level.cell_of(player.position))
	if not room.is_empty() and room.id != room_id:
		_enter_room(room)
	_camera(delta)
	_duck(delta)
	_breathe(delta)
	_flicker(delta)
	_fear(delta)
	_nerve(delta)
	get_node("/root/PostFX").set_threat(maxf(maxf(threat(), dread * 0.7), wrong_tape))
	for tone in tones:
		if is_instance_valid(tone):
			tone.pitch_scale = move_toward(tone.pitch_scale, wrong_pitch, 0.05 * delta)
	say_time -= delta
	if say_time <= 0:
		subtitle.text = say_queue.pop_front() if not say_queue.is_empty() else ""
		say_time = 3.2
	var it := target()
	hand.visible = hud.visible and not plan_open and not reading
	prompt.text = "" if it == null else "[E] " + it.prompt
	breath.value = player.stamina
	breath.visible = player.stamina < 1.0
	breath.modulate = Color("8c1d14") if player.winded else Color("cfb785")

# Lamps stutter in short bursts, far more often when she is near one.
func _flicker(delta: float) -> void:
	for lamp in get_tree().get_nodes_in_group("lamp"):
		var how: String = lamp.get_meta("wrong", "on")
		var near: bool = state == "hunted" and lamp.global_position.distance_to(enemy.position) < 5.0
		var rate: float = lamp.get_meta("flicker") * 8.0 + (1.5 if near else 0.0)
		if how == "flicker": rate = 3.0
		elif how == "off": rate = 0.15  # now and then it tries to come back
		var left: float = lamp.get_meta("burst", 0.0) - delta
		if left <= 0.0 and randf() < rate * delta:
			left = randf_range(0.15, 0.5)
		lamp.set_meta("burst", left)
		var dim := 1.0
		if left > 0.0:  # steps of a tenth of a second
			dim = 0.3 if int(left * 10.0) % 2 == 0 else 0.75
		if lamp.get_meta("dead", false) or how == "dead" or (how == "off" and left <= 0.0):
			dim = 0.0
		lamp.light_energy = lamp.get_meta("base") * dim
		if lamp.has_meta("glow"):
			lamp.get_node(lamp.get_meta("glow")).visible = dim > 0.0

func _enter_room(room: Dictionary) -> void:
	var previous := room_id
	room_id = room.id
	if room.id == "service" and previous != "alcove":
		passes += 1
		if passes >= 2:
			_vary()
		if state == "hunted" and not ambushed:
			_lie_in_wait()
	if visited.has(room.id):
		_drift_door(room)
	visited[room.id] = true
	var look: Dictionary = level.presets[room.preset]
	env.fog_light_color = Color(look.fog)
	env.fog_density = look.fog_density
	env.ambient_light_color = Color(look.ambient)
	env.ambient_light_energy = look.ambient_energy

# Coming back to a room, one shut door in or beside it now stands ajar.
func _drift_door(room: Dictionary) -> void:
	var r: Array = room.rect
	var area := Rect2i(r[0], r[1], r[2], r[3]).grow(1)
	for c in doors:
		var door: Door = doors[c]
		var clear: bool = level.center(c).distance_to(player.position) > 2.0
		if area.has_point(c) and clear and not (door.open or door.locked or door.drifted):
			door.drift()
			return

# Sprint widens the view, looking at something usable narrows it, and the head
# is never quite still: more so on the move and when she is close.
func _camera(delta: float) -> void:
	var fx := get_node("/root/PostFX")
	var live := not state in ["caught", "escaped"]
	base_fov = move_toward(base_fov, 78.0 if live and player.running else 72.0, 20.0 * delta)
	punch = lerpf(punch, 0.0, minf(delta * 3.0, 1.0))
	focus = move_toward(focus, 1.0 if target() != null else 0.0, 4.0 * delta)
	cam.fov = base_fov + punch - 2.0 * focus
	fx.set_focus(focus)
	var speed := player.velocity.length() / Player.SPRINT
	var amount: float = 0.2 + speed + fx.level + dread
	sway_time += delta * (8.0 + 30.0 * speed)
	cam.rotation.z = sway.get_noise_2d(sway_time, 0.0) * 0.015 * amount
	cam.h_offset = sway.get_noise_2d(sway_time, 40.0) * 0.02 * amount
	cam.v_offset = sway.get_noise_2d(sway_time, 80.0) * 0.015 * amount

# Silent when fresh, loud and fast when the stamina bar is empty.
func _breathe(delta: float) -> void:
	var tired := 1.0 - player.stamina
	var goal := lerpf(-26.0, 0.0, tired) if tired > 0.1 and state != "caught" else -60.0
	breathing.volume_db = move_toward(breathing.volume_db, goal, 40.0 * delta)
	breathing.pitch_scale = lerpf(0.9, 1.5, 1.0 if player.winded else tired)

# The passage is never quite as you left it. Seeded by the count, so the same
# visit always changes the same way: a lamp dies, the chair moves, a door shuts.
func _vary() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = passes * 7919
	var lamps := get_tree().get_nodes_in_group("lamp").filter(
		func(l): return is_ancestor_of(l) and l.get_meta("room", "") == "service")
	for i in lamps.size():
		var dead: bool = i == passes % lamps.size()
		lamps[i].set_meta("dead", dead)
		lamps[i].get_node(lamps[i].get_meta("glow")).visible = not dead
	for chair: Node3D in get_tree().get_nodes_in_group("loose"):
		if is_ancestor_of(chair):
			var cells := [6, 8, 9].filter(func(x): return x != level.cell_of(chair.position).x)
			var x: int = cells[rng.randi() % cells.size()]
			chair.position.x += (x - level.cell_of(chair.position).x) * Level.CELL
	for c in doors:
		var taken: bool = enemy.visible and level.cell_of(enemy.position) == c
		if doors[c].open and not taken and level.center(c).distance_to(player.position) > 2.0:
			doors[c].set_open(false)
			break

# Once, when you think you have got clear: she is already in the alcove.
# Only if you cannot see either where she was or where she goes.
func _lie_in_wait() -> void:
	var lair := level.center(level.find("c")[0] + Vector2i.DOWN)
	var up := Vector3(0, 1.2, 0)
	var far := level.center(level.find("c")[0]).distance_to(player.position) > 3.0
	if walls.C.drawn or not far or not behind_wall(enemy.position + up) or not behind_wall(lair + up):
		return
	ambushed = true
	lurking = true
	lurk_time = 10.0
	enemy_delay = 0.0
	enemy.position = lair
	enemy.rotation.y = PI
	anim.play("idle")
	_sound("knock", false, lair + up)

# Still and silent until you are level with the mouth, then quicker than a walk.
# A line across the mouth shuts her in.
func _lurk(delta: float, here: Vector3) -> void:
	lurk_time -= delta
	var mouth := level.center(level.find("c")[0])
	var beside := absf(here.x - mouth.x) < 1.0 and absf(here.z - mouth.z) < 2.5
	if walls.C.drawn or beside or lurk_time <= 0.0:
		lurking = false
		pace = 3.2

# A live lamp close by with nothing between you and it.
func in_lamplight() -> bool:
	for lamp in get_tree().get_nodes_in_group("lamp"):
		if not is_ancestor_of(lamp) or lamp_out(lamp):
			continue
		var off: Vector3 = lamp.global_position - player.position
		if Vector2(off.x, off.z).length() < 3.0 and not behind_wall(lamp.global_position):
			return true
	return false

# In view of her: clear air between you, and one of you is paying attention.
func _exposed() -> bool:
	var chest := enemy.position + Vector3(0, 1.3, 0)
	var to := chest - cam.global_position
	if to.length() > 14.0 or behind_wall(chest):
		return false
	return noticed or state == "hunted" or -cam.global_basis.z.dot(to.normalized()) > 0.9

# Dread fills in the dark, in her sight and when you dawdle, and drains in the
# light. You read it as your sight closing in, in time with your pulse.
func _nerve(delta: float) -> void:
	var fx := get_node("/root/PostFX")
	if state in ["caught", "escaped"]:
		dread = 0.0
		fx.set_narrow(0.0)
		return
	stall += delta
	var lit := in_lamplight()
	var rise := 0.0
	if not lit and not player.torch.visible: rise += 0.07
	if _exposed(): rise += 0.09
	if stall > STALL: rise += 0.015
	var fall := 0.1 if lit else 0.025
	dread = clampf(dread + (rise if rise > 0.0 else -fall) * delta, 0.0, 1.0)
	pulse += delta * lerpf(5.0, 11.0, dread)
	fx.set_narrow(maxf(0.0, dread - 0.15) * (0.95 + 0.12 * sin(pulse)))
	spell -= delta
	if blackout > 0.0:
		blackout -= delta
		if blackout <= 0.0:
			player.torch.visible = true
	if dread > 0.9 and spell <= 0.0:
		_false_alarm()

# At the end of your nerve: steps right behind you that are not there, and the
# flashlight gives out.
func _false_alarm() -> void:
	spell = 25.0
	blackout = 3.0
	player.torch.visible = false
	_sound("enemy_step", false, player.position + player.basis.z * 1.5 + Vector3(0, 0.2, 0))
