@tool
class_name LevelBuilder
# Builds a level's fixed geometry under `root`. Used by the game and by tools/bake.gd.
# Pencil walls are not built here: they change during play.

const H := 3.0
static var materials := {}

const PSX := preload("res://psx.gdshader")
const CUT := 0.5  # box faces are cut this small, or affine warping swims badly

static func material(look) -> ShaderMaterial:
	if materials.has(look):
		return materials[look]
	var m := ShaderMaterial.new()
	m.shader = PSX
	if look.begins_with("#"):
		m.set_shader_parameter("albedo", Color(look))
		m.set_shader_parameter("glow", Color(look))
	else:
		m.set_shader_parameter("albedo_tex", load("res://textures/%s.png" % look))
		m.set_shader_parameter("world_scale", 0.5)
	materials[look] = m
	return m

# A flat colour that takes the light, unlike "#..." which glows by itself.
static func matte(hex: String) -> ShaderMaterial:
	var key := "~" + hex
	if not materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = PSX
		m.set_shader_parameter("albedo", Color(hex))
		materials[key] = m
	return materials[key]

# S10: cave walls bulge and break up. Offsets depend only on where a point is in
# the world, so neighbouring faces still meet, and fade out at floor and roof.
static func rough(mesh: MeshInstance3D, bottom: float, top: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.55
	var arrays := (mesh.mesh as PlaneMesh).get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var at := mesh.transform * points[i]
		var fade := clampf((at.y - bottom) / 0.6, 0.0, 1.0) * clampf((top - at.y) / 0.6, 0.0, 1.0)
		var push := Vector3(noise.get_noise_3dv(at), 0, noise.get_noise_3dv(at + Vector3(31, 7, 13))) * 0.55 * fade
		points[i] += mesh.basis.inverse() * push
	arrays[Mesh.ARRAY_VERTEX] = points
	var shaped := ArrayMesh.new()
	shaped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tool := SurfaceTool.new()
	tool.create_from(shaped, 0)
	tool.generate_normals()
	mesh.mesh = tool.commit()

static func box(root: Node3D, pos: Vector3, size: Vector3, look, solid := true) -> Node3D:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.position = pos
	if look != null:
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = size
		mesh.mesh.subdivide_width = ceili(size.x / CUT) - 1
		mesh.mesh.subdivide_height = ceili(size.y / CUT) - 1
		mesh.mesh.subdivide_depth = ceili(size.z / CUT) - 1
		mesh.material_override = material(look)
		body.add_child(mesh)
	if solid:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.add_child(shape)
	root.add_child(body)
	return body

# The visible side of a wall: one flat sheet on the cell edge. Drawing the
# collision box instead would leave end faces that flicker at corners.
static func _face(root: Node3D, mid: Vector3, d: Vector2i, look: String, tall := H, base := 0.0) -> void:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(Level.CELL, tall)
	plane.orientation = PlaneMesh.FACE_Z
	plane.subdivide_width = ceili(Level.CELL / CUT) - 1
	plane.subdivide_depth = ceili(tall / CUT) - 1
	mesh.mesh = plane
	mesh.material_override = material(look)
	mesh.position = mid + Vector3(d.x, 0, d.y) * (Level.CELL / 2) + Vector3(0, base + tall / 2, 0)
	mesh.rotation.y = atan2(-d.x, -d.y)
	if look == "rock" or look == "ice":
		rough(mesh, base, base + tall)
	root.add_child(mesh)

static func model(root: Node3D, id: String, pos: Vector3, turn := 0.0, scale := 1.0) -> Node3D:
	var node: Node3D = load("res://models/%s.glb" % id).instantiate()
	node.position = pos
	node.rotation.y = turn
	node.scale = Vector3.ONE * scale
	root.add_child(node)
	return node

static func bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = mesh.transform
		var parent: Node3D = mesh.get_parent()
		while parent != node:
			t = parent.transform * t
			parent = parent.get_parent()
		var b: AABB = t * mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

# Gives imported models the PSX shader, keeping each one's texture and colour.
static func retro(root: Node) -> void:
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var from = mesh.get_active_material(i)
			if not from is BaseMaterial3D:
				continue  # already PSX, or the dust
			if not materials.has(from):
				var m := ShaderMaterial.new()
				m.shader = PSX
				m.set_shader_parameter("albedo_tex", from.albedo_texture)
				m.set_shader_parameter("albedo", from.albedo_color)
				materials[from] = m
			mesh.set_surface_override_material(i, materials[from])

static func light(root: Node3D, pos: Vector3, color: Color, energy: float, reach: float, flicker := 0.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta("base", energy)
	l.set_meta("flicker", flicker)
	l.add_to_group("lamp", true)
	root.add_child(l)
	return l

static func build(level: Level, root: Node3D) -> void:
	var k := Level.CELL
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if level.at(c) == "#":
				continue
			var look: Dictionary = level.presets[level.room_at(c).get("preset", "hallway_dim")]
			var mid := level.center(c)
			box(root, mid + Vector3(0, -0.1, 0), Vector3(k, 0.2, k), look.floor)
			var h := level.height(c, H)
			box(root, mid + Vector3(0, h + 0.1, 0), Vector3(k, 0.2, k), look.get("ceiling", "ceiling"), false)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if level.at(c + d) == "#":
					var size := Vector3(0.2, h, k) if d.x != 0 else Vector3(k, h, 0.2)
					box(root, mid + Vector3(d.x, 0, d.y) * (k / 2 + 0.1) + Vector3(0, h / 2, 0), size, null)
					_face(root, mid, d, look.wall, h)
				elif level.height(c + d, H) < h:  # the rock above a lower opening
					var low := level.height(c + d, H)
					_face(root, mid, d, look.wall, h - low, low)
			match level.at(c):
				"D": _doorway(root, level, c, look.wall)
				"S": model(root, "stairs_wood", mid, PI / 2, 1.3)
				"T": _desk(root, mid)
				"K":
					model(root, "desk_metal", mid + Vector3(0.55, 0, 0), -PI / 2)
					box(root, mid + Vector3(0.55, 0.4, 0), Vector3(0.7, 0.8, 1.4), null)
					model(root, "key_old", mid + Vector3(0.45, 0.78, 0), 0.6, 1.8)
					light(root, mid + Vector3(0.1, 1.4, 0), Color("ffd27a"), 0.5, 2.5)
				"X":
					model(root, "door_frame", mid - Vector3(k / 2 - 0.1, 0, 0), PI / 2, 1.1)
					box(root, mid + Vector3(-k / 2 + 0.1, 2.55, 0), Vector3(0.05, 0.18, 0.5), "#8c1d14", false)
					light(root, mid + Vector3(-0.4, 2.4, 0), Color(1.0, 0.1, 0.05), 0.8, 4)
	for room in level.rooms:
		var look: Dictionary = level.presets[room.preset]
		for cell in room.lights:
			var at := level.center(Vector2i(cell[0], cell[1]))
			var lamp := light(root, at + Vector3(0, 2.2, 0), Color(look.light), look.energy, 6, look.flicker)
			lamp.set_meta("room", room.id)
			if look.get("bulbs", true):  # a cave has a faint glow and no fitting
				model(root, "bulb_hanging", at + Vector3(0, H - 1.11 * 0.6, 0), 0.0, 0.6)
				var glow := box(root, at + Vector3(0, H - 0.64, 0), Vector3(0.07, 0.09, 0.07), "#" + look.light, false)
				lamp.set_meta("glow", lamp.get_path_to(glow) if lamp.is_inside_tree() else NodePath("../" + glow.name))
	for prop in level.props:
		_prop(root, level, prop)
	for screen in level.screens:  # reaches just past half way: walk round it
		var toward := Vector3(0, 0, -1).rotated(Vector3.UP, Kit.SIDES[screen.side]).round()
		var at := level.center(Vector2i(screen.cell[0], screen.cell[1])) + Vector3(0.8, 1.5, 0)
		box(root, at + toward * 0.4, Vector3(0.05, H, 1.2), "concrete", false)

static func _desk(root: Node3D, mid: Vector3) -> void:
	model(root, "desk_metal", mid)
	box(root, mid + Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.7), null)
	model(root, "desk_phone", mid + Vector3(0.2, 0.79, 0.05))
	model(root, "crt", mid + Vector3(-0.42, 0.79, -0.06), 0.25)
	light(root, mid + Vector3(0.5, 1.3, 0), Color("ffaa55"), 1.0, 5)

# A frame with the gaps either side filled, turned to span the passage.
static func _doorway(root: Node3D, level: Level, c: Vector2i, wall: String) -> void:
	var across := level.at(c + Vector2i.LEFT) != "#"
	var turn := PI / 2 if across else 0.0
	var mid := level.center(c)
	model(root, "door_frame", mid, turn)
	for s in [-1.0, 1.0]:
		var offset := Vector3(s * 0.785, H / 2, 0).rotated(Vector3.UP, turn)
		box(root, mid + offset, Vector3(0.43, H, 0.16).rotated(Vector3.UP, turn).abs(), wall)
	box(root, mid + Vector3(0, 2.59, 0), Vector3(1.14, 0.82, 0.16).rotated(Vector3.UP, turn).abs(), wall, false)

static func _prop(root: Node3D, level: Level, prop: Dictionary) -> void:
	var info: Dictionary = Kit.PROPS[prop.id]
	var turn: float = Kit.SIDES[prop.side]
	var node := model(root, info.model, Vector3.ZERO, turn + info.get("turn", 0.0), info.get("scale", 1.0))
	node.rotation.x = info.get("tilt", 0.0)
	var b: AABB = Transform3D(node.transform.basis) * bounds(node)  # rotated and scaled, at the origin
	# Push the model until its back touches the wall.
	var toward := Vector3(0, 0, -1).rotated(Vector3.UP, turn).round()
	var reach := maxf(b.position.dot(toward), b.end.dot(toward))
	node.position = level.center(Vector2i(prop.cell[0], prop.cell[1])) + toward * (Level.CELL / 2 - reach - info.get("out", 0.0)) + Vector3(0, info.get("y", 0.0), 0)
	if prop.get("loose", false):  # it is not always where you left it
		node.add_to_group("loose", true)
	if prop.has("text"):  # readable; main.gd makes it usable
		node.set_meta("note", prop.text)
		node.add_to_group("note", true)
	if info.get("solid", false):
		box(root, node.position + b.get_center(), b.size, null)
