extends ProgressBar

# Aiuti sbloccati al raggiungimento di una frazione dei punti.
# Per aggiungerne uno basta una riga qui e la sua gestione in main_game (_on_aid_unlocked)
const aids = [
	{"id": "initials", "threshold": 1.0 / 3.0, "message": "Nuovo aiuto: parole per iniziale"},
	{"id": "heatmap", "threshold": 0.5, "message": "Nuovo aiuto: lettere più usate"},
	{"id": "prefix", "threshold": 2.0 / 3.0, "message": "Nuovo aiuto: prime lettere corrette"},
]

signal aid_unlocked(id: String, message: String)

@onready var progress_points_obj: Label = $CenterContainer/HBoxContainer/ProgressPoints
@onready var progress_bonus_points_obj: Label = $CenterContainer/HBoxContainer/ProgressBonusPoints

var unlocked_aids: Array[String] = []
var bonus_points = 0


func _draw() -> void:
	# Una tacca per ogni aiuto, piena se già sbloccato
	for aid in aids:
		var tick_color = Color(1, 1, 1, 0.9 if unlocked_aids.has(aid.id) else 0.35)
		draw_rect(Rect2(size.x * aid.threshold - 1, size.y - 5, 2, 5), tick_color)


func increase(amount: int) -> void:
	value += amount
	update_labels()
	
	for aid in aids:
		if not unlocked_aids.has(aid.id) and value >= max_value * aid.threshold:
			unlocked_aids.append(aid.id)
			queue_redraw()
			aid_unlocked.emit(aid.id, aid.message)


func increase_max_value(amount: int) -> void:
	max_value += amount
	update_labels()


func increase_bonus(amount: int) -> void:
	max_value += amount
	bonus_points += amount
	increase(amount)


func update_labels() -> void:
	progress_points_obj.text = "%01d/%01d" % [value - bonus_points, max_value - bonus_points]
	progress_bonus_points_obj.text = "+ %01d" % bonus_points
	
	progress_bonus_points_obj.visible = not bonus_points == 0
