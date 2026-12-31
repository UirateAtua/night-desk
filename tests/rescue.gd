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
	quit(1 if fails else 0)
