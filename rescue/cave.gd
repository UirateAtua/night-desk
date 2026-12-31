extends Node3D
# The Rescue, test cave: battery and cold, flares, the radio, what answers on
# it, and the guide rope. Esc goes to the menu, R starts again.

@export var level_path := "res://rescue/cave.json"  # the test cave
const MELT := 3.0  # seconds of flare heat to clear an ice plug

var level: Level
var rock: CaveRock  # the route's rock; the test cave is still boxes
var data: Dictionary
var player: Player
var env: Environment
var survival := Survival.new()
var radio := Radio.new()
var mimic := Mimic.new()
var rope := Rope.new()
var thing := Thing.new()
var gear: Array = []   # packs that are not where you left them
var room_id := ""
var scrape_wait := 20.0
var rng := RandomNumberGenerator.new()
var flares := 2
var held: Flare
var ice: Array = []   # {node, heat}
var call_wait := 4.0
var breath_wait := 12.0
var away := 0.0       # seconds the junction has been out of your sight
var called_back := false
var answered := false
var found := false
var state := "play"   # play, dead, out
var say_text := ""
var say_left := 0.0
var aim := "Find the survivors. Follow the signal."  # what you are doing, and doubting
var goal_label := Label.new()
var ambience: Ambience
var watcher: Node3D
var hunt: AudioStreamPlayer
var steps := 0
var shake := FastNoiseLite.new()
var clock := 0.0
var breathing: AudioStreamPlayer
var hand := Hand.new()
var hud := Label.new()
var warning := Label.new()
var subtitle := Label.new()
var prompt := Label.new()
var ending := Label.new()

func _ready() -> void:
	get_node("/root/PostFX").set_narrow(0.0)
	get_node("/root/PostFX").set_threat(0.0, true)  # the filter outlives a restart
	level = Level.read(level_path)
	data = JSON.parse_string(FileAccess.get_file_as_string(level_path))
	rng.seed = 7
	for problem in Lint.layout_errors(level):
		push_error("cave: " + problem)
	Mix.setup(level)
	if data.get("organic", false):
		var tight: Array = data.ice.map(func(c): return Vector2i(c[0], c[1]))
		var bare: Array = data.dressing.filter(func(d): return d.kind == "scrawl" or d.get("model", "") == "handprint").map(
			func(d): return level.center(Vector2i(d.cell[0], d.cell[1])))
		rock = CaveRock.new(level, tight, bare)
		rock.build(self)
	else:
		LevelBuilder.build(level, self)
	_build_air()
	player = Player.new()
	player.position = level.center(level.find("P")[0]) + Vector3(0, 0.05, 0)
	player.rotation.y = -PI / 2  # down the tunnel
	add_child(player)
	player.stepped.connect(_step)
	add_child(rope)
	for c in data.lure:
		rope.lure.append(level.center(Vector2i(c[0], c[1])))
	_build_things()
	_build_dressing()
	if rock:
		rock.settle(self)
	if data.has("watcher"):
		watcher = Prop.place(self, "dweller", _cell(data.watcher), 2.1)
		Prop.tint(watcher, 0.5)
	add_child(thing)
	add_child(radio)
	radio.heard.connect(mimic.heard)
	_build_ui()
	breathing = play("mask_breath", null, -24.0, 1.0, true)
	if data.has("dressing"):
		ambience = Ambience.new()
		ambience.cave = self
		add_child(ambience)
		hunt = play("asset_hunt", null, -60.0, 1.0, true)
	LevelBuilder.retro(self)
	say("Base: a distress call, somewhere below. Find them. (Radio: scroll or Z / X)", 8.0)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _step() -> void:
	steps += 1
	play("asset_step%d" % (steps % 2 + 1), null, -10.0)

func _exit_tree() -> void:
	get_node("/root/PostFX").set_frost(0.0)

# Fog and light follow the area you are in; this starts them off.
func _build_air() -> void:
	var look: Dictionary = level.presets[level.room_at(level.find("P")[0]).preset]
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(look.fog)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(look.ambient)
	env.ambient_light_energy = look.ambient_energy
	env.fog_enabled = true
	env.fog_light_color = Color(look.fog)
	env.fog_density = look.fog_density
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _cell(c: Array) -> Vector3:
	return level.center(Vector2i(c[0], c[1]))

func _build_things() -> void:
	for a in data.anchors:
		var toward := Vector3(0, 0, -1).rotated(Vector3.UP, Kit.SIDES[a.side]).round()
		var at := _cell(a.cell) + toward * 0.75
		LevelBuilder.box(self, at + toward * 0.15 + Vector3(0, 0.7, 0), Vector3(0.1, 0.1, 0.1), "#9aa092", false)
		Interactable.make(self, at + Vector3(0, 0.9, 0), Vector3(0.6, 0.8, 0.6), "Clip the rope here",
			clip.bind(a.id, at), func(): return not rope.clipped(a.id))
	for p in data.pickups:
		var at := _cell(p.cell)
		var node: Node3D
		match p.kind:
			"battery": node = Prop.place(self, "headlamp", at, 0.35, 0.8, true)
			"medkit": node = Prop.place(self, "medkit", at, 0.4, 0.2, true)
			_: node = LevelBuilder.box(self, at + Vector3(0, 0.12, 0), Vector3(0.05, 0.05, 0.3), "#c0101c", false)
		var label: String = {"battery": "Take the cells from the headlamp", "medkit": "Use the medical kit", "flare": "Take the flare"}[p.kind]
		var it := Interactable.make(self, at + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7), label, Callable())
		it.action = take.bind(p.kind, node, it)
	for c in data.ice:
		var node := LevelBuilder.box(self, _cell(c) + Vector3(0, 1.5, 0), Vector3(Level.CELL + 0.5, 3, Level.CELL * 0.9), "ice")
		if rock:  # faced with the uploaded icicles, which sink as it melts
			for side in [-1.0, 1.0]:
				var face := Prop.place(node, "icicle_b", Vector3(0, -0.5, side * 1.0), 2.3, 0.0, true)
				face.scale.y = 1.6
		ice.append({"node": node, "heat": 0.0})
	# What is at the end of the call.
	var lair := _cell(data.caller)
	LevelBuilder.box(self, lair + Vector3(-0.3, 0.08, 0.3), Vector3(0.8, 0.14, 0.55), "#4a1210", false)
	LevelBuilder.box(self, lair + Vector3(0.35, 0.1, 0.1), Vector3(0.12, 0.2, 0.08), "#1b2023", false)

func _build_dressing() -> void:
	for d in data.get("dressing", []):
		var cell := Vector2i(d.cell[0], d.cell[1])
		var at := level.center(cell) + Vector3(d.at[0], 0, d.at[1])
		var up: float = d.get("up", 0.0)
		var face := 0.0
		if d.has("wall"):  # leant on or hung from the rock, wherever that is
			var dir: Vector2 = {"n": Vector2(0, -1), "s": Vector2(0, 1), "w": Vector2(-1, 0), "e": Vector2(1, 0)}[d.wall]
			var flat: bool = d.kind in ["scrawl", "mouth"] or d.get("model", "") == "handprint"
			var hit := rock.wall_point(at, dir, maxf(up, 1.3 if flat else 0.3))
			var back: float = 0.08 if flat else 0.55
			at = Vector3(hit.x - dir.x * back, 0, hit.z - dir.y * back)
			face = atan2(-dir.x, -dir.y)
		if d.kind == "model":
			if d.get("hang", false):
				up = rock.roof_at(Vector2(at.x, at.z)) - d.size + 0.15
			var model := _model(d, at + Vector3(0, up, 0))
			if d.has("wall") and d.model == "handprint":
				model.rotation.y = face
			continue
		if d.kind == "column" and rock:
			rock.column(self, at)
			continue
		var node := Dressing.make(self, d.kind, at, level.height(cell, LevelBuilder.H))
		node.rotation.y = face
		if d.kind == "campfire" and rock:
			rock.ring(at)
		match d.kind:
			"pack":
				gear.append({"node": node, "home": at, "moved": false})
			"recorder":
				Interactable.make(self, at + Vector3(0, 0.2, 0), Vector3(0.6, 0.5, 0.6), "Play the recorder", recorder)
			"scrawl":
				Interactable.make(self, at + Vector3(0, 1.3, 0), Vector3(0.6, 0.6, 0.6), "Read", func():
					say("Scrawled: IT LISTENS. DON'T RUN. TURN THE RADIO AWAY. A FLARE HOLDS IT OFF.", 9.0))

func _model(d: Dictionary, at: Vector3) -> Node3D:
	var node := Prop.place(self, d.model, at, d.size, d.yaw, d.long)
	match d.model:
		"maze": Prop.paint(node, LevelBuilder.material("rock"))
		"cave_piece", "modular":
			if rock: Prop.paint(node, CaveRock.surface("rock"))
		"puddle": Prop.paint(node, LevelBuilder.matte("5d8aa8"))
		"handprint": Prop.tint(node, 0.8, true)
		"body":  # frozen where he sat down
			node.rotation.x = -PI / 2 + 0.15
	return node

# Someone stands across the hollow. Go nearer and there is no one.
func _watch() -> void:
	if watcher == null:
		return
	if player.position.distance_to(watcher.position) < 9.0:
		watcher.queue_free()
		watcher = null
		play("scrape", null, -16.0, 0.7)
	else:
		var to := player.position - watcher.position
		watcher.rotation.y = atan2(to.x, to.z)

# The camp: someone else's recorder, with your words on it.
func recorder() -> void:
	var id: String = radio.checkins.back() if not radio.checkins.is_empty() else "check_2"
	play(id, null, -6.0, 0.96)
	say("The recorder, older than your visit: \"%s\"" % radio.lines[id].text, 8.0)

func _build_ui() -> void:
	var held_layer := CanvasLayer.new()
	held_layer.layer = 0  # under the VHS filter
	add_child(held_layer)
	hand.player = player
	hand.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	held_layer.add_child(hand)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var spots := [[hud, Control.PRESET_TOP_WIDE, 12, 20], [warning, Control.PRESET_TOP_WIDE, 44, 22],
		[prompt, Control.PRESET_CENTER_LEFT, 50, 22], [subtitle, Control.PRESET_BOTTOM_WIDE, -90, 24],
		[ending, Control.PRESET_HCENTER_WIDE, -40, 34], [goal_label, Control.PRESET_TOP_WIDE, 76, 18]]
	for spot in spots:
		var l: Label = spot[0]
		l.set_anchors_and_offsets_preset(spot[1])
		l.offset_left = 0
		l.anchor_right = 1.0
		l.offset_right = 0
		l.offset_top += spot[2]
		l.offset_bottom += spot[2]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", spot[3])
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
		layer.add_child(l)
	warning.add_theme_color_override("font_color", Color("e0661f"))

# Sounds with a place go through the cave's reverb, muffled behind rock.
func play(id: String, at = null, db := 0.0, pitch := 1.0, loop := false) -> Node:
	var p: Node = AudioStreamPlayer.new() if at == null else AudioStreamPlayer3D.new()
	var folder := "audio/rescue" if ResourceLoader.exists("res://audio/rescue/%s.wav" % id) else "audio"
	var stream: AudioStreamWAV = load("res://%s/%s.wav" % [folder, id]).duplicate()
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	else:
		p.finished.connect(p.queue_free)
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	if at != null:
		p.position = at
		var query := PhysicsRayQueryParameters3D.create(player.cam.global_position, at, 1, [player.get_rid()])
		var room: String = level.room_at(level.cell_of(at)).get("id", "World") if level else "World"
		p.bus = room if get_world_3d().direct_space_state.intersect_ray(query).is_empty() else room + "_muffled"
	p.play()
	return p

func say(text: String, seconds := 4.0) -> void:
	say_text = text
	say_left = seconds

func clip(id: String, at: Vector3) -> void:
	rope.clip(id, at)
	play("clip", null, -8.0)
	say("Rope clipped.")

func take(kind: String, node: Node3D, it: Interactable) -> void:
	if kind == "battery":
		survival.battery = minf(1.0, survival.battery + 0.6)
		say("Good cells, from a lamp someone stopped needing.")
	elif kind == "medkit":
		survival.warmth = 1.0
		say("Heat packs. The box was already open.")
	else:
		flares += 1
		say("A road flare.")
	play("click", null, -8.0)
	node.queue_free()
	it.queue_free()

# G: strike one into your hand, then G again to throw it.
func flare_key() -> void:
	if is_instance_valid(held):
		held.throw(-player.cam.global_basis.z)
		held = null
	elif flares > 0:
		flares -= 1
		held = Flare.new()
		add_child(held)
		_carry()
		play("strike", null, -4.0)
	else:
		say("No flares left.")

func _carry() -> void:
	if is_instance_valid(held) and not held.thrown:
		held.global_position = player.cam.global_transform * Vector3(-0.25, -0.2, -0.5)

func check_in(n: int) -> void:
	var id := "check_%d" % n
	thing.noise(player.position, "call")
	radio.checkins.append(id)
	play(id, null, -4.0)
	say("YOU: " + radio.lines[id].text)

# What you look likely to do next: the thing on the radio is watching.
func likely() -> String:
	for a in data.anchors:
		if not rope.clipped(a.id) and player.position.distance_to(_cell(a.cell)) < 4.0:
			return "rope"
	if survival.cold() > 0.2 and not survival.heater: return "heat"
	if survival.battery < 0.5 and survival.shining() == 2: return "lamp"
	if flares > 0 and not ice.is_empty() and player.position.distance_to(ice[0].node.position) < 6.0:
		return "flare"
	return "back"

func _physics_process(delta: float) -> void:
	if state != "play":
		return
	survival.cranking = Input.is_physical_key_pressed(KEY_C)
	survival.step(delta)
	player.frozen = survival.cranking
	player.speed_scale = survival.pace()
	player.move(delta)
	_lamp()
	_carry()
	rope.follow(player.position)
	_melt(delta)
	_radio(delta)
	_junction(delta)
	_signs(delta)
	_watch()
	if ambience:
		ambience.step(delta)
		hunt.volume_db = move_toward(hunt.volume_db, -12.0 if thing.state == "hunting" else -60.0, 25.0 * delta)
	_listen()
	if thing.step(delta, level, player.position, _burning()):
		_end("dead", "SOMETHING HAS YOU\nIt goes where it last heard you. A flare holds it off.\nR to try again")
		return
	_goal()
	if survival.dead():
		_end("dead", "YOU FROZE\n" + survival.cause() + "\nR to try again")

func _lamp() -> void:
	var lit := survival.shining()
	player.torch.visible = lit > 0
	player.torch.light_energy = 2.6 if lit == 2 else 0.9
	player.torch.spot_range = 17.0 if lit == 2 else 8.0

func _melt(delta: float) -> void:
	for plug in ice.duplicate():
		for f in get_children():
			if f is Flare and f.global_position.distance_to(Vector3(plug.node.position.x, f.global_position.y, plug.node.position.z)) < 2.2:
				plug.heat += delta
				break
		plug.node.scale.y = 1.0 - 0.3 * clampf(plug.heat / MELT, 0.0, 1.0)
		if plug.heat >= MELT:
			play("drip", plug.node.position, 6.0, 0.6)
			say("The ice gives way. There is something behind it.")
			plug.node.queue_free()
			ice.erase(plug)

func _radio(delta: float) -> void:
	var caller := _cell(data.caller)
	mimic.tick(delta, radio.checkins)
	radio.update(player.cam.global_transform, caller)
	call_wait -= delta
	if call_wait <= 0.0 and radio.clip == "" and not found:
		radio.receive(mimic.next(radio.checkins, likely()))
		call_wait = mimic.wait()
	# Off the calling frequency, now and then, something breathes behind you.
	if absi(radio.freq - Radio.CALL) > 8:
		breath_wait -= delta
		if breath_wait <= 0.0:
			play("mask_breath", player.position + player.basis.z * 1.2 + Vector3(0, 1.5, 0), -4.0, 0.7)
			breath_wait = 17.0

# The signature moment: tie off at the junction and go on. Your own check-in
# comes from behind you, and back there the rope leads somewhere else.
func _junction(delta: float) -> void:
	if not rope.clipped(Rope.WATCHED):
		return
	var knot: Vector3 = rope.knots[Rope.WATCHED].position
	var far := player.position.distance_to(Vector3(knot.x, player.position.y, knot.z))
	if far > 8.0:
		away += delta
		rope.change(mini(3, int(away / 6.0)))
		if far > 10.0 and away > 20.0 and not called_back:
			called_back = true
			aim = "Who is using your voice?"
			var id: String = radio.checkins.back() if not radio.checkins.is_empty() else "check_2"
			play(id, player.position + player.basis.z * 4.0 + Vector3(0, 1.5, 0), 6.0)
			say("Behind you: \"%s\"" % radio.lines[id].text)
			rope.change(4)
	elif far < 4.0 and rope.stage == 4 and not answered:
		answered = true
		aim = "The rope leads deeper. Did you tie it there?"
		play("onward", null, 0.0)
		say("RADIO, in your voice: \"%s\"" % radio.lines.onward.text, 7.0)

func _goal() -> void:
	if not found and player.position.distance_to(_cell(data.caller)) < 1.8:
		found = true
		aim = "No one sent that call. Get out."
		say("Nobody is here. A torn jacket. A radio, still warm. Get back out.", 8.0)
		if data.has("dressing"):  # the test cave has nothing living in it
			wake()
	if found and level.cell_of(player.position) == level.find("P")[0]:
		_end("out", "YOU ARE OUT\nBehind you, someone is still asking for help.\nR to go again")

func _burning() -> Array:
	return get_children().filter(func(f): return f is Flare and not f.is_queued_for_deletion())

# It starts from the far side of where you are, out of the light.
func wake() -> void:
	var here := level.cell_of(player.position)
	var from := here
	for d in [Vector2i(2, -5), Vector2i(2, 5), Vector2i(-5, 4), Vector2i(-5, -4), Vector2i(-7, 0)]:
		var c: Vector2i = here + d
		if level.at(c) != "#" and not level.path(c, here, []).is_empty():
			from = c
			break
	if from == here:
		return
	thing.begin(level.center(from), player.position)
	play("rumble", level.center(from) + Vector3(0, 2, 0), 8.0)
	say("Something heavy moves in the dark.", 6.0)

# What you give it to hear.
func _listen() -> void:
	var speed := player.velocity.length()
	if speed > Player.WALK + 0.2:
		thing.noise(player.position, "run")
	elif speed > 0.3:
		thing.noise(player.position, "walk")
	if survival.cranking:
		thing.noise(player.position, "crank")
	if radio.voice.playing and radio.strength > 0.3:
		thing.noise(player.position, "radio")

# Before it is ever seen: scraping behind the rock, and gear that has moved.
func _signs(delta: float) -> void:
	if not data.has("dressing") or thing.state == "hunting":
		return
	if not room_id in ["", "entrance", "descent"]:
		scrape_wait -= delta
		if scrape_wait <= 0.0:
			scrape_wait = rng.randf_range(18.0, 35.0)
			var back := player.position + player.basis.z * 6.0 + Vector3(rng.randf_range(-3, 3), 1.0, 0)
			play("scrape" if rng.randf() < 0.6 else "thud", back, 2.0, 0.8)
	for g in gear:
		var far: bool = player.position.distance_to(g.home) > 12.0
		if not g.moved and g.get("seen", false) and far:
			g.moved = true
			g.node.position += Vector3(-0.8, 0, -0.8)
			g.node.rotation.z = 1.5
		elif player.position.distance_to(g.home) < 5.0:
			g.seen = true

func _area() -> void:
	var room := level.room_at(level.cell_of(player.position))
	if room.is_empty() or room.id == room_id:
		return
	room_id = room.id
	if ambience:
		ambience.area = room_id
	if room_id == "camp" and not found:
		aim = "A team was here before you. Where are they?"
	var look: Dictionary = level.presets[room.preset]
	var fade := create_tween().set_parallel()
	fade.tween_property(env, "fog_light_color", Color(look.fog), 1.5)
	fade.tween_property(env, "background_color", Color(look.fog), 1.5)
	fade.tween_property(env, "fog_density", look.fog_density, 1.5)
	fade.tween_property(env, "ambient_light_color", Color(look.ambient), 1.5)
	fade.tween_property(env, "ambient_light_energy", look.ambient_energy, 1.5)

func _end(how: String, text: String) -> void:
	state = how
	ending.text = text
	if hunt:
		hunt.stop()
	radio.voice.stop()
	radio.static_loop.stop()
	breathing.stop()

# Cold shows: frost at the edges, shaking, louder breathing.
func _process(delta: float) -> void:
	var cold := survival.cold() if state != "out" else 0.0
	_area()
	var fx := get_node("/root/PostFX")
	var near := 0.0
	if thing.state == "hunting" and state == "play":
		near = clampf(1.0 - thing.position.distance_to(player.position) / 20.0, 0.2, 1.0)
	fx.set_threat(near)
	fx.set_frost(cold)
	clock += delta * 40.0
	player.cam.rotation.z = shake.get_noise_1d(clock) * 0.05 * cold
	var strain := maxf(maxf(cold, 1.0 - player.stamina), near)
	breathing.volume_db = lerpf(-28.0, 0.0, strain) if strain > 0.1 else -60.0
	breathing.pitch_scale = lerpf(0.9, 1.4, strain)
	say_left -= delta
	subtitle.text = say_text if say_left > 0.0 else radio.subtitle
	var it := player.aimed() if state == "play" else null
	prompt.text = "[E] " + it.prompt if it != null and it.can_use() else ""
	var playing := state == "play"
	hud.text = "" if not playing else "BATTERY %d%%   LAMP %s   HEATER %s   WARMTH %d%%   FLARES %d   RADIO %.1f %s" % [
		ceili(survival.battery * 100), ["OFF", "LOW", "HIGH"][survival.lamp], "ON" if survival.heater else "OFF",
		ceili(survival.warmth * 100), flares, radio.freq / 10.0, radio.bars()]
	warning.text = survival.warning() if playing else ""
	goal_label.text = aim if playing else ""
	hand.visible = playing

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: radio.tune(1)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: radio.tune(-1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: get_tree().change_scene_to_file("res://menu.tscn")
			KEY_R: get_tree().reload_current_scene()
		if state != "play":
			return
		match event.physical_keycode:
			KEY_F: survival.lamp = (survival.lamp + 2) % 3  # high, low, off
			KEY_H: survival.heater = not survival.heater
			KEY_G: flare_key()
			KEY_Z: radio.tune(-1)
			KEY_X: radio.tune(1)
			KEY_1: check_in(1)
			KEY_2: check_in(2)
			KEY_3: check_in(3)
			KEY_E:
				var it := player.aimed()
				if it != null and it.can_use():
					it.use()
