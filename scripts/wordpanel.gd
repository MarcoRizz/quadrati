extends Panel

const parola_obj = preload("res://scenes/wordpanel_parola.tscn")
const squares_obj = preload("res://scripts/word_squares.gd")
const bonus_key = "bonus"
const title_width = 112 #per allineare i quadratini

signal show_path(word: String)
signal show_info(word: String)
signal expand(expansion_toggle: bool)

@onready var vbox_obj = $ScrollContainer/VBoxContainer
@onready var button_obj = $ExpandButton

# Per ogni sezione ("4".."16", "bonus"): parole trovate, totali e ancora nascoste
var sections = {}

var expanded = false
var yesterday_mode = false


func _ready() -> void:
	#impedisco il click delle lettere se Panel è esteso
	mouse_filter = Control.MOUSE_FILTER_STOP


func instantiate(json: Dictionary) -> void:
	for length in range(4, 17):
		sections[str(length)] = {"n": 0, "n_max": 0, "hidden": []}
	sections[bonus_key] = {"n": 0, "n_max": 0, "hidden": []}
	
	for word in json.words:
		sections[str(word.length())].hidden.append(word)
	sections[bonus_key].hidden.append_array(json.get("bonus", []))
	
	for key in sections:
		sections[key].n_max = sections[key].hidden.size()
		if sections[key].n_max == 0:
			continue
		
		var title = Label.new()
		title.name = key + "_titolo"
		title.theme_type_variation = "MutedLabel"
		title.custom_minimum_size.x = title_width
		
		var squares = squares_obj.new()
		squares.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		squares.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		squares.mouse_filter = Control.MOUSE_FILTER_IGNORE
		squares.visible = not yesterday_mode
		if key == bonus_key:
			squares.color = Color.LIGHT_SEA_GREEN
		
		var header = HBoxContainer.new()
		header.add_child(title)
		header.add_child(squares)
		vbox_obj.add_child(header)
		sections[key].title = title
		sections[key].squares = squares
		
		var box = HFlowContainer.new()
		box.name = key + "_box"
		box.hide() # Finché non contiene parole
		vbox_obj.add_child(box)
		
		update_title(key)


func add_word(word: String) -> void:
	add_found(str(word.length()), word)


func add_bonus(word: String) -> void:
	add_found(bonus_key, word)


func add_found(key: String, word: String) -> void:
	sections[key].hidden.erase(word)
	sections[key].n += 1
	add_button(key, word)
	update_title(key)


# I bottoni delle parole vengono creati solo quando servono
func add_button(key: String, word: String) -> Button:
	var new_parola = parola_obj.instantiate()
	new_parola.text = word
	new_parola.show_path.connect(_on_parola_show_path)
	new_parola.show_info.connect(func(info_word): show_info.emit(info_word))
	var box = vbox_obj.get_node(key + "_box")
	box.add_child(new_parola)
	box.show()
	return new_parola


func update_title(key: String) -> void:
	var section = sections[key]
	var title = section.title
	section.squares.set_values(section.n, section.n_max)
	title.text = "%s  %d/%d" % ["Bonus" if key == bonus_key else key + " lettere", section.n, section.n_max]
	if section.n >= section.n_max:
		title.add_theme_color_override("font_color", Color.AQUAMARINE)


func reveal_remaining_words() -> void:
	for key in sections:
		for word in sections[key].hidden:
			add_button(key, word).set_revealed_word()
		sections[key].hidden.clear()


func _on_button_pressed() -> void:
	expanded = not expanded
	button_obj.rotation = PI if expanded else 0.0
	# I quadratini si vedono solo in forma compatta
	for key in sections:
		if sections[key].n_max > 0:
			sections[key].squares.visible = not expanded
	expand.emit(expanded)


func _on_parola_show_path(word: String) -> void:
	show_path.emit(word)


func set_yesterday_mode() -> void:
	yesterday_mode = true
	button_obj.hide()
