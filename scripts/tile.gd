extends TextureRect

@onready var button_obj = $Button
@onready var lettera_obj = $Lettera
@onready var numero_obj = $Numero

signal attempt_start(tile: Object, letter: String)
signal selection_attempt(tile: Object, selected: bool, letter: String)

@export var grid_vect = Vector2()

const heat_colors = [Color(0.1, 0.12, 0.16), Color(0.5, 0.12, 0.62), Color(0.95, 0.16, 0.08)] #da poco a molto usata

var selected: bool = false

var passingWords = [] #archivio le parole che possono passare per la tile
var startingWords = [] #archivio le parole che possono iniziare dalla tile

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	button_obj.mouse_filter = Control.MOUSE_FILTER_PASS


func set_letter(letters: Array) -> void:
	lettera_obj.text = letters[grid_vect.x][grid_vect.y]


func get_letter() -> String:
	return lettera_obj.text


func set_passingWords(indexes: Array, words: Array) -> void:
	for i in indexes[grid_vect.x][grid_vect.y]:
		if not passingWords.has(words[i]): # Una parola può passare di qui in più modi, la conto una volta
			passingWords.append(words[i])


func number_update(yesterday_mode: bool) -> void:
	var new_number = startingWords.size();
	numero_obj.text = str(new_number)
	if yesterday_mode:
		numero_obj.hide()
		modulate = Color.LIGHT_SLATE_GRAY
		return
	if not new_number:
		numero_obj.hide()
	if not passingWords.size():
		self_modulate = Color(1, 1, 1)
		modulate = Color(1, 1, 1, 0.4)
	else:
		modulate = Color(1, 1, 1, 1)


func selection_ok() -> void:
	selected = true
	self_modulate = Color(1, 1, 0.6)


func remove_selection() -> void:
	selected = false
	self_modulate = Color(1, 1, 1)


func set_result(color: Color) -> void:
	if selected:
		self_modulate = color


# La parola è stata trovata, non la conto più tra quelle disponibili
func remove_word(word: String) -> void:
	passingWords.erase(word)
	startingWords.erase(word)


# heat: da 0 (lettera inutilizzata) a 1 (la più usata)
func set_heat(heat: float) -> void:
	var color = heat_colors[0].lerp(heat_colors[1], heat * 2) if heat < 0.5 else heat_colors[1].lerp(heat_colors[2], heat * 2 - 1)
	lettera_obj.add_theme_color_override("font_color", color)
	lettera_obj.add_theme_color_override("font_outline_color", color)


func clear(yesterday_mode: bool) -> void:
	remove_selection()
	number_update(yesterday_mode)


func show_number(show_it: bool) -> void:
	if show_it and not startingWords.is_empty():
		numero_obj.show()
	else:
		numero_obj.hide()


func _on_button_button_down() -> void:
	attempt_start.emit(self, lettera_obj.text)


func _on_internal_area_mouse_entered() -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		selection_attempt.emit(self, selected, lettera_obj.text)
