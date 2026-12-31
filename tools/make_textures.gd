extends SceneTree
# godot --headless -s tools/make_textures.gd : textures using only the palette. CC0 art in
# art/textures/ is redrawn in rust colours from the palette; the rest are generated at 64px.
var palette: Array
var noise := FastNoiseLite.new()
const RUST := ["050608", "1c120d", "2e1d13", "46301d", "63472a", "86653c", "ad8c58", "cfb785"]

func _initialize() -> void:
	palette = JSON.parse_string(FileAccess.get_file_as_string("res://levels/palette.json"))
	noise.frequency = 0.09
	make("wood", "63472a", func(x, y): return noise.get_noise_2d(x * 0.4, y * 4) * 0.5)
	make("metal", "55605a", func(x, y): return -0.4 if x % 21 == 0 else 0.0)
	make("rust", "63472a", func(x, y): return -0.4 if noise.get_noise_2d(x * 2, y * 2) > 0.2 else 0.1)
	make("paper", "cfb785", func(x, y): return -0.4 if y % 9 == 0 and x > 6 and x < 56 else 0.0)
	make("poster", "cfb785", func(x, y): return -0.75 if Vector2(x - 32, y - 24).length() < 13 or (y > 44 and y % 6 < 3 and x > 10 and x < 54) else 0.0)
	for file in DirAccess.get_files_at("res://art/textures"):
		if file.ends_with(".png"):
			repaint(file)
	quit()

func repaint(file: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://art/textures/" + file))
	image.convert(Image.FORMAT_RGB8)
	for y in image.get_height():
		for x in image.get_width():
			var light := image.get_pixel(x, y).get_luminance() * 1.9
			image.set_pixel(x, y, Color(RUST[clampi(int(light * RUST.size()), 0, RUST.size() - 1)]))
	image.save_png("res://textures/" + file)

func make(id: String, base: String, shade: Callable) -> void:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var v: float = shade.call(x, y) + noise.get_noise_2d(x * 1.7 + 90, y * 1.7) * 0.25
			image.set_pixel(x, y, nearest(Color(base) * (1.0 + v)))
	image.save_png("res://textures/%s.png" % id)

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
