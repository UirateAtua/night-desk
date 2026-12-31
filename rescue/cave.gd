extends Node3D
# The Rescue, groundwork: an empty rock corridor to walk. Esc goes to the menu.

const LEVEL := "res://rescue/cave.json"

var level: Level
var player: Player
var env: Environment

func _ready() -> void:
	get_node("/root/PostFX").set_narrow(0.0)
	get_node("/root/PostFX").set_threat(0.0, true)  # the filter outlives a restart
	level = Level.read(LEVEL)
	for problem in Lint.layout_errors(level):
		push_error("cave: " + problem)
	LevelBuilder.build(level, self)
	_build_air()
	player = Player.new()
	var start := level.find("P")[0]
	player.position = level.center(start) + Vector3(0, 0.05, 0)
	player.rotation.y = -PI / 2  # down the tunnel
	add_child(player)
	player.stepped.connect(_step)
	LevelBuilder.retro(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# One preset for the whole cave: the one where you start.
func _build_air() -> void:
	var look: Dictionary = level.presets[level.room_at(level.find("P")[0]).preset]
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(look.fog)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(look.ambient)
	env.ambient_light_energy = look.ambient_energy
	env.fog_enabled = true
	env.fog_light_color = Color(look.fog)
	env.fog_density = look.fog_density
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _step() -> void:
	var step := AudioStreamPlayer.new()
	step.stream = load("res://audio/footstep_tile.wav")
	step.volume_db = -10.0
	step.finished.connect(step.queue_free)
	add_child(step)
	step.play()

func _physics_process(delta: float) -> void:
	player.move(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F:
			player.torch.visible = not player.torch.visible
		elif event.physical_keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://menu.tscn")
