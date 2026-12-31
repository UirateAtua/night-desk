extends SceneTree
# godot --headless -s tests/run.gd : lints the level and plays both outcomes.
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: fails += 1

# Stands at `from` metres from a cell centre and looks at a point.
func aim(game: Node, from: Vector3, at: Vector3) -> String:
	game.player.position = from
	var to := at - (from + Vector3(0, 1.6, 0))
	game.player.rotation.y = atan2(-to.x, -to.z)
	game.cam.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	await physics_frame
	await physics_frame
	var it: Interactable = game.target()
	return "" if it == null else it.prompt

func interactions() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var l: Level = g.level
	var plain := 0
	for mesh in g.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var m: Material = mesh.get_active_material(i)
			if not (m is ShaderMaterial and m.shader == LevelBuilder.PSX):
				plain += 1
	check(plain == 0, "every mesh uses the PSX shader")
	var desk := l.center(l.find("T")[0])
	var phone := desk + Vector3(0.2, 0.92, 0.1)
	check(await aim(g, desk + Vector3(0, 0, 1.2), phone) == "Answer", "aiming at the phone offers to answer it")
	check(await aim(g, desk + Vector3(0, 0, 1.2), phone + Vector3(0, 1.5, 0)) == "", "looking above it offers nothing")

	var paper: Node3D = get_first_node_in_group("note")
	var at: Vector3 = paper.position + Vector3(0, 0.02, 0)
	check(await aim(g, at + Vector3(1.0, -at.y, 0), at) == "Read", "the note can be aimed at")
	g.interact()
	check(g.reading and g.player.frozen, "reading holds you still")
	g.interact()
	check(not g.reading and not g.player.frozen, "E puts the note down")

	var c := Vector2i(11, 4)
	var near := l.center(c) + Vector3(-1.4, 0, 0)
	var middle := l.center(c) + Vector3(0, 1.1, 0)
	check(await aim(g, near, middle) == "Open door", "a shut door offers to open")
	check(g.player.test_move(g.player.transform, Vector3(2.4, 0, 0)), "a shut door blocks the way")
	g.interact()
	for i in 60: await physics_frame
	check(g.doors[c].open and not g.player.test_move(g.player.transform, Vector3(2.4, 0, 0)), "an open door lets you through")
	g.toggle_door(c)
	for i in 60: await physics_frame

	var p: Player = g.player
	for i in 300: p.sprint(true, 1.0 / 60.0)
	check(p.winded and not p.sprint(true, 1.0 / 60.0), "sprinting runs out")
	for i in 180: p.sprint(false, 1.0 / 60.0)
	check(not p.winded and p.sprint(true, 1.0 / 60.0), "rest brings it back")
	g.queue_free()
	await process_frame

# Walks the player between cell centres at running speed while the game ticks.
func go(game: Node, cells: Array, speed := 3.6) -> void:
	for c in cells:
		var goal: Vector3 = game.level.center(c)
		goal.y = game.player.position.y
		var ticks := 0
		while game.player.position.distance_to(goal) > 0.05 and game.state != "caught":
			ticks += 1
			if ticks > 900:
				check(false, "the walk to %s is blocked" % c)
				return
			game.player.position = game.player.position.move_toward(goal, speed / 60.0)
			await physics_frame

# Out through the service passage, which the key unlocks.
func back_way() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var service := Vector2i(5, 6)
	g.use("phone")
	g.toggle_wall("A")
	g.toggle_door(service)
	check(not g.doors[service].open, "the service door is locked at first")
	var door: Vector2i = g.level.find("D").filter(func(c): return c != service)[0]
	g.toggle_door(door)
	await physics_frame
	await go(g, [Vector2i(4, 4), Vector2i(12, 4)])
	g.use("key")
	g.toggle_door(service)
	check(g.doors[service].open, "the key opens it")
	await go(g, [Vector2i(12, 6), Vector2i(4, 6), Vector2i(4, 4), Vector2i(1, 4)])
	g.use("exit")
	check(g.state == "escaped", "the back passage is a second way out")
	g.queue_free()
	await process_frame

# She stands in her room from the start and only watches until the key.
func dormant() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for i in 5: await physics_frame
	check(g.enemy.visible and not g.noticed, "she is there, unaware, from reception")
	check(absf(wrapf(g.enemy.rotation.y - PI, -PI, PI)) < 0.01, "with her back turned")
	var mouth: Vector3 = g.level.center(Vector2i(8, 4))
	await aim(g, mouth, mouth + Vector3(5, 1.6, 0))
	check(not g.noticed, "passing her door without looking goes unseen at 6 m")
	await aim(g, mouth, g.enemy.position + Vector3(0, 1.3, 0))
	for i in 200: await physics_frame
	check(g.noticed and absf(wrapf(g.enemy.rotation.y, -PI, PI)) < 0.1, "looking at her turns her round")
	check(g.state == "calm" and not g.game_over.visible, "but she does not give chase yet")
	g._caught()
	check(g.game_over.visible and not g.hud.visible, "being caught shows the Game Over screen")
	g.queue_free()
	await process_frame

func title_and_fear() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == "res://menu.tscn", "the game opens on the menu")
	var menu: Node = load("res://menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	await process_frame
	check(menu.start.has_focus() and menu.quit.text == "Quit", "Start is focused, Quit is there")
	menu.start.pressed.emit()
	for i in 3: await process_frame
	var g: Node = current_scene
	check(g != null and g.scene_file_path == "res://main.tscn", "Start loads the game")
	check(g.danger() == 0.0 and g.heart.volume_db <= -59.0, "no heartbeat while she is calm")
	g.fire("use:phone")
	g.use("key")
	g.enemy.position = g.player.position + Vector3(3, 0, 0)
	g.enemy_delay = 100.0
	for i in 120: await physics_frame
	check(g.danger() > 0.8 and g.heart.volume_db > -10.0 and g.hiss.volume_db > -20.0, "heartbeat and static rise as she nears")
	g.queue_free()
	current_scene = null
	await process_frame

# M8 and M10: the tape reacts to her, and she behaves like a presence.
func presence() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var fx: Node = root.get_node("PostFX")
	for i in 5: await physics_frame
	check(is_equal_approx(fx.aberration, 0.3) and fx.tracking == 0.0 and is_equal_approx(fx.grain, 0.15), "calm tape is subtle")
	g.player.position = g.enemy.position + Vector3(0, 0, 5)
	for i in 120: await process_frame
	await create_timer(1.0).timeout
	check(is_equal_approx(fx.tracking, 0.8) and is_equal_approx(fx.aberration, 1.2), "within 6 m the tracking band comes in")

	var mouth: Vector3 = g.level.center(Vector2i(8, 4))
	g.noticed = false  # start her over: the step above may have caught her eye
	g.watch_time = 0.0
	g.neck.yaw = 0.0
	g.enemy.rotation.y = PI
	await aim(g, mouth, g.enemy.position + Vector3(0, 1.3, 0))
	for i in 20: await physics_frame
	check(absf(g.neck.yaw) > 0.2 and absf(wrapf(g.enemy.rotation.y - PI, -PI, PI)) < 0.01, "her head turns before her body")

	g.player.position = g.level.center(Vector2i(8, 3))
	await physics_frame
	check(not g.behind_wall(g.enemy.position + Vector3(0, 1.2, 0)) and g._her_step().bus == "her_room", "her steps are clear in the open")
	g.player.position = g.level.center(Vector2i(2, 3))
	await physics_frame
	check(g._her_step().bus == "her_room_muffled", "and muffled through walls")

	var service := Vector2i(5, 6)
	var reception: Dictionary = g.level.room_at(Vector2i(2, 3))
	g._drift_door(reception)
	check(not g.doors[service].drifted, "a locked door does not drift")
	g.use("phone")
	g.use("key")
	g._enter_room(g.level.room_at(Vector2i(7, 4)))
	g._enter_room(reception)
	g._enter_room(g.level.room_at(Vector2i(7, 4)))
	g._enter_room(reception)
	check(g.doors[service].drifted and not g.doors[service].open, "coming back, a shut door is ajar")

	g.player.position = g.level.center(Vector2i(2, 3))
	g.enemy_delay = 0.0
	for i in 40: await physics_frame
	var before: int = steps(g)
	var from: Vector3 = g.enemy.position
	for i in 90: await physics_frame
	check(g.still_time > 0.5 and steps(g) <= before, "standing still, her footsteps stop")
	check(g.enemy.position.distance_to(from) > 0.5, "but she keeps coming")
	g.player.position += Vector3(0.1, 0, 0)
	await physics_frame
	await physics_frame
	check(g.still_time < 0.5, "moving brings them back")
	g.queue_free()
	await process_frame

func steps(g: Node) -> int:
	return g.get_children().filter(func(n): return n.is_in_group("steps")).size()

# M11 and M12: sound has a place, and moving has weight.
func sound_and_feel() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for i in 90: await process_frame
	await create_timer(0.6).timeout
	var ring: AudioStreamPlayer3D = g.sounds.phone_ring
	var hum := AudioServer.get_bus_index("Hum")
	check(AudioServer.get_bus_volume_db(hum) < -9.0, "the room tone ducks while the phone rings")
	check(ring.bus == "reception", "the phone rings from the desk, with reception's reverb")
	g.use("phone")
	await create_timer(0.6).timeout
	check(AudioServer.get_bus_volume_db(hum) > -1.0, "and comes back after")

	var c := Vector2i(11, 4)
	g.player.position = g.level.center(c) + Vector3(-2, 0, 0)
	var beyond: AudioStreamPlayer3D = g._sound("knock", false, g.level.center(c) + Vector3(2, 1, 0))
	await physics_frame
	await physics_frame
	check(beyond.bus == "records_muffled", "a shut door muffles what is behind it")
	g.toggle_door(c)
	for i in 60: await physics_frame
	beyond = g._sound("knock", false, g.level.center(c) + Vector3(2, 1, 0))
	await physics_frame
	await physics_frame
	check(beyond.bus == "records", "and an open one does not")

	var p: Player = g.player
	p.position = g.level.center(Vector2i(7, 4))
	p.rotation.y = -PI / 2
	Input.parse_input_event(key(KEY_W, true))
	Input.parse_input_event(key(KEY_SHIFT, true))
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	check(p.velocity.length() > 0.0 and p.velocity.length() < Player.WALK, "you build up speed")
	for i in 40: await physics_frame
	await create_timer(0.5).timeout
	check(g.base_fov > 77.0, "sprinting widens the view")
	Input.parse_input_event(key(KEY_W, false))
	Input.parse_input_event(key(KEY_SHIFT, false))
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	check(p.velocity.length() > 0.0, "and glide to a stop")
	p.stamina = 0.0
	p.winded = true
	await create_timer(1.0).timeout
	check(g.breathing.volume_db > -8.0, "being out of breath is audible")
	g.queue_free()
	await process_frame

func key(code: Key, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	return e

# M13 and M14: the passage shifts, and the pencil decides the ambush.
func loop_and_lead() -> void:
	for draw in [false, true]:
		var g: Node = load("res://main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		g.use("phone")
		g.toggle_wall("A")
		check(g.toggle_wall("B") and g.lead == 0, "drawing wears the lead down")
		g.toggle_wall("B")
		check(not g.toggle_wall("C"), "a blunt pencil draws nothing")
		g.sharpen()
		check(g.lead == 2, "sharpening refills it")
		g.use("key")
		g.enemy_delay = 100.0
		var records: Dictionary = g.level.room_at(Vector2i(12, 4))
		g.player.position = g.level.center(Vector2i(12, 6))
		await process_frame
		await physics_frame
		check(g.lurking and g.level.cell_of(g.enemy.position) == Vector2i(9, 8), "she is waiting in the alcove")
		g.toggle_door(Vector2i(5, 6))
		if draw:
			check(g.toggle_wall("C"), "the alcove can be drawn shut")
		await go(g, [Vector2i(5, 6), Vector2i(4, 6), Vector2i(4, 4), Vector2i(1, 4)], 2.3)
		if draw:
			g.use("exit")
			check(g.state == "escaped", "shutting her in, you can walk out")
		else:
			check(g.state == "caught", "walking past an open alcove gets you caught")

		if draw:
			var chair: Node3D = get_nodes_in_group("loose").filter(func(n): return g.is_ancestor_of(n))[0]
			var was := chair.position
			g._enter_room(records)
			g.toggle_door(Vector2i(11, 4))
			g._enter_room(g.level.room_at(Vector2i(7, 6)))
			check(g.passes == 2 and chair.position != was, "second time through, the chair has moved")
			check(get_nodes_in_group("lamp").filter(func(l): return g.is_ancestor_of(l) and l.get_meta("dead", false)).size() == 1, "and a lamp is out")
			check(not g.doors[Vector2i(11, 4)].open, "and an open door has shut")
		g.queue_free()
		await process_frame

# M15: the dark, her sight and dawdling wear you down; light brings you back.
func nerve() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var fx: Node = root.get_node("PostFX")
	g.player.position = g.level.center(Vector2i(1, 2))
	await create_timer(0.5).timeout
	check(g.dread == 0.0, "with the flashlight on you keep your nerve")
	g.player.torch.visible = false
	g.player.position = g.level.center(Vector2i(4, 6))
	await create_timer(1.5).timeout
	check(not g.in_lamplight() and g.dread > 0.05, "standing in the dark wears you down")
	g.dread = 0.6
	await process_frame
	await process_frame
	check(fx.material.get_shader_parameter("narrow") > 0.3, "and your sight closes in")
	g.player.position = g.level.center(Vector2i(2, 4))
	await create_timer(1.0).timeout
	check(g.in_lamplight() and g.dread < 0.55, "a lamp brings it back")
	g.stall = 100.0
	g.dread = 0.0
	g.player.torch.visible = true
	await create_timer(1.0).timeout
	check(g.dread > 0.0, "dawdling tells on you")
	g.dread = 0.95
	await process_frame
	await process_frame
	check(g.blackout > 0.0 and not g.player.torch.visible, "at the limit the flashlight gives out")
	await create_timer(3.5).timeout
	check(g.player.torch.visible, "and comes back")
	g._caught()
	await process_frame
	await process_frame
	check(g.dread == 0.0 and fx.material.get_shader_parameter("narrow") == 0.0, "the ending clears it")
	g.queue_free()
	await process_frame

# Each objective leaves the building visibly and audibly different.
func wrong_building() -> void:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	var records := Vector2i(11, 4)
	var service := Vector2i(5, 6)
	var lamps := func(id: String) -> Array:
		return get_nodes_in_group("lamp").filter(
			func(l): return g.is_ancestor_of(l) and l.get_meta("room", "") == id)
	check(g.wrong == 0 and g.wrong_tape == 0.0, "nothing is wrong at the start")
	g.use("phone")
	check(g.wrong == 1 and lamps.call("corridor")[0].get_meta("wrong") == "flicker", "answering sets the corridor stuttering")
	check(g.doors[records].drifted and not g.doors[records].open, "the records door creeps ajar")
	g.use("phone")
	check(g.wrong == 1, "the same step is not counted twice")
	g.read_note("old")
	check(g.note.text.contains("do not answer"), "the note has changed its mind")
	g.close_note()
	g.use("key")
	for i in 120: await physics_frame
	var ceiling: OmniLight3D = lamps.call("reception")[0]
	check(g.wrong == 2 and ceiling.light_energy == 0.0 and g.lamp_out(ceiling), "the key kills the reception light")
	check(not ceiling.get_node(ceiling.get_meta("glow")).visible, "and its bulb stops glowing")
	check(g.doors[service].drifted, "the service door waits ajar")
	check(g.wrong_pitch < 0.9 and g.tones[0].pitch_scale < 0.97, "the hum sags")
	g.read_note("old")
	check(g.note.text.contains("You answered"), "the note changes again")
	g.level.wrongness = [{"at": 1, "ajar": [[2, 2]], "lamps": {"attic": "dead"}}]
	check(Lint.wrongness_errors(g.level).size() == 2, "lint rejects a bad wrongness stage")
	g.queue_free()
	await process_frame

func _initialize() -> void:
	var level := Level.read("res://levels/opening.json")
	check(Lint.errors(level).is_empty(), "opening passes the lint %s" % [Lint.errors(level)])
	var good: Array = level.grid.duplicate()
	level.grid[4] = level.grid[4].replace("A", "#")
	check(not Lint.finishable(level), "lint rejects a sealed level")
	level.grid = good.duplicate()
	level.grid[4] = level.grid[4].replace("A", "b")
	check(Lint.finishable(level), "lint accepts an open pencil doorway")
	level.grid = good
	var events: Array = level.events
	level.events = events.filter(func(e): return e.on != "use:key")
	check(not Lint.finishable(level), "lint rejects a level whose key can never be taken")
	level.events = events
	level.rooms[0].lights = [[0, 0]]
	check(Lint.errors(level).any(func(e): return e.ends_with("inside a wall")), "lint rejects a light inside a wall")
	level.props = [{"id": "piano", "cell": [1, 2], "side": "w"}]
	check(not Lint.errors(level).is_empty(), "lint rejects a prop outside the kit")

	await process_frame
	var fx: Node = root.get_node_or_null("PostFX")
	check(fx != null and fx.layer == 1, "the VHS filter is an autoload, above any scene")
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_NEAREST, "3D is upscaled with nearest filtering")

	check(level.locked(Vector2i(5, 6), {}) and not level.locked(Vector2i(5, 6), {"key": true}), "the service door needs the key")
	level.locks = [{"cell": [2, 2], "needs": "key"}]
	check(not Lint.errors(level).is_empty(), "lint rejects a lock that is not on a doorway")

	await interactions()
	await back_way()
	await dormant()
	await title_and_fear()
	await presence()
	await sound_and_feel()
	await loop_and_lead()
	await nerve()
	await wrong_building()

	for use_wall in [false, true]:
		var g: Node = load("res://main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		check(not g.toggle_wall("A"), "walls are locked until the phone is answered")
		g.use("phone")
		check(not g.toggle_wall("B"), "no line to draw with at first")
		check(g.toggle_wall("A") and g.lines == 1, "erasing frees a line")
		var door: Vector2i = Vector2i(11, 4)
		g.toggle_door(door)
		await physics_frame
		await go(g, [Vector2i(4, 4), Vector2i(12, 4)])
		if not use_wall:
			g.toggle_door(door)  # shut it behind you
		g.use("key")
		if use_wall:
			check(g.toggle_wall("B"), "her doorway can be drawn shut")
			await go(g, [Vector2i(4, 4), Vector2i(1, 4)])
			check(g.state == "hunted", "shutting her in gets you to the exit")
			g.use("exit")
			check(g.state == "escaped", "the exit event wins")
		else:
			for i in 700: await physics_frame
			check(g.state == "caught", "standing still gets you caught")
			check(g.doors[Vector2i(11, 4)].open, "she opens the door on her way")
		g.queue_free()
		await process_frame
	await cave()
	quit(1 if fails else 0)

func cave() -> void:
	var l := Level.read("res://rescue/cave.json")
	check(Lint.layout_errors(l).is_empty(), "the cave passes the layout lint %s" % [Lint.layout_errors(l)])
	var c: Node = load("res://rescue/cave.tscn").instantiate()
	root.add_child(c)
	for i in 30:
		await physics_frame
	check(c.player.is_on_floor() or c.player.position.y > -0.1, "the player stands in the cave")
	check(c.find_children("*", "MeshInstance3D", true, false).size() > 0, "the cave has walls")
	c.free()
