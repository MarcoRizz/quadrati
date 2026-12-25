extends Line2D

@export var r_circle := 32

var highlighted_points := 0 #primi punti con un colore diverso dagli altri
var highlight_color := Color.WHITE


# Colora i primi punti, sfumando verso default_color nel tratto successivo
func highlight(points_n: int, color: Color) -> void:
	highlighted_points = points_n
	highlight_color = color
	gradient = null
	if points_n >= get_point_count():
		default_color = color
	elif points_n > 0:
		# Il gradiente si misura in frazioni della lunghezza totale
		var length := 0.0
		var start := 0.0
		var end := 0.0
		for i in range(1, get_point_count()):
			length += points[i].distance_to(points[i - 1])
			if i == points_n - 1:
				start = length
			elif i == points_n:
				end = length
		gradient = Gradient.new()
		gradient.offsets = PackedFloat32Array([start / length, end / length])
		gradient.colors = PackedColorArray([color, default_color])
	queue_redraw()


func mod_add_point(coords: Vector2) -> void:
	add_point(coords)
	queue_redraw()


func mod_remove_point(index: int) -> void:
	remove_point(index)
	queue_redraw()


func mod_clear_points() -> void:
	clear_points()
	highlighted_points = 0
	gradient = null
	queue_redraw()


func _draw() -> void:
	for i in get_point_count():
		draw_circle(points[i], r_circle, highlight_color if i < highlighted_points else default_color)


func _on_grid_clear_grid() -> void:
	mod_clear_points()
	default_color = Color(1, 1, 0)
