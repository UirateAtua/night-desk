extends Node
# Title screen. It sits on layer 0, so the VHS filter covers it.

const GAME := "res://main.tscn"

var start: Button
var quit: Button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_node("/root/PostFX").set_threat(0.15, true)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color("0b0908")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	centre.add_child(column)
	var title := Label.new()
	title.text = "NIGHT DESK"
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color("cfb785"))
	column.add_child(title)
	start = _button(column, "Start", func(): get_tree().change_scene_to_file(GAME))
	_button(column, "The Rescue (preview)", func(): get_tree().change_scene_to_file("res://rescue/route.tscn"))
	quit = _button(column, "Quit", func(): get_tree().quit())
	start.grab_focus()  # playable from the keyboard
	var drone := AudioStreamPlayer.new()
	var stream: AudioStreamWAV = load("res://audio/ambient_drone.wav").duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	drone.stream = stream
	drone.volume_db = -12.0
	add_child(drone)
	drone.play()

func _button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.add_theme_font_size_override("font_size", 40)
	b.add_theme_color_override("font_color", Color("737c72"))
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color("e0661f"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b
