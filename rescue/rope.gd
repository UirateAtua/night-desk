class_name Rope
extends Node3D
# S5: clip to an anchor and the rope pays out behind you. While you are away it
# changes, a little at a time. It is never simply gone.
# 1 taut, 2 another knot, 3 lost round a corner, 4 it leads where you never went.

const STEP := 0.7
const WATCHED := "junction"  # the anchor whose rope changes

var runs: Array = []   # {from: anchor id, points: PackedVector3Array}
var knots := {}        # anchor id -> Node3D
var stage := 0
var lure := PackedVector3Array()  # the way it leads at stage 4

func clipped(id: String) -> bool:
	return knots.has(id)

func clip(id: String, at: Vector3) -> void:
	if clipped(id):
		return
	if not runs.is_empty():
		runs.back().points.append(at)
	runs.append({"from": id, "points": PackedVector3Array([at])})
	knots[id] = _knot(at, false)
	redraw()

# Walking back over your own rope winds it in.
func follow(p: Vector3) -> void:
	if runs.is_empty():
		return
	var points: PackedVector3Array = runs.back().points
	var at := Vector3(p.x, 0, p.z)
	for i in points.size() - 1:
		if Vector2(points[i].x - at.x, points[i].z - at.z).length() < STEP * 0.7:
			runs.back().points = points.slice(0, i + 1)
			redraw()
			return
	var last := points[points.size() - 1]
	if Vector2(last.x - at.x, last.z - at.z).length() >= STEP:
		runs.back().points.append(at)
		redraw()

func change(to: int) -> void:
	if to <= stage or not clipped(WATCHED):
		return
	stage = to
	if stage >= 2:
		var at: Vector3 = knots[WATCHED].position
		knots[WATCHED].free()
		knots[WATCHED] = _knot(Vector3(at.x, 0, at.z), true)
	redraw()

# The line as it lies now.
func shown(run: Dictionary) -> PackedVector3Array:
	var points: PackedVector3Array = run.points
	if run.from != WATCHED or points.is_empty():
		return points
	if stage >= 4:
		return lure
	if stage == 3:  # ends at the first turn
		for i in range(2, points.size()):
			var a := (points[1] - points[0]).normalized()
			if a.dot((points[i] - points[i - 1]).normalized()) < 0.5:
				return points.slice(0, i)
	return points

func redraw() -> void:
	for child in get_children():
		if child.name.begins_with("line"):
			child.free()
	var height := 1.05 if stage >= 1 else 0.7
	for run in runs:
		var points := shown(run)
		for i in points.size() - 1:
			var a := points[i] + Vector3(0, height, 0)
			var b := points[i + 1] + Vector3(0, height, 0)
			if a.distance_to(b) < 0.05:
				continue
			var mid := (a + b) / 2 - Vector3(0, 0.0 if stage >= 1 else 0.12, 0)
			_line(a, mid)
			_line(mid, b)

func _line(a: Vector3, b: Vector3) -> void:
	var piece := LevelBuilder.box(self, (a + b) / 2, Vector3(0.035, 0.035, a.distance_to(b)), "#e0661f", false)
	piece.name = "line"
	piece.basis = Basis.looking_at(b - a)

func _knot(at: Vector3, other: bool) -> Node3D:
	var size := Vector3(0.08, 0.22, 0.08) if other else Vector3(0.14, 0.1, 0.14)
	var height := 1.05 if other else 0.7
	return LevelBuilder.box(self, at + Vector3(0, height, 0), size, "#e0661f", false)
