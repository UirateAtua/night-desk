class_name Level
extends RefCounted
# Reads a text level. One grid cell is CELL metres. See AGENTS.md for the rules.

const CELL := 2.0
# '#' solid, '.' floor, P start, T phone desk, K key, X exit, E enemy,
# A = pencil wall that starts drawn, b = pencil wall that starts empty,
# D = doorway, S = stairs, c = a second kind of empty pencil wall (the alcove).
# "screens" are hanging sheets you walk round; "sharpeners" refill pencil lead.
# "items" maps a usable thing to its symbol; "events" says what using it does.
const SYMBOLS := "#.PTKXEAbcDS"

var grid: Array
var rooms: Array
var props: Array
var presets: Dictionary
var items: Dictionary
var events: Array
var locks: Array  # doorways that stay shut until a flag is set
var screens: Array
var sharpeners: Array
var wrongness: Array  # how the building changes as the story moves on
var scene := ""

static func read(path: String) -> Level:
	var level := Level.new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	level.grid = data.grid
	level.rooms = data.rooms
	level.props = data.props
	level.items = data.items
	level.events = data.events
	level.locks = data.get("locked", [])
	level.screens = data.get("screens", [])
	level.sharpeners = data.get("sharpeners", [])
	level.wrongness = data.get("wrongness", [])
	level.scene = data.get("scene", "")
	level.presets = JSON.parse_string(FileAccess.get_file_as_string("res://levels/presets.json"))
	return level

func at(c: Vector2i) -> String:
	if c.y < 0 or c.y >= grid.size() or c.x < 0 or c.x >= grid[c.y].length():
		return "#"
	return grid[c.y][c.x]

func find(symbol: String) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for y in grid.size():
		for x in grid[y].length():
			if grid[y][x] == symbol:
				found.append(Vector2i(x, y))
	return found

func center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, 0, (c.y + 0.5) * CELL)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

# A room may be lower or taller than usual: "height" in metres.
func height(c: Vector2i, usual: float) -> float:
	return room_at(c).get("height", usual)

func room_at(c: Vector2i) -> Dictionary:
	for room in rooms:
		var r: Array = room.rect
		if Rect2i(r[0], r[1], r[2], r[3]).has_point(c):
			return room
	return {}

func locked(c: Vector2i, flags: Dictionary) -> bool:
	for lock in locks:
		if Vector2i(lock.cell[0], lock.cell[1]) == c and not flags.has(lock.needs):
			return true
	return false

# Events named `on` whose "needs" flag is set and "without" flag is not.
func matching(on: String, flags: Dictionary) -> Array:
	var out := []
	for e in events:
		var has_needs: bool = not e.has("needs") or flags.has(e.needs)
		var clear: bool = not e.has("without") or not flags.has(e.without)
		if e.on == on and has_needs and clear:
			out.append(e)
	return out

# Shortest walk from a to b as a list of cells (without a). Empty if blocked.
func path(a: Vector2i, b: Vector2i, blocked: Array) -> Array:
	var from := {a: a}
	var queue: Array[Vector2i] = [a]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == b:
			var out := []
			while c != a:
				out.push_front(c)
				c = from[c]
			return out
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not from.has(n) and at(n) != "#" and not blocked.has(n):
				from[n] = c
				queue.append(n)
	return []
