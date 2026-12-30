extends SceneTree
# godot --headless -s tests/run.gd : lints the level and plays both outcomes.
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: fails += 1

# Walks the player between cell centres at running speed while the game ticks.
func go(game: Node, cells: Array) -> void:
	for c in cells:
		var goal: Vector3 = game.level.center(c)
		goal.y = game.player.position.y
		while game.player.position.distance_to(goal) > 0.05 and game.state != "caught":
			game.player.position = game.player.position.move_toward(goal, 3.6 / 60.0)
			await physics_frame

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
	level.props = [{"id": "piano", "cell": [1, 2], "side": "w"}]
	check(not Lint.errors(level).is_empty(), "lint rejects a prop outside the kit")

	await process_frame
	var fx: Node = root.get_node_or_null("PostFX")
	check(fx != null and fx.layer == 1, "the VHS filter is an autoload, above any scene")
	check(root.scaling_3d_mode == Viewport.SCALING_3D_MODE_NEAREST, "3D is upscaled with nearest filtering")

	for use_wall in [false, true]:
		var g: Node = load("res://main.tscn").instantiate()
		root.add_child(g)
		await process_frame
		check(not g.toggle_wall("A"), "walls are locked until the phone is answered")
		g.use("phone")
		check(not g.toggle_wall("B"), "no line to draw with at first")
		check(g.toggle_wall("A") and g.lines == 1, "erasing frees a line")
		await go(g, [Vector2i(4, 4), Vector2i(12, 4)])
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
		g.queue_free()
		await process_frame
	quit(1 if fails else 0)
