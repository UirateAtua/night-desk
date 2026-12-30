extends SceneTree
# godot --headless -s tools/make_sounds.gd : synthesises the heartbeat and static.
const RATE := 22050

func _initialize() -> void:
	# One beat a second: a heavy thump, then a softer one.
	var beat := PackedFloat32Array()
	beat.resize(RATE)
	for thump in [[0.0, 0.9], [0.22, 0.6]]:
		for i in int(RATE * 0.18):
			var t := float(i) / RATE
			var envelope := minf(t / 0.008, 1.0) * exp(-t * 26.0)
			beat[int(RATE * thump[0]) + i] += sin(TAU * (58.0 * t - 60.0 * t * t)) * envelope * thump[1]
	save("heartbeat", beat)
	# Tape hiss with crackle, seeded so the file never changes between runs.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hiss := PackedFloat32Array()
	hiss.resize(RATE * 2)
	var last := 0.0
	for i in hiss.size():
		var white := rng.randf_range(-1.0, 1.0)
		hiss[i] = (white - last) * 0.22 + (white * 0.6 if rng.randf() < 0.0015 else 0.0)
		last = white
	save("static", hiss)
	quit()

func save(id: String, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	wav.save_to_wav("res://audio/%s.wav" % id)
