extends Control
# Un quadratino per ogni parola: pieno se trovata, vuoto altrimenti. Va a capo se non c'è spazio

const side = 8.0
const step = 11.0 #lato + spazio

var found := 0
var total := 0
var color := Color(0.49, 0.83, 0.45)
var empty_color := Color(0.294, 0.353, 0.463)


func _ready() -> void:
	resized.connect(update_height)


func set_values(new_found: int, new_total: int) -> void:
	found = new_found
	total = new_total
	update_height()
	queue_redraw()


func get_columns() -> int:
	return maxi(int((size.x + step - side) / step), 1)


func update_height() -> void:
	custom_minimum_size.y = ceili(float(total) / get_columns()) * step - (step - side)


func _draw() -> void:
	var columns = get_columns()
	for i in total:
		var pos = Vector2(i % columns, i / columns) * step
		draw_rect(Rect2(pos, Vector2(side, side)), color if i < found else empty_color)
