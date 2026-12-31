class_name CaveRock
extends RefCounted
# The cave as rock rather than boxes. The text grid still says where you can
# walk; the walls are drawn round it as one rounded, uneven outline, never
# inside a walkable cell. The roof follows each area's height and eases from one
# to the next, loose rock banks up against the walls, and the drips have left
# cones on floor and roof. What you see is what you collide with.

const STEP := 0.5    # metres between outline samples
const LEVELS := 8    # wall rows from floor to roof
const CHUNK := 8     # samples per mesh, so each one is lit by its own lamps

var level: Level
var nx := 0
var nz := 0
var field := PackedFloat32Array()   # below 0: open air
var outside := PackedFloat32Array() # metres from the nearest walkable cell
var roof := PackedFloat32Array()
var tools := {}      # [chunk, texture] -> SurfaceTool
var solid := PackedVector3Array()
var lumps := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

func _init(from: Level, tight: Array = []) -> void:
	level = from
	lumps.seed = 3
	lumps.frequency = 0.28
	rng.seed = 11
	nx = int(level.grid[0].length() * Level.CELL / STEP) + 1
	nz = int(level.grid.size() * Level.CELL / STEP) + 1
	var bulge := PackedFloat32Array()
	for a in [field, outside, roof, bulge]:
		a.resize(nx * nz)
	for j in nz:
		for i in nx:
			var p := Vector2(i, j) * STEP
			var near := _nearest(p)
			var room: Dictionary = level.room_at(near[1])
			var k := j * nx + i
			outside[k] = near[0]
			roof[k] = room.get("height", 3.0)
			var span: Array = room.get("bulge", [0.3, 0.8])
			bulge[k] = lerpf(span[0], span[1], clampf(lumps.get_noise_2dv(p * 2.0) * 1.4 + 0.5, 0.0, 1.0))
	roof = _blur(roof, 4)
	bulge = _blur(bulge, 2)
	for k in nx * nz:
		var r := bulge[k]
		var p := Vector2(k % nx, k / nx) * STEP
		for cell in tight:  # a squeeze that something has to fill
			var at := level.center(cell)
			if p.distance_to(Vector2(at.x, at.z)) < 2.4:
				r = 0.08
		field[k] = outside[k] - r
	field = _blur(field, 1)
	for k in nx * nz:
		if outside[k] <= 0.001:
			field[k] = minf(field[k], -0.08)
		if k % nx == 0 or k % nx == nx - 1 or k < nx or k >= nx * (nz - 1):
			field[k] = maxf(field[k], 0.1)

# Distance from p to the closest walkable cell, and that cell.
func _nearest(p: Vector2) -> Array:
	var here := Vector2i(floori(p.x / Level.CELL), floori(p.y / Level.CELL))
	var best := 4.0
	var cell := here
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := here + Vector2i(dx, dy)
			if level.at(c) == "#":
				continue
			var low := Vector2(c) * Level.CELL
			var away := p.distance_to(p.clamp(low, low + Vector2.ONE * Level.CELL))
			if away < best:
				best = away
				cell = c
	return [best, cell]

func _blur(from: PackedFloat32Array, passes: int) -> PackedFloat32Array:
	for n in passes:
		var out := from.duplicate()
		for j in range(1, nz - 1):
			for i in range(1, nx - 1):
				var k := j * nx + i
				out[k] = (from[k] * 4.0 + (from[k - 1] + from[k + 1] + from[k - nx] + from[k + nx]) * 2.0
					+ from[k - nx - 1] + from[k - nx + 1] + from[k + nx - 1] + from[k + nx + 1]) / 16.0
		from = out
	return from

func _sample(a: PackedFloat32Array, p: Vector2) -> float:
	var g := (p / STEP).clamp(Vector2.ZERO, Vector2(nx - 1.001, nz - 1.001))
	var i := int(g.x)
	var j := int(g.y)
	var f := g - Vector2(i, j)
	var k := j * nx + i
	return lerpf(lerpf(a[k], a[k + 1], f.x), lerpf(a[k + nx], a[k + nx + 1], f.x), f.y)

# Rubble banks up outside the walkable cells; where you walk it is flat.
func floor_at(p: Vector2) -> float:
	var away := _sample(outside, p)
	if away <= 0.02:
		return 0.0
	return clampf(away * 0.55, 0.0, 0.5) * clampf(lumps.get_noise_2dv(p * 7.0) + 0.9, 0.3, 1.5)

# Vaulted: lower toward the walls, never low enough to bump your head.
func roof_at(p: Vector2) -> float:
	var h := _sample(roof, p)
	var open := clampf(-_sample(field, p) / 2.5, 0.0, 1.0)
	return maxf(2.1, h * (0.72 + 0.28 * open) + lumps.get_noise_2dv(p * 3.0 + Vector2(17, 5)) * h * 0.16)

# The direction into the rock.
func _out(p: Vector2) -> Vector2:
	return Vector2(_sample(field, p + Vector2(0.3, 0)) - _sample(field, p - Vector2(0.3, 0)),
		_sample(field, p + Vector2(0, 0.3)) - _sample(field, p - Vector2(0, 0.3))).normalized()

# A point of the wall above p, `t` of the way from floor to roof. It only ever
# bulges away from you, so the outline is also the nearest the rock comes.
func _wall(p: Vector2, t: float) -> Vector3:
	var y := lerpf(floor_at(p), roof_at(p), t)
	var fade := clampf(minf(t, 1.0 - t) * 5.0, 0.0, 1.0)
	var push := _out(p) * absf(lumps.get_noise_3d(p.x * 4.0, y * 3.5, p.y * 4.0)) * 1.3 * fade
	return Vector3(p.x + push.x, y, p.y + push.y)

# Where the wall is, going from `at` toward `dir`: for things hung or leant on it.
func wall_point(at: Vector3, dir: Vector2, height := 0.0) -> Vector3:
	var p := Vector2(at.x, at.z)
	for i in 80:
		if _sample(field, p + dir * 0.1) >= 0.0:
			break
		p += dir * 0.1
	var top := maxf(0.1, roof_at(p) - floor_at(p))
	var hit := _wall(p, clampf((height - floor_at(p)) / top, 0.0, 1.0))
	return Vector3(hit.x, height, hit.z)

func _tri(a: Vector3, b: Vector3, c: Vector3, inward: Vector3, texture: String) -> void:
	var cross := (b - a).cross(c - a)
	if cross.length() < 0.00001:
		return
	if cross.dot(inward) > 0.0:  # front faces wind clockwise
		var swap := b
		b = c
		c = swap
		cross = -cross
	var mid := (a + b + c) / 3.0
	var key := [Vector2i(int(mid.x / (CHUNK * STEP)), int(mid.z / (CHUNK * STEP))), texture]
	if not tools.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[key] = st
	for v in [a, b, c]:
		tools[key].set_normal(-cross.normalized())
		tools[key].add_vertex(v)

func _ground(p: Vector2) -> String:
	var here := level.room_at(Vector2i(floori(p.x / Level.CELL), floori(p.y / Level.CELL)))
	var patch := lumps.get_noise_2dv(p * 1.6 + Vector2(40, 90))
	if here.get("id", "") == "entrance" and p.x < 4.0 + patch * 2.0:
		return "snow"  # blown in from outside
	return "ice" if patch > 0.05 and _sample(outside, p) <= 0.02 else "rock"

func build(root: Node3D) -> void:
	for j in nz - 1:
		for i in nx - 1:
			_square(i, j)
	for key in tools:
		var mesh := MeshInstance3D.new()
		mesh.mesh = tools[key].commit()
		mesh.material_override = LevelBuilder.material(key[1])
		root.add_child(mesh)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var faces := ConcavePolygonShape3D.new()
	faces.backface_collision = true
	faces.set_faces(solid)
	shape.shape = faces
	body.add_child(shape)
	root.add_child(body)
	var size := Vector3(nx * STEP, 0.4, nz * STEP)
	LevelBuilder.box(root, Vector3(size.x / 2, -0.2, size.z / 2), size, null)
	_drips(root)
	_lamps(root)

# One square of samples (marching squares): floor, roof and any wall through it.
func _square(i: int, j: int) -> void:
	var corners := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
	var points: Array = []   # [position, is on the outline]
	for n in 4:
		var a: Vector2i = corners[n]
		var b: Vector2i = corners[(n + 1) % 4]
		var va := field[a.y * nx + a.x]
		var vb := field[b.y * nx + b.x]
		if va < 0.0:
			points.append([Vector2(a) * STEP, false])
		if (va < 0.0) != (vb < 0.0):
			points.append([(Vector2(a).lerp(Vector2(b), va / (va - vb))) * STEP, true])
	if points.size() < 3:
		return
	var centre := Vector2.ZERO
	for p in points:
		centre += p[0] / points.size()
	var texture := _ground(centre)
	for n in range(1, points.size() - 1):
		var tri := [points[0][0], points[n][0], points[n + 1][0]]
		var low := tri.map(func(p): return Vector3(p.x, floor_at(p), p.y))
		var high := tri.map(func(p): return Vector3(p.x, roof_at(p), p.y))
		_tri(low[0], low[1], low[2], Vector3.UP, texture)
		_tri(high[0], high[1], high[2], Vector3.DOWN, "rock")
	for n in points.size():
		var from: Array = points[n]
		var to: Array = points[(n + 1) % points.size()]
		if not (from[1] and to[1]):
			continue
		var a: Vector2 = from[0]
		var b: Vector2 = to[0]
		var away := _out((a + b) / 2)
		var inward := Vector3(-away.x, 0, -away.y)
		for r in LEVELS:
			var t := float(r) / LEVELS
			var u := float(r + 1) / LEVELS
			_tri(_wall(a, t), _wall(b, t), _wall(b, u), inward, "rock")
			_tri(_wall(a, t), _wall(b, u), _wall(a, u), inward, "rock")
		var up := Vector3(0, 3.0, 0)
		var a0 := Vector3(a.x, 0, a.y)
		var b0 := Vector3(b.x, 0, b.y)
		solid.append_array(PackedVector3Array([a0, b0, b0 + up, a0, b0 + up, a0 + up]))

# A pointed stone: up from the floor, or down from the roof.
static func cone(root: Node3D, at: Vector3, radius: float, length: float, down := false, texture := "rock") -> void:
	var mesh := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = 0.0
	shape.height = length
	shape.radial_segments = 6
	shape.rings = 2
	mesh.mesh = shape
	mesh.material_override = LevelBuilder.material(texture)
	mesh.position = at + Vector3(0, -length / 2 if down else length / 2, 0)
	if down:
		mesh.rotation.x = PI
	root.add_child(mesh)

# Floor to roof, waisted in the middle where the two halves met.
func column(root: Node3D, at: Vector3, radius := 0.55) -> void:
	var top := roof_at(Vector2(at.x, at.z)) + 0.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ring := func(r: int, s: int) -> Vector3:
		var t := r / 9.0
		var a := TAU * (s % 7) / 7.0
		var w := radius * (1.0 - 0.55 * sin(PI * t)) * (1.0 + lumps.get_noise_3d(at.x * 9 + s % 7 * 11, r * 13, at.z * 9) * 0.6)
		return Vector3(cos(a) * w, t * top, sin(a) * w)
	for r in 9:
		for s in 7:
			for v in [ring.call(r, s), ring.call(r, s + 1), ring.call(r + 1, s + 1), ring.call(r, s), ring.call(r + 1, s + 1), ring.call(r + 1, s)]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = LevelBuilder.material("rock")
	mesh.position = at
	root.add_child(mesh)
	LevelBuilder.box(root, at + Vector3(0, 1.5, 0), Vector3(radius, 3, radius), null)

# Water has been at work: clusters at the foot of the walls (outside the cells
# you walk, so they never block the way) and hanging from the roof above them.
func _drips(root: Node3D) -> void:
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if level.at(c) == "#":
				continue
			var room := level.room_at(c)
			var often: float = room.get("drips", 0.3)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if level.at(c + d) != "#" or rng.randf() > often:
					continue
				var mid := level.center(c)
				var side := Vector2(-d.y, d.x) * rng.randf_range(-0.8, 0.8)
				var edge := Vector2(mid.x, mid.z) + Vector2(d) * 1.05 + side
				var big: float = clampf(float(room.height) / 6.0, 0.5, 1.6)
				for n in rng.randi_range(1, 3):
					var p := edge + Vector2(d) * rng.randf_range(0.0, 0.3) + Vector2(-d.y, d.x) * rng.randf_range(-0.35, 0.35)
					if _sample(field, p) < -0.1:
						var tall := rng.randf_range(0.3, 1.1) * big
						cone(root, Vector3(p.x, floor_at(p) - 0.05, p.y), tall * 0.24, tall)
				var q := edge - Vector2(d) * rng.randf_range(0.0, 0.5)
				if _sample(field, q) < -0.1:
					var hang := rng.randf_range(0.2, 0.5) * big * (2.0 if room.height > 6.0 else 1.0)
					var top := roof_at(q)
					hang = minf(hang, maxf(0.15, top - 2.0))
					cone(root, Vector3(q.x, top + 0.1, q.y), hang * 0.16, hang, true, "ice" if room.id == "entrance" else "rock")

func _lamps(root: Node3D) -> void:
	for room in level.rooms:
		var look: Dictionary = level.presets[room.preset]
		for cell in room.lights:
			var at := level.center(Vector2i(cell[0], cell[1]))
			var high := minf(roof_at(Vector2(at.x, at.z)) - 0.3, 3.2)
			var lamp := LevelBuilder.light(root, at + Vector3(0, high, 0), Color(look.light), look.energy, room.get("reach", 7.0), look.flicker)
			lamp.set_meta("room", room.id)
