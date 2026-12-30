extends SceneTree
# Saves one PNG per room into photos/. Needs a display:
# godot -s tools/photo.gd
func _initialize() -> void:
	DirAccess.make_dir_absolute("res://photos")
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	for room in g.level.rooms:
		var r: Array = room.rect
		var from: Vector3 = g.level.center(Vector2i(r[0], r[1] + r[3] - 1))
		var to: Vector3 = g.level.center(Vector2i(r[0] + r[2] - 1, r[1]))
		if from.is_equal_approx(to):
			continue
		g.player.position = from
		g.player.rotation.y = atan2(from.x - to.x, from.z - to.z)
		for i in 8: await process_frame
		root.get_texture().get_image().save_png("res://photos/%s.png" % room.id)
	quit()
