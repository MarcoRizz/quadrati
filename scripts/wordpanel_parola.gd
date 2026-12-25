extends Button

signal show_path(word: String)
signal show_info(word: String)

# Tenendo premuta la parola si apre la sua finestra
const max_holding_time = 0.5 #secondi
const max_movement = 12.0 #oltre, sto scorrendo la lista
var holding_time := 0.0
var start_position := Vector2.ZERO
var info_shown := false


func _ready() -> void:
	set_process(false) # Attivo solo mentre la parola è premuta


func _process(delta: float) -> void:
	if not is_pressed() or get_global_mouse_position().distance_to(start_position) > max_movement:
		set_process(false)
		return
	
	holding_time += delta
	if holding_time > max_holding_time:
		set_process(false)
		info_shown = true
		show_info.emit(text)


func _on_button_down() -> void:
	holding_time = 0.0
	start_position = get_global_mouse_position()
	info_shown = false
	set_process(true)


func set_revealed_word() -> void:
	var color = Color(1, 0.3, 0.3)
	for color_name in ["font_color", "font_pressed_color", "font_hover_color"]:
		add_theme_color_override(color_name, color)


func _on_pressed() -> void:
	# Al rilascio di una pressione prolungata non mostro anche il percorso
	if not info_shown:
		show_path.emit(text)
