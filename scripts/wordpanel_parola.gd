extends Button

signal show_path(word: String)

# Tenendo premuta la parola se ne cerca la definizione
const max_holding_time = 0.5 #secondi
var holding_time := 0.0


func _ready() -> void:
	set_process(false) # Attivo solo mentre la parola è premuta


func _process(delta: float) -> void:
	if not is_pressed():
		set_process(false)
		return
	
	holding_time += delta
	if holding_time > max_holding_time:
		set_process(false)
		OS.shell_open("https://www.google.com/search?q=" + text.uri_encode() + "+vocabolario")


func _on_button_down() -> void:
	holding_time = 0.0
	set_process(true)


func set_revealed_word() -> void:
	var color = Color(1, 0.3, 0.3)
	for color_name in ["font_color", "font_pressed_color", "font_hover_color"]:
		add_theme_color_override(color_name, color)


func _on_pressed() -> void:
	show_path.emit(text)
