extends CanvasLayer
# Autoload. The low-res 3D picture and the VHS filter, kept across scene changes.
# Layer 1: it covers the world; put readable UI on layer 2 or higher.

const LINES := 360.0  # internal 3D height, whatever the window size

var material := ShaderMaterial.new()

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

# 0 is the normal picture, 1 a badly chewed tape.
func damage(amount: float) -> void:
	material.set_shader_parameter("tracking", lerpf(0.05, 0.2, amount))
	material.set_shader_parameter("grain", lerpf(0.045, 0.14, amount))
	material.set_shader_parameter("aberration", lerpf(0.012, 0.035, amount))

# Works from the real pixel height, so the texel size stays put when resized.
func _fit() -> void:
	var height := maxf(1.0, get_window().size.y)
	get_viewport().scaling_3d_scale = minf(1.0, LINES / height)
	material.set_shader_parameter("block", maxf(1.0, height / LINES))
