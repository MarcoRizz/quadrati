extends Control
# Finestra di una parola: opinione del giocatore, etimologia, definizione e fonte

signal opinion_changed(word: String, opinion: Dictionary)

const max_text_height = 0.45 #frazione dello schermo oltre la quale il testo scorre
const up_color = Color(0.22, 0.6, 0.35)
const down_color = Color(0.78, 0.28, 0.3)
const flag_color = Color(0.85, 0.55, 0.15)

@onready var title_obj = $Center/Panel/VBox/Title
@onready var up_obj = $Center/Panel/VBox/Opinion/Up
@onready var down_obj = $Center/Panel/VBox/Opinion/Down
@onready var flag_obj = $Center/Panel/VBox/Opinion/Flag
@onready var scroll_obj = $Center/Panel/VBox/Scroll
@onready var text_obj = $Center/Panel/VBox/Scroll/Text
@onready var link_obj = $Center/Panel/VBox/LinkButton

var word := ""
var link := ""


func _ready() -> void:
	set_pressed_color(up_obj, up_color)
	set_pressed_color(down_obj, down_color)
	set_pressed_color(flag_obj, flag_color)


func set_pressed_color(button: Button, color: Color) -> void:
	var style: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate()
	style.bg_color = color
	button.add_theme_stylebox_override("pressed", style)
	button.add_theme_stylebox_override("hover_pressed", style)


# info: {"etymology", "definition", "source"}, tutti facoltativi
# opinion: {"vote": -1, 0 o 1, "flag": bool}, vuoto se non ancora espressa
func open(new_word: String, info: Dictionary, opinion: Dictionary) -> void:
	word = new_word
	title_obj.text = word
	up_obj.set_pressed_no_signal(opinion.get("vote", 0) > 0)
	down_obj.set_pressed_no_signal(opinion.get("vote", 0) < 0)
	flag_obj.set_pressed_no_signal(opinion.get("flag", false))
	
	text_obj.clear()
	add_section("Etimologia", get_text(info, "etymology"))
	add_section("Definizione", get_text(info, "definition"))
	if text_obj.get_parsed_text().is_empty():
		text_obj.add_text("Definizione non ancora disponibile.")
	
	# Apro solo indirizzi web, senza una fonte propongo una ricerca
	link = get_text(info, "source")
	if link.begins_with("https://") or link.begins_with("http://"):
		link_obj.text = "Fonte: " + link.get_slice("://", 1).get_slice("/", 0).trim_prefix("www.")
	else:
		link = "https://www.google.com/search?q=" + word.uri_encode() + "+vocabolario"
		link_obj.text = "Cerca sul web"
	
	show()
	scroll_obj.scroll_vertical = 0
	update_text_height()


# La finestra si adatta al testo, fino all'altezza massima
func update_text_height() -> void:
	scroll_obj.custom_minimum_size.y = minf(text_obj.get_content_height(), size.y * max_text_height)


func get_text(info: Dictionary, key: String) -> String:
	var value = info.get(key)
	return value.strip_edges() if value is String else ""


func add_section(section_title: String, text: String) -> void:
	if text.is_empty():
		return
	if not text_obj.get_parsed_text().is_empty():
		text_obj.add_text("\n\n")
	text_obj.push_color(get_theme_color("font_color", "MutedLabel"))
	text_obj.add_text(section_title + "\n")
	text_obj.pop()
	text_obj.add_text(text)


func _on_up_toggled(toggled_on: bool) -> void:
	if toggled_on:
		down_obj.set_pressed_no_signal(false)
	emit_opinion()


func _on_down_toggled(toggled_on: bool) -> void:
	if toggled_on:
		up_obj.set_pressed_no_signal(false)
	emit_opinion()


func _on_flag_toggled(_toggled_on: bool) -> void:
	emit_opinion()


func emit_opinion() -> void:
	opinion_changed.emit(word, {"vote": int(up_obj.button_pressed) - int(down_obj.button_pressed), "flag": flag_obj.button_pressed})


func _on_link_button_pressed() -> void:
	OS.shell_open(link)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		hide()
