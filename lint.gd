class_name Lint
extends RefCounted
# Level rules, including whether the level can be finished with the pencil.

static func errors(level: Level) -> Array[String]:
	var out: Array[String] = []
	for row in level.grid:
		if row.length() != level.grid[0].length():
			out.append("grid rows differ in length")
		for ch in row:
			if not Level.SYMBOLS.contains(ch):
				out.append("unknown symbol " + ch)
	for s in "PTKXE":
		if level.find(s).size() != 1:
			out.append("need exactly one " + s)
	for room in level.rooms:
		if not level.presets.has(room.preset):
			out.append(room.id + ": unknown preset")
		if room.lights.size() < 1 or room.lights.size() > 3:
			out.append(room.id + ": needs 1 to 3 lights")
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
	out.append_array(texture_errors())
	for y in level.grid.size():
		for x in level.grid[y].length():
			var c := Vector2i(x, y)
			if not level.at(c) in ["#", "A", "b"] and level.room_at(c).is_empty():
				out.append("floor outside any room at %s" % c)
	if out.is_empty() and not finishable(level):
		out.append("cannot reach phone, then key, then exit")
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

# Searches every mix of position, progress, drawn walls and spare pencil lines.
static func finishable(level: Level) -> bool:
	var slots := level.find("A") + level.find("b")
	var drawn := 0
	for i in level.find("A").size():
		drawn |= 1 << i
	var start := [level.find("P")[0], 0, drawn, 0]  # cell, stage, drawn mask, lines
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var s: Array = queue.pop_front()
		var c: Vector2i = s[0]
		var next := []
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			var i := slots.find(n)
			if level.at(n) != "#" and (i < 0 or not s[2] & (1 << i)):
				next.append([n, s[1], s[2], s[3]])
		var symbol := level.at(c)
		if symbol == "T" and s[1] == 0: next.append([c, 1, s[2], s[3]])
		if symbol == "K" and s[1] == 1: next.append([c, 2, s[2], s[3]])
		if symbol == "X" and s[1] == 2: return true
		if s[1] > 0:
			for i in slots.size():
				if s[2] & (1 << i):
					next.append([c, s[1], s[2] & ~(1 << i), s[3] + 1])
				elif s[3] > 0 and slots[i] != c:
					next.append([c, s[1], s[2] | (1 << i), s[3] - 1])
		for n in next:
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return false
