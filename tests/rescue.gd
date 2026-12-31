extends SceneTree
# Checks for The Rescue, S1 to S5.  godot --headless -s tests/rescue.gd

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func ticks(n: int) -> void:
	for i in n: await physics_frame

func cave() -> Node:
	var c: Node = load("res://rescue/cave.tscn").instantiate()
	root.add_child(c)
	await ticks(5)
	return c

func _initialize() -> void:
	await process_frame
	var level := Level.read("res://rescue/cave.json")
	check(Lint.layout_errors(level).is_empty(), "the cave passes the layout lint %s" % [Lint.layout_errors(level)])

	# S1
	var s := Survival.new()
	for i in 90: s.step(1.0)
	check(s.warmth == 0.0 and s.warning().contains("heater is off"), "with the heater off you freeze, and are told why")
	s = Survival.new()
	s.heater = true
	for i in 70: s.step(1.0)
	check(s.battery == 0.0, "heater and high lamp empty the battery in little over a minute")
	s = Survival.new()
	s.heater = true
	s.lamp = 1
	for i in 100: s.step(1.0)
	check(s.battery > 0.0, "turning the lamp down makes it last")
	s.battery = 0.0
	s.warmth = 0.1
	s.cranking = true
	for i in 8: s.step(1.0)
	s.cranking = false
	for i in 10: s.step(1.0)
	check(s.warmth > 0.3 and not s.dead(), "cranking gets you back from a flat battery")

	var c := await cave()
	var p: Player = c.player
	c.survival.warmth = 0.1
	await ticks(3)
	await process_frame
	await process_frame
	check(p.speed_scale < 0.7, "cold slows you")
	check(root.get_node("PostFX").material.get_shader_parameter("frost") > 0.5, "and frosts the view")
	c.survival.warmth = 0.0
	c.survival.numb = 7.9
	await ticks(12)
	check(c.state == "dead" and c.ending.text.contains("heater was off"), "freezing ends it and names the cause")
	c.free()

	# S2
	c = await cave()
	p = c.player
	var plug: Node3D = c.ice[0].node
	p.position = c.level.center(Vector2i(11, 5))
	p.rotation.y = PI
	await ticks(240)
	check(c.ice.size() == 1, "the ice holds without heat")
	c.flare_key()
	check(c.flares == 1 and c.held.lamp.shadow_enabled, "a flare is struck, with hard shadows")
	await ticks(240)
	check(c.ice.is_empty() and not is_instance_valid(plug), "flare heat melts the ice")
	c.flare_key()
	await ticks(90)
	check(c.held == null, "it can be thrown")
	c.free()

	# S3
	var ear := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var ahead := Radio.signal_at(Radio.CALL, ear, Vector3(0, 0, -10))
	check(ahead > Radio.signal_at(Radio.CALL, ear, Vector3(10, 0, 0)), "signal is strongest facing the caller")
	check(ahead > Radio.signal_at(Radio.CALL + 3, ear, Vector3(0, 0, -10)), "and on the right frequency")
	check(Radio.signal_at(30, ear, Vector3(0, 0, -10)) == 0.0, "nothing far off it")
	check(Radio.signal_at(Radio.CALL, ear, Vector3(0, 0, -4)) > ahead, "and stronger closer")

	# S4
	var m := Mimic.new()
	var sent: Array = []
	var clips := []
	for stage in 5:
		if stage == 2: sent.append("check_2")
		clips.append([m.stage, m.next(sent, "flare")])
		m.tick(Mimic.GAP + 1, sent)
		check(m.stage == stage + 1, "stage %d waits until it is heard" % (stage + 1))
		m.heard()
		m.tick(0.1, sent)
	check(clips[1][1].clip == clips[2][1].clip and clips[2][1].pitch < 1.0, "the repeat comes back pitched down")
	check(clips[3][1].clip == "check_2" and clips[4][1].clip == "know_flare", "then your words, then your next words")
	m = Mimic.new()
	m.stage = 3
	m.heard()
	m.tick(Mimic.GAP + 1, [])
	check(m.stage == 3, "it cannot play back what you never said")
	for id in JSON.parse_string(FileAccess.get_file_as_string("res://rescue/lines.json")):
		if not ResourceLoader.exists("res://audio/rescue/%s.wav" % id):
			check(false, "missing voice " + id)

	# S5: tie off at the junction, go on, come back.
	c = await cave()
	p = c.player
	c.survival.heater = true
	c.clip("junction", c.level.center(Vector2i(6, 3)))
	for cell in [Vector2i(7, 3), Vector2i(8, 3), Vector2i(9, 3), Vector2i(9, 4), Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 5)]:
		p.position = c.level.center(cell)
		await ticks(2)
	var run: Dictionary = c.rope.runs[0]
	check(run.points.size() > 5 and c.rope.shown(run) == run.points, "the rope pays out behind you")
	var path: PackedVector3Array = run.points.duplicate()
	c.away = 6.5
	await ticks(2)
	check(c.rope.stage == 1, "first it is only tighter")
	c.away = 12.5
	await ticks(2)
	check(c.rope.stage == 2, "then the knot is different")
	c.away = 14.0
	await ticks(2)
	check(c.rope.stage == 2 and not c.called_back, "no jump ahead of the slower changes")
	c.away = 21.0
	p.position = c.level.center(Vector2i(13, 6))
	await ticks(2)
	check(c.rope.stage == 4 and c.called_back, "far enough on, you hear yourself behind you")
	p.position = c.level.center(Vector2i(7, 3))
	await ticks(2)
	check(c.answered and c.say_text.contains("still moving forward"), "and the radio says what you never did")
	check(c.rope.shown(c.rope.runs[0]) == c.rope.lure and path[1].distance_to(c.rope.lure[1]) > 1.0, "the rope leads down a passage you did not take")
	c.free()

	# The whole way, there and back.
	c = await cave()
	p = c.player
	p.position = c.level.center(c.level.find("P")[0])
	p.position = c.level.center(Vector2i(11, 9))
	await ticks(2)
	check(c.found, "you reach the caller")
	p.position = c.level.center(c.level.find("P")[0])
	await ticks(2)
	check(c.state == "out", "and can get back out")
	c.free()
	await areas()
	await dark()
	await trek()
	quit(1 if fails else 0)

func route() -> Node:
	var c: Node = load("res://rescue/route.tscn").instantiate()
	root.add_child(c)
	await ticks(5)
	return c

func caller(c: Node) -> Vector2i:
	return Vector2i(c.data.caller[0], c.data.caller[1])

# The rock is drawn round the grid: it must close you in without eating into it.
func walls(c: Node) -> void:
	var inside := true
	var closed := true
	for y in c.level.grid.size():
		for x in c.level.grid[y].length():
			var cell := Vector2i(x, y)
			if c.level.at(cell) == "#":
				continue
			var mid: Vector3 = c.level.center(cell)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var edge := Vector2(mid.x, mid.z) + Vector2(d) * 0.99
				inside = inside and c.rock._sample(c.rock.field, edge) < 0.0
				var from := Transform3D(Basis.IDENTITY, mid + Vector3(0, 0.05, 0))
				if c.level.at(cell + d) == "#":
					closed = closed and c.player.test_move(from, Vector3(d.x, 0, d.y) * 5.0)
	check(inside, "no rock stands inside a walkable cell")
	check(closed, "and there is no gap in the walls")

# S6
func areas() -> void:
	var level := Level.read("res://rescue/route.json")
	check(Lint.layout_errors(level).is_empty(), "the route passes the layout lint %s" % [Lint.layout_errors(level)])
	var ids := level.rooms.map(func(r): return r.id)
	check(ids == ["entrance", "descent", "hollow", "camp", "deep", "source"], "six areas, in order")
	var heights := level.rooms.map(func(r): return r.height)
	check(heights[1] < 2.5 and heights[2] >= 8.0 and heights[5] >= 12.0, "low tunnels against huge caverns")

	var c := await route()
	var p: Player = c.player
	walls(c)
	# Every step of the way there is walked with the real body, so nothing blocks it.
	var way: Array = [c.level.find("P")[0]] + c.level.path(c.level.find("P")[0], caller(c), [])
	var stuck := []
	for i in way.size() - 1:
		var from: Vector3 = c.level.center(way[i]) + Vector3(0, 0.05, 0)
		if p.test_move(Transform3D(Basis.IDENTITY, from), c.level.center(way[i + 1]) - c.level.center(way[i])):
			stuck.append(way[i])
	check(way.size() > 30 and stuck.is_empty(), "the route can be walked end to end %s" % [stuck])
	var seen := {}
	for cell in way:
		seen[c.level.room_at(cell).id] = true
	check(seen.size() == 6, "and passes through all six")
	p.position = c.level.center(Vector2i(17, 11))
	await create_timer(1.8).timeout
	check(c.room_id == "hollow" and is_equal_approx(c.env.fog_density, c.level.presets.cave_hollow.fog_density), "each area has its own air")
	var pack: Dictionary = c.gear[0]
	p.position = pack.home + Vector3(1, 0, 0)
	await ticks(3)
	p.position = c.level.center(c.level.find("P")[0])
	await ticks(3)
	check(pack.moved, "gear is not where you left it")
	c.check_in(3)
	c.recorder()
	check(c.say_text.contains("No sign of anyone"), "the camp recorder has your words")
	c.free()

# S8, and every model in assets/ having a place in the game.
func trek() -> void:
	var c: Node = load("res://rescue/trek.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	await ticks(5)
	var used := {}
	for node in get_nodes_in_group("prop"):
		used[node.get_child(0).scene_file_path.get_file().get_basename()] = true
	var walk: Vector3 = c.MOUTH
	check(c.heading() == 40, "you set off on the bearing to the cave")
	c.survival.heater = true
	var at := Vector3.ZERO
	for i in 3600:
		if not is_instance_valid(c) or c.entering or c.state != "play": break
		at = c.player.position
		var to: Vector3 = walk - at
		c.player.rotation.y = atan2(-to.x, -to.z)
		c.player.velocity = to.normalized() * 3.0
		c.player.move_and_slide()
		await physics_frame
	check(at.distance_to(walk) < 4.0, "the walk ends at the cave mouth %s" % at)
	await ticks(20)
	check(current_scene != null and current_scene.name == "Route", "and leads into the cave")
	for node in get_nodes_in_group("prop"):
		used[node.get_child(0).scene_file_path.get_file().get_basename()] = true
	var missing := Array(DirAccess.get_files_at("res://models/rescue")).filter(
		func(f): return f.ends_with(".glb") and not used.has(f.get_basename()))
	check(missing.is_empty(), "every model is in the game %s" % [missing])
	current_scene.free()

# S7
func dark() -> void:
	var c := await route()
	var p: Player = c.player
	check(c.thing.state == "waiting" and not c.thing.visible, "it is not seen on the way down")
	p.position = c.level.center(caller(c))
	await ticks(3)
	check(c.thing.state == "hunting" and c.thing.position.distance_to(p.position) > 8.0, "finding the radio wakes it")
	c.radio.voice.stop()
	for i in 1500:
		if c.state != "play" or c.thing.state == "gone": break
		c.call_wait = 100.0
		await physics_frame
	check(c.state == "dead" or c.thing.state == "gone", "the chase ends one way or the other")
	c.free()

	# Heard: it comes to you.
	c = await route()
	p = c.player
	c.survival.heater = true
	p.position = c.level.center(caller(c))
	await ticks(3)
	for i in 900:
		if c.state != "play": break
		c.thing.noise(p.position, "run")
		await physics_frame
	check(c.state == "dead" and c.ending.text.contains("SOMETHING"), "keep making noise and it has you")
	c.free()

	# A flare holds it off; silence loses it.
	c = await route()
	p = c.player
	c.survival.heater = true
	p.position = c.level.center(caller(c))
	await ticks(3)
	c.flare_key()
	for i in 600:
		c.thing.noise(p.position, "run")
		await physics_frame
	check(c.state == "play" and c.thing.position.distance_to(p.position) > 4.0, "a flare holds it off")
	c.call_wait = 100.0
	c.radio.voice.stop()
	for i in 560: await physics_frame
	check(c.thing.state == "gone" and c.state == "play", "give it nothing to hear and it loses you")
	c.free()
