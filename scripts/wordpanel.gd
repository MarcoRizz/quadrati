extends Panel

const parola_obj = preload("res://scenes/wordpanel_parola.tscn")
const squares_obj = preload("res://scripts/word_squares.gd")
const bonus_key = "bonus"
const title_width = 106 #per allineare i quadratini
const drag_distance = 20.0 #oltre, sto trascinando la maniglia e non toccandola
const handle_min_height = 44.0

# Forme del pannello, dalla più piccola: solo quadratini, compatta ed estesa
enum Mode {SQUARES, COMPACT, EXPANDED}

signal show_path(word: String)
signal show_info(word: String)
signal expand(expansion_toggle: bool)

@onready var vbox_obj = $ScrollContainer/VBoxContainer
@onready var scroll_obj = $ScrollContainer
@onready var handle_obj = $Handle
@onready var arrow_obj = $Handle/Arrow
@onready var base_min_height = custom_minimum_size.y

# Per ogni sezione ("4".."16", "bonus"): parole trovate, totali e ancora nascoste
var sections = {}

var mode := Mode.COMPACT
var drag_start := 0.0


func _ready() -> void:
	#impedisco il click delle lettere se Panel è esteso
	mouse_filter = Control.MOUSE_FILTER_STOP
	vbox_obj.minimum_size_changed.connect(update_min_height)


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
	box.visible = mode != Mode.SQUARES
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


func set_mode(new_mode: Mode) -> void:
	mode = new_mode
	var only_squares = mode == Mode.SQUARES
	for key in sections:
		if sections[key].n_max > 0:
			sections[key].title.visible = not only_squares
			var box = vbox_obj.get_node(key + "_box")
			box.visible = not only_squares and box.get_child_count() > 0
	vbox_obj.add_theme_constant_override("separation", 10 if only_squares else 6)
	scroll_obj.scroll_vertical = 0
	
	# Con i soli quadratini il pannello è alto quanto il contenuto, altrimenti riempie lo spazio
	size_flags_vertical = Control.SIZE_EXPAND if only_squares else Control.SIZE_EXPAND_FILL
	update_min_height()
	arrow_obj.rotation = PI if mode == Mode.EXPANDED else 0.0
	expand.emit(mode == Mode.EXPANDED)


func update_min_height() -> void:
	custom_minimum_size.y = base_min_height
	if mode == Mode.SQUARES:
		custom_minimum_size.y = maxf(vbox_obj.get_combined_minimum_size().y + scroll_obj.offset_top - scroll_obj.offset_bottom, handle_min_height)


# Un tocco passa alla forma successiva, trascinando si sceglie se allargare o ridurre
func _on_handle_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		drag_start = event.global_position.y
		return
	
	var movement = event.global_position.y - drag_start
	if absf(movement) < drag_distance:
		set_mode((mode + 1) % Mode.size() as Mode)
	else:
		set_mode(clampi(mode + int(signf(movement)), Mode.SQUARES, Mode.EXPANDED) as Mode)


func _on_parola_show_path(word: String) -> void:
	show_path.emit(word)


func set_yesterday_mode() -> void:
	handle_obj.hide()
	scroll_obj.offset_right = -8
