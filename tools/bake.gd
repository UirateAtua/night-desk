extends SceneTree
# godot --headless -s tools/bake.gd -- opening
# Writes levels/baked/<name>.tscn. Hand-tune it in the editor, then add
# "scene": "res://levels/baked/<name>.tscn" to the level file to use it.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var name := args[0] if args.size() > 0 else "opening"
	var out := "res://levels/baked/%s.tscn" % name
	if FileAccess.file_exists(out) and not "--force" in args:
		printerr(out, " exists; pass --force to overwrite your hand edits")
		quit(1)
		return
	var root := Node3D.new()
	root.name = name
	LevelBuilder.build(Level.read("res://levels/%s.json" % name), root)
	_own(root, root)
	DirAccess.make_dir_recursive_absolute("res://levels/baked")
	var scene := PackedScene.new()
	scene.pack(root)
	var err := ResourceSaver.save(scene, out)
	print("baked " if err == OK else "failed ", out)
	root.free()
	quit(err)

func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		if child.scene_file_path == "":
			_own(child, root)
