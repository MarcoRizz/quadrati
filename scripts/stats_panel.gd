extends Control

signal share_pressed()
signal replay_pressed()
signal send_data_toggled(toggled_on: bool)

@onready var title_obj = $Center/Panel/VBox/Title
@onready var values_obj = $Center/Panel/VBox/Values
@onready var replayButton_obj = $Center/Panel/VBox/ReplayButton


# summary: vedi History.get_summary
# can_replay: se mostrare il pulsante per rivedere l'animazione finale
func open(title: String, summary: Dictionary, can_replay: bool) -> void:
	title_obj.text = title
	replayButton_obj.visible = can_replay
	for child in values_obj.get_children():
		child.free()
	
	add_value("Giorni di fila", str(summary.streak))
	add_value("Serie migliore", str(summary.best_streak))
	add_value("Partite giocate", str(summary.played))
	add_value("Partite completate", str(summary.completed))
	add_value("Parole trovate", "%d%%" % summary.found_percent)
	add_value("Tempo migliore", History.format_time(summary.best_time) if summary.best_time > 0 else "-")
	show()


func set_send_data(enabled: bool) -> void:
	$Center/Panel/VBox/SendDataButton.set_pressed_no_signal(enabled)


func _on_send_data_button_toggled(toggled_on: bool) -> void:
	send_data_toggled.emit(toggled_on)


func add_value(description: String, value: String) -> void:
	var box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	
	var value_obj = Label.new()
	value_obj.text = value
	value_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_obj.add_theme_font_size_override("font_size", 28)
	box.add_child(value_obj)
	
	var description_obj = Label.new()
	description_obj.text = description
	description_obj.theme_type_variation = "MutedLabel"
	description_obj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(description_obj)
	
	values_obj.add_child(box)


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		hide()


func _on_share_button_pressed() -> void:
	share_pressed.emit()


func _on_replay_button_pressed() -> void:
	replay_pressed.emit()
