class_name Dressing
# What earlier people left behind, built from plain boxes.

static func make(root: Node3D, kind: String, at: Vector3, height: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	match kind:
		"campfire":  # cold, and frosted over
			if not root.get("rock"):  # the route rings it with the cave's stones
				for i in 8:
					var a := TAU * i / 8.0
					_box(n, Vector3(cos(a) * 0.4, 0.06, sin(a) * 0.4), Vector3(0.18, 0.12, 0.16), "#55605a")
			for a in [0.3, 1.9]:
				_box(n, Vector3(0, 0.08, 0), Vector3(0.6, 0.08, 0.09), "#1c120d").rotation.y = a
			_box(n, Vector3(0, 0.13, 0), Vector3(0.2, 0.03, 0.2), "#9fc4d8")
		"tent":
			for side in [-1.0, 1.0]:
				var flap := _box(n, Vector3(side * 0.28, 0.35, 0), Vector3(0.05, 0.85, 1.2), "#4a1210")
				flap.rotation.z = side * 0.7
		"jacket":
			_box(n, Vector3(0, 0.07, 0), Vector3(0.55, 0.12, 0.45), "#8c1d14")
			_box(n, Vector3(0.36, 0.05, 0.1), Vector3(0.35, 0.08, 0.13), "#4a1210").rotation.y = 0.5
		"pack":
			_box(n, Vector3(0, 0.2, 0), Vector3(0.34, 0.4, 0.24), "#31473a")
			_box(n, Vector3(0, 0.44, 0), Vector3(0.3, 0.08, 0.2), "#203128")
		"broken_kit":
			_box(n, Vector3(0, 0.08, 0), Vector3(0.45, 0.14, 0.3), "#3d4543")
			_box(n, Vector3(0.1, 0.19, -0.12), Vector3(0.45, 0.03, 0.3), "#55605a").rotation.x = 0.8
			_box(n, Vector3(0.4, 0.02, 0.2), Vector3(0.16, 0.03, 0.05), "#9aa092")
		"spent_flare":
			_box(n, Vector3(0, 0.03, 0), Vector3(0.04, 0.04, 0.2), "#4a1210").rotation.y = 0.9
			_box(n, Vector3(0.1, 0.005, 0.09), Vector3(0.3, 0.01, 0.3), "#101316")
		"rope_anchor":
			_box(n, Vector3(0, 0.45, 0), Vector3(0.08, 0.9, 0.08), "#737c72")
			_box(n, Vector3(0, 0.85, 0), Vector3(0.22, 0.06, 0.06), "#9aa092")
		"recorder":
			_box(n, Vector3(0, 0.06, 0), Vector3(0.26, 0.12, 0.18), "#1b2023")
			_box(n, Vector3(0.08, 0.13, 0), Vector3(0.03, 0.02, 0.03), "#c0101c")
		"scrawl":  # a sheet pinned to the rock
			LevelBuilder.box(n, Vector3(0, 1.3, 0), Vector3(0.45, 0.35, 0.03), "snow", false)
			for i in 3:
				_box(n, Vector3(-0.02 * i, 1.39 - 0.09 * i, 0.02), Vector3(0.32 - 0.05 * i, 0.025, 0.01), "#4a1210")
		"mouth":  # the way out: snow heaped under a pale gap
			_box(n, Vector3(0, 1.0, 0), Vector3(1.1, 1.5, 0.04), "#5d8aa8")
			_box(n, Vector3(-0.08, 1.1, 0.03), Vector3(0.6, 0.9, 0.03), "#9fc4d8")
			for i in 5:
				_box(n, Vector3((i - 2) * 0.36, 0.14 + 0.08 * (i % 2), 0.12), Vector3(0.5, 0.34 + 0.18 * (i % 2), 0.45), "snow").rotation.y = i * 0.6
		"medkit":
			Prop.place(n, "medkit", Vector3.ZERO, 0.35, 0.4, true)
		"column":  # the test levels' square one; the route draws its own
			LevelBuilder.box(n, Vector3(-0.75, height / 2, -0.75), Vector3(0.5, height, 0.5), "rock")
	return n

static func _box(n: Node3D, at: Vector3, size: Vector3, look: String) -> Node3D:
	return LevelBuilder.box(n, at, size, look, false)
