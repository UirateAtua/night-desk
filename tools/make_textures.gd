extends SceneTree
# godot --headless -s tools/make_textures.gd : textures using only the palette. CC0 art in
# art/textures/ is redrawn in palette colours; the rest are generated at 64px.
var palette: Array
var noise := FastNoiseLite.new()

func _initialize() -> void:
	# The office art keeps to the first 24; the rest are The Rescue's colours.
	palette = JSON.parse_string(FileAccess.get_file_as_string("res://levels/palette.json")).slice(0, 24)
	noise.frequency = 0.09
	make("wood", "63472a", func(x, y): return noise.get_noise_2d(x * 0.4, y * 4) * 0.5)
	make("metal", "55605a", func(x, y): return -0.4 if x % 21 == 0 else 0.0)
	make("rust", "63472a", func(x, y): return -0.4 if noise.get_noise_2d(x * 2, y * 2) > 0.2 else 0.1)
	make("paper", "cfb785", func(x, y): return -0.4 if y % 9 == 0 and x > 6 and x < 56 else 0.0)
	make("poster", "cfb785", func(x, y): return -0.75 if Vector2(x - 32, y - 24).length() < 13 or (y > 44 and y % 6 < 3 and x > 10 and x < 54) else 0.0)
	plaster()
	ceiling()
	# The Rescue: each picks exact palette colours by how high the noise is.
	bands("rock", 21, 0.025, 3, ["101316", "171c26", "2a3031", "3d4543", "2c4a63", "55605a"])
	bands("ice", 33, 0.03, 1, ["171c26", "2c4a63", "2c4a63", "5d8aa8", "5d8aa8", "9fc4d8"])
	bands("snow", 41, 0.025, 1, ["9fc4d8", "f2f6f8", "f2f6f8", "f2f6f8"])
	for file in DirAccess.get_files_at("res://art/textures"):
		if file.ends_with(".png"):
			repaint(file)
	quit()

func repaint(file: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://art/textures/" + file))
	image.convert(Image.FORMAT_RGB8)
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, nearest(image.get_pixel(x, y)))
	image.save_png("res://textures/" + file)

func make(id: String, base: String, shade: Callable) -> void:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v: float = shade.call(x, y) + noise.get_noise_2d(x * 1.7 + 90, y * 1.7) * 0.25
			image.set_pixel(x, y, nearest(Color(base) * (1.0 + v)))
	image.save_png("res://textures/%s.png" % id)

# Tiling noise, 0..1, so the big textures have no seams.
func blotches(seed_value: int, frequency: float) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	return n.get_seamless_image(128, 128)

# `squash` stretches the noise sideways, which reads as strata in rock.
func bands(id: String, seed_value: int, frequency: float, squash: int, colours: Array) -> void:
	var shape := blotches(seed_value, frequency)
	var grain := blotches(seed_value + 1, 0.3)
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := shape.get_pixel(x, (y * squash) % 128).r * 0.75 + grain.get_pixel(x, y).r * 0.25
			var i := clampi(int((v - 0.25) * 2.0 * colours.size()), 0, colours.size() - 1)
			image.set_pixel(x, y, Color(colours[i]))
	image.save_png("res://textures/%s.png" % id)

# Old painted plaster: damp stains, runs, and paint flaked off to brown.
func plaster() -> void:
	var damp := blotches(3, 0.025)
	var flake := blotches(8, 0.05)
	var grain := blotches(5, 0.35)
	var runs := blotches(9, 0.12)
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var c := Color("737c72")
			if damp.get_pixel(x, y).r > 0.58:
				c = Color("55605a")
			if runs.get_pixel(x, y / 8).r > 0.68:
				c = c.darkened(0.2)
			var f := flake.get_pixel(x, y).r
			if f > 0.72:
				c = Color("63472a") if f > 0.75 else Color("9aa092")
			image.set_pixel(x, y, nearest(c * (0.82 + grain.get_pixel(x, y).r * 0.3)))
	image.save_png("res://textures/plaster_tan.png")

# Ceiling tiles, pin-holed, a few with water rings.
func ceiling() -> void:
	var damp := blotches(12, 0.03)
	var image := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for y in 128:
		for x in 128:
			var c := Color("737c72")
			var d := damp.get_pixel(x, y).r
			if d > 0.64:
				c = Color("86653c") if d > 0.67 else Color("46301d")
			if rng.randf() < 0.07:
				c = c.darkened(0.45)
			if x % 64 < 2 or y % 64 < 2:
				c = Color("2a3031")
			image.set_pixel(x, y, nearest(c))
	image.save_png("res://textures/ceiling.png")

func nearest(c: Color) -> Color:
	var best := Color.BLACK
	var score := INF
	for hex in palette:
		var p := Color(hex)
		var d := Vector3(c.r - p.r, c.g - p.g, c.b - p.b).length_squared()
		if d < score:
			score = d
			best = p
	return best
