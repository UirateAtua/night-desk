class_name Mix
# The buses. Each room has its own reverb; "<bus>_muffled" is the same bus heard
# through a wall or a shut door. "Hum" holds the room tone so it can be ducked.

const CUTOFF := 700.0

static func setup(level: Level) -> void:
	for id in ["World", "Hum"]:
		_pair(id)
	for room in level.rooms:
		var reverb := AudioEffectReverb.new()
		var size: float = level.presets[room.preset].reverb
		reverb.room_size = size
		reverb.wet = size * 0.3
		_pair(room.id, reverb)

static func _pair(id: String, effect: AudioEffect = null) -> void:
	if AudioServer.get_bus_index(id) >= 0:
		return  # buses outlive a restart
	_add(id, "Master", effect)
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = CUTOFF
	_add(id + "_muffled", id, low)
	AudioServer.set_bus_volume_db(AudioServer.bus_count - 1, -6.0)

static func _add(id: String, send: String, effect: AudioEffect) -> void:
	AudioServer.add_bus()
	var bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, id)
	AudioServer.set_bus_send(bus, send)
	if effect:
		AudioServer.add_bus_effect(bus, effect)
