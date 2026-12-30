class_name Hand
extends Control
# The flashlight in your right hand, drawn flat in the corner under the VHS filter.

var player: Player

func _ready() -> void:
	modulate = Color(0.5, 0.5, 0.54)  # it is dark in here

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var u := size.y / 100.0
	var walking := clampf(player.velocity.length() / Player.WALK, 0.0, 1.0)
	var sway := Vector2(cos(player.bob * 0.5) * 1.2, absf(sin(player.bob * 0.5)) * 1.5) * walking
	draw_set_transform(Vector2(size.x - 34.0 * u, size.y) + sway * u, 0.0, Vector2(u, u))
	_shape([[10, 2], [15, -8], [27, -9], [34, 2]], "2b2a24")  # sleeve
	_shape([[0, -23], [5, -27], [22, -10], [17, -5]], "23262a")  # torch body
	_shape([[-5, -26], [2, -32], [7, -27], [0, -21]], "3a3f44")  # head
	_shape([[-5, -26], [2, -32], [3, -30], [-3, -24]], "ffe9b0" if player.torch.visible else "14161a")
	_shape([[11, -14], [18, -18], [26, -11], [27, -4], [17, -2], [12, -8]], "8a6a55")  # fist
	_shape([[10, -15], [14, -19], [19, -15], [15, -12]], "9c7a62")  # thumb

func _shape(points: Array, colour: String) -> void:
	draw_colored_polygon(PackedVector2Array(points.map(func(p): return Vector2(p[0], p[1]))), Color(colour))
