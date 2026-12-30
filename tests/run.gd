extends SceneTree
# godot --headless -s tests/run.gd : plays the three outcomes without input.
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: fails += 1

func fresh() -> Node:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	return game

# Walks the player along points at running speed while the game keeps ticking.
func go(game: Node, points: Array) -> void:
	for p in points:
		var goal := Vector3(p.x, game.player.position.y, p.y)
		while game.player.position.distance_to(goal) > 0.05 and game.state != "caught":
			game.player.position = game.player.position.move_toward(goal, 3.6 / 60.0)
			await physics_frame

func _initialize() -> void:
	for use_wall in [false, true]:
		var g = await fresh()
		check(not g.toggle_wall("A"), "walls are locked until the phone is answered")
		g.answer_phone()
		check(not g.toggle_wall("B"), "no line to draw with at first")
		check(g.toggle_wall("A") and g.lines == 1, "erasing frees a line")
		await go(g, [Vector2(3, 0), Vector2(21, 0)])
		g.take_key()
		if use_wall:
			check(g.toggle_wall("B"), "her doorway can be drawn shut")
			await go(g, [Vector2(3, 0), Vector2(-3, 0)])
			check(g.state == "hunted", "shutting her in gets you to the exit")
		else:
			for i in 600: await physics_frame
			check(g.state == "caught", "standing still gets you caught")
		g.queue_free()
		await process_frame
	quit(1 if fails else 0)
