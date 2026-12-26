extends Control
# Finestra di una parola: opinione del giocatore, definizioni e fonti

signal opinion_changed(word: String, opinion: Dictionary)

const max_text_height = 0.45 #frazione dello schermo oltre la quale il testo scorre
const up_color = Color(0.22, 0.6, 0.35)
const down_color = Color(0.78, 0.28, 0.3)
const flag_color = Color(0.85, 0.55, 0.15)
const link_color = Color(0.5, 0.75, 1)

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


# info: descritto in server/README.md, ogni campo è facoltativo
# opinion: {"vote": -1, 0 o 1, "flag": bool}, vuoto se non ancora espressa
func open(new_word: String, info: Dictionary, opinion: Dictionary) -> void:
	word = new_word
	title_obj.text = word
	up_obj.set_pressed_no_signal(opinion.get("vote", 0) > 0)
	down_obj.set_pressed_no_signal(opinion.get("vote", 0) < 0)
	flag_obj.set_pressed_no_signal(opinion.get("flag", false))
	
	text_obj.clear()
	var lemmas = get_texts(info, "lemmi")
	if not lemmas.is_empty():
		text_obj.add_text("Forma di " + ", ".join(lemmas))
	var entries = get_dictionaries(info, "voci")
	for entry in entries:
		add_entry(entry)
	if text_obj.get_parsed_text().is_empty():
		text_obj.add_text("Definizione non ancora disponibile.")
	add_sources(entries)
	
	# Se conosco solo il lemma cerco quello, i vocabolari non elencano le forme flesse
	var searched = word if lemmas.is_empty() else lemmas[0]
	link = "https://www.google.com/search?q=" + searched.uri_encode() + "+vocabolario"
	
	show()
	scroll_obj.scroll_vertical = 0
	update_text_height()


# La finestra si adatta al testo, fino all'altezza massima
func update_text_height() -> void:
	scroll_obj.custom_minimum_size.y = minf(text_obj.get_content_height(), size.y * max_text_height)


# Una voce del dizionario: una parola può averne più di una
func add_entry(entry: Dictionary) -> void:
	var definitions = get_texts(entry, "definizioni")
	if definitions.is_empty():
		return
	if definitions.size() > 1:
		for i in definitions.size():
			definitions[i] = "%d. %s" % [i + 1, definitions[i]]
	
	# Il lemma serve solo se è diverso dalla parola del titolo
	var lemma = get_text(entry, "lemma")
	add_title("" if lemma.to_upper() == word else lemma)
	text_obj.add_text("\n".join(definitions))


# Le licenze come CC BY-SA chiedono di citare la fonte e la licenza, con i relativi link
func add_sources(entries: Array) -> void:
	var added := {}
	for entry in entries:
		var url = get_text(entry, "url")
		var source_name = get_text(entry, "fonte")
		if source_name.is_empty() and is_web_link(url):
			source_name = url.get_slice("://", 1).get_slice("/", 0).trim_prefix("www.")
		var license = get_text(entry, "licenza")
		var key = [source_name, url, license]
		if source_name.is_empty() or added.has(key):
			continue
		if added.is_empty():
			add_title("Fonte")
		else:
			text_obj.add_text("\n")
		added[key] = true
		
		var lemma = get_text(entry, "lemma")
		add_link(source_name + (": " + lemma if lemma else ""), url)
		if not license.is_empty():
			text_obj.add_text(" (")
			add_link(license, get_license_url(license))
			text_obj.add_text(")")


# "CC BY-SA 4.0" -> https://creativecommons.org/licenses/by-sa/4.0/deed.it
func get_license_url(license: String) -> String:
	var parts = license.to_lower().split(" ", false)
	if parts.size() != 3 or parts[0] != "cc" or not parts[1].begins_with("by") or not parts[2].is_valid_float():
		return ""
	return "https://creativecommons.org/licenses/%s/%s/deed.it" % [parts[1], parts[2]]


func add_link(text: String, url: String) -> void:
	if not is_web_link(url):
		text_obj.add_text(text)
		return
	text_obj.push_color(link_color)
	text_obj.push_meta(url)
	text_obj.add_text(text)
	text_obj.pop()
	text_obj.pop()


# Apro solo indirizzi web
func is_web_link(url: String) -> bool:
	return url.begins_with("https://") or url.begins_with("http://")


func get_text(data: Dictionary, key: String) -> String:
	var value = data.get(key)
	return value.strip_edges() if value is String else ""


# Testi non vuoti di una lista, accetto anche un testo singolo
func get_texts(data: Dictionary, key: String) -> PackedStringArray:
	var value = data.get(key)
	var texts := PackedStringArray()
	for item in value if value is Array else [value]:
		if item is String and not item.strip_edges().is_empty():
			texts.append(item.strip_edges())
	return texts


func get_dictionaries(data: Dictionary, key: String) -> Array:
	var value = data.get(key)
	return value.filter(func(item): return item is Dictionary) if value is Array else []


# Titolo in grigio, staccato dal testo precedente
func add_title(section_title: String) -> void:
	if not text_obj.get_parsed_text().is_empty():
		text_obj.add_text("\n\n")
	if section_title.is_empty():
		return
	text_obj.push_color(get_theme_color("font_color", "MutedLabel"))
	text_obj.add_text(section_title + "\n")
	text_obj.pop()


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


func _on_text_meta_clicked(meta: Variant) -> void:
	OS.shell_open(str(meta))


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		hide()
