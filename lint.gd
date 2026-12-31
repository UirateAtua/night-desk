class_name Lint
extends RefCounted
# Level rules, including whether the level can be finished with the pencil.

# Checks for a level with no story yet: shape, rooms, and every floor reachable.
static func layout_errors(level: Level) -> Array[String]:
	var out: Array[String] = []
	for row in level.grid:
		if row.length() != level.grid[0].length():
			out.append("grid rows differ in length")
	if level.find("P").size() != 1:
		out.append("need exactly one P")
		return out
	for room in level.rooms:
		if not level.presets.has(room.preset):
			out.append(room.id + ": unknown preset")
	var start := level.find("P")[0]
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if level.at(c) == "#":
				continue
			if level.room_at(c).is_empty():
				out.append("floor outside any room at %s" % c)
			if c != start and level.path(start, c, []).is_empty():
				out.append("floor that cannot be reached at %s" % c)
	out.append_array(texture_errors())
	return out

static func errors(level: Level) -> Array[String]:
	var out: Array[String] = []
	for row in level.grid:
		if row.length() != level.grid[0].length():
			out.append("grid rows differ in length")
		for ch in row:
			if not Level.SYMBOLS.contains(ch):
				out.append("unknown symbol " + ch)
	for s in "PE":
		if level.find(s).size() != 1:
			out.append("need exactly one " + s)
	for item in level.items:
		if level.find(level.items[item]).size() != 1:
			out.append(item + ": its symbol must appear exactly once")
	out.append_array(event_errors(level))
	for lock in level.locks:
		if level.at(Vector2i(lock.cell[0], lock.cell[1])) != "D":
			out.append("only a doorway can be locked: %s" % [lock.cell])
	for room in level.rooms:
		if not level.presets.has(room.preset):
			out.append(room.id + ": unknown preset")
		if room.lights.size() < 1 or room.lights.size() > 3:
			out.append(room.id + ": needs 1 to 3 lights")
		for lamp in room.lights:
			if level.at(Vector2i(lamp[0], lamp[1])) == "#":
				out.append(room.id + ": a light is inside a wall")
		if not ResourceLoader.exists("res://audio/%s.wav" % room.get("sound", "")):
			out.append(room.id + ": needs a sound that exists")
	var dressed := {}
	for prop in level.props:
		if not Kit.PROPS.has(prop.id):
			out.append("prop not in kit: " + prop.id)
			continue
		var c := Vector2i(prop.cell[0], prop.cell[1])
		var sides := {"n": Vector2i.UP, "s": Vector2i.DOWN, "w": Vector2i.LEFT, "e": Vector2i.RIGHT}
		if level.at(c) == "#" or not sides.has(prop.side) or level.at(c + sides[prop.side]) != "#":
			out.append("%s at %s must stand on floor against a wall" % [prop.id, c])
		dressed[level.room_at(c).get("id", "")] = true
	for room in level.rooms:
		if not dressed.has(room.id):
			out.append(room.id + ": needs at least one prop")
	for fixture in level.screens + level.sharpeners:
		var c := Vector2i(fixture.cell[0], fixture.cell[1])
		var toward: Vector2i = {"n": Vector2i.UP, "s": Vector2i.DOWN, "w": Vector2i.LEFT, "e": Vector2i.RIGHT}[fixture.side]
		if level.at(c) == "#" or level.at(c + toward) != "#":
			out.append("screens and sharpeners hang on a wall: %s" % c)
	out.append_array(wrongness_errors(level))
	out.append_array(texture_errors())
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if not level.at(c) in ["#", "A", "b", "c", "S"] and level.room_at(c).is_empty():
				out.append("floor outside any room at %s" % c)
	if out.is_empty() and not finishable(level):
		out.append("no way to reach a win event")
	return out

const ACTIONS := ["set", "say", "objective", "sound", "loop", "stop", "pencil", "wake_enemy", "punch", "open", "win", "at"]

static func event_errors(level: Level) -> Array[String]:
	var out: Array[String] = []
	for event in level.events:
		var on: String = event.on
		if on != "start" and not (on.begins_with("use:") and level.items.has(on.substr(4))):
			out.append("unknown event trigger: " + on)
		for action in event.do:
			for key in action:
				if not ACTIONS.has(key):
					out.append("unknown action: " + key)
			for key in ["sound", "loop"]:
				if action.has(key) and not ResourceLoader.exists("res://audio/%s.wav" % action[key]):
					out.append("missing sound: " + str(action[key]))
	return out

static func wrongness_errors(level: Level) -> Array[String]:
	var out: Array[String] = []
	var rooms := level.rooms.map(func(r): return r.id)
	for stage in level.wrongness:
		for key in stage:
			if not key in ["at", "lamps", "ajar", "note", "tape", "pitch"]:
				out.append("unknown wrongness key: " + key)
		for id in stage.get("lamps", {}):
			if not rooms.has(id) or not stage.lamps[id] in ["on", "off", "flicker", "dead"]:
				out.append("bad wrongness lamp: " + id)
		for c in stage.get("ajar", []):
			if level.at(Vector2i(c[0], c[1])) != "D":
				out.append("only a door can stand ajar: %s" % [c])
	return out

# Textures must be small and use only the palette.
static func texture_errors() -> Array[String]:
	var out: Array[String] = []
	var palette := {}
	for hex in JSON.parse_string(FileAccess.get_file_as_string("res://levels/palette.json")):
		palette[Color(hex).to_html(false)] = true
	for file in DirAccess.get_files_at("res://textures"):
		if not file.ends_with(".png"):
			continue
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://textures/" + file))
		if maxi(image.get_width(), image.get_height()) > 128:
			out.append(file + ": larger than 128 px")
		for y in image.get_height():
			for x in image.get_width():
				if not palette.has(image.get_pixel(x, y).to_html(false)) and not out.has(file + ": off palette"):
					out.append(file + ": off palette")
	return out

# Searches every mix of position, flags, drawn walls and spare pencil lines,
# following the level's own events until one of them wins.
static func finishable(level: Level) -> bool:
	var slots := level.find("A") + level.find("b") + level.find("c")
	var drawn := 0
	for i in level.find("A").size():
		drawn |= 1 << i
	# cell, flags, drawn mask, spare lines, pencil unlocked
	var start := [level.find("P")[0], {}, drawn, 0, false]
	var seen := {var_to_str(start): true}
	var queue := [start]
	while not queue.is_empty():
		var s: Array = queue.pop_front()
		var c: Vector2i = s[0]
		var next := []
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			var i := slots.find(n)
			if level.at(n) != "#" and level.at(n) != "S" and not level.locked(n, s[1]) and (i < 0 or not s[2] & (1 << i)):
				next.append([n, s[1], s[2], s[3], s[4]])
		for item in level.items:
			if level.at(c) != level.items[item]:
				continue
			for event in level.matching("use:" + item, s[1]):
				var flags: Dictionary = s[1].duplicate()
				var pencil: bool = s[4]
				for action in event.do:
					if action.has("win"): return true
					if action.has("set"): flags[action.set] = true
					if action.has("pencil"): pencil = true
				next.append([c, flags, s[2], s[3], pencil])
		if s[4]:
			for i in slots.size():
				if s[2] & (1 << i):
					next.append([c, s[1], s[2] & ~(1 << i), s[3] + 1, true])
				elif s[3] > 0 and slots[i] != c:
					next.append([c, s[1], s[2] | (1 << i), s[3] - 1, true])
		for n in next:
			var key := var_to_str(n)
			if not seen.has(key):
				seen[key] = true
				queue.append(n)
	return false
