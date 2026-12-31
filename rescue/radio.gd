class_name Radio
extends Node
# S3: tune by hand. The signal is stronger facing the caller and closer to it.

signal heard

const CALL := 46        # tenths of a MHz
const CLEAR := 0.45     # signal needed to make out words

var freq := 40
var strength := 0.0
var best := 0.0         # strongest the current call has been
var checkins: Array = []
var subtitle := ""
var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://rescue/lines.json"))
var voice := AudioStreamPlayer.new()
var static_loop := AudioStreamPlayer.new()
var clip := ""

func _ready() -> void:
	var hiss: AudioStreamWAV = load("res://audio/rescue/radio_hiss.wav").duplicate()
	hiss.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hiss.loop_end = int(hiss.get_length() * hiss.mix_rate)
	static_loop.stream = hiss
	add_child(static_loop)
	add_child(voice)
	static_loop.play()
	voice.finished.connect(_done)

func tune(by: int) -> void:
	freq = clampi(freq + by, 30, 70)

static func signal_at(dial: int, ear: Transform3D, caller: Vector3) -> float:
	var near := clampf(1.0 - absi(dial - CALL) / 6.0, 0.0, 1.0)
	var to := caller - ear.origin
	to.y = 0
	var facing := (-ear.basis.z * Vector3(1, 0, 1)).normalized().dot(to.normalized())
	var aim := 0.2 + 0.8 * pow((facing + 1.0) / 2.0, 2.0)
	return near * aim * clampf(1.0 - to.length() / 60.0, 0.5, 1.0)

func receive(call: Dictionary) -> void:
	clip = call.clip
	best = 0.0
	voice.stream = load("res://audio/rescue/%s.wav" % clip)
	voice.pitch_scale = call.pitch
	voice.play()

func _done() -> void:
	if best >= CLEAR:
		heard.emit()
	clip = ""

func update(ear: Transform3D, caller: Vector3) -> void:
	strength = signal_at(freq, ear, caller)
	voice.volume_db = linear_to_db(maxf(strength, 0.001))
	static_loop.volume_db = lerpf(-20.0, -38.0, strength)
	subtitle = ""
	if clip != "" and strength > 0.05:
		best = maxf(best, strength)
		subtitle = "RADIO: " + (lines[clip].text if strength >= CLEAR else "...static...")

func bars() -> String:
	var n := roundi(strength * 5.0)
	return "|".repeat(n) + ".".repeat(5 - n)
