extends Node2D

var word = String()
var grid_pos: Vector2
var direction = Vector2(1, 0)
var color = Color.BISQUE


func _draw() -> void:
	const unit = 14
	const L = 45
	
	draw_circle(Vector2.ZERO, 32, color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, unit),
		Vector2(L, unit),
		Vector2(L, 2*unit),
		Vector2(L + 2*unit, 0),
		Vector2(L, -2*unit),
		Vector2(L, -unit),
		Vector2(0, -unit)
	]), color)


func place(center: Vector2, new_grid_pos: Vector2, new_direction: Vector2, new_word: String, new_color: Color = Color.BISQUE) -> void:
	position = center
	rotation = new_direction.angle()
	grid_pos = new_grid_pos
	direction = new_direction
	word = new_word
	color = new_color
	queue_redraw()
