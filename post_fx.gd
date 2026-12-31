extends CanvasLayer
# Autoload. The low-res 3D picture and the VHS filter, kept across scene changes.
# Layer 1: it covers the world; put readable UI on layer 2 or higher.

const LINES := 360.0  # internal 3D height, whatever the window size

# Intensities as (aberration, tracking, grain), before scaling to shader units.
const CALM := Vector3(0.3, 0.0, 0.15)
const HUNTED := Vector3(1.2, 0.8, 0.35)

var material := ShaderMaterial.new()
var aberration := CALM.x
var tracking := CALM.y
var grain := CALM.z
var goal := 0.0
var level := 0.0
var roll := 0.0

func _ready() -> void:
	var screen := ColorRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material.shader = preload("res://post.gdshader")
	screen.material = material
	add_child(screen)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	get_viewport().size_changed.connect(_fit)
	_fit()

# 0 is calm, 1 is hunted. snap skips the ease, for scene changes.
func set_threat(threat: float, snap := false) -> void:
	goal = clampf(threat, 0.0, 1.0)
	if snap:
		level = goal
		_apply()

func _process(delta: float) -> void:
	level = move_toward(level, goal, delta * 1.5)
	# The band's position is summed here so that a change of speed never jumps it.
	roll = fposmod(roll + delta * lerpf(0.07, 0.45, level), 1.0)
	_apply()

func _apply() -> void:
	aberration = lerpf(CALM.x, HUNTED.x, level)
	tracking = lerpf(CALM.y, HUNTED.y, level)
	grain = lerpf(CALM.z, HUNTED.z, level)
	material.set_shader_parameter("aberration", aberration * 0.03)
	material.set_shader_parameter("tracking", tracking * 0.25)
	material.set_shader_parameter("grain", grain * 0.3)
	material.set_shader_parameter("roll", roll)

# The edges close in a little while you are looking at something usable.
func set_focus(amount: float) -> void:
	material.set_shader_parameter("vignette", 0.7 + 0.2 * amount)

# Sight closing in from the edges, 0 to 1.
func set_narrow(amount: float) -> void:
	material.set_shader_parameter("narrow", amount)

func set_frost(amount: float) -> void:
	material.set_shader_parameter("frost", amount)

# Works from the real pixel height, so the texel size stays put when resized.
func _fit() -> void:
	var height := maxf(1.0, get_window().size.y)
	get_viewport().scaling_3d_scale = minf(1.0, LINES / height)
	material.set_shader_parameter("block", maxf(1.0, height / LINES))
