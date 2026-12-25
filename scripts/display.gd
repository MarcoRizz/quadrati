extends Label

# In yesterday_game il pannello bonus non è presente
@onready var panel_bonus_obj: PanelContainer = get_node_or_null("PanelBonus")
@onready var timer_obj: Timer = get_node_or_null("PanelBonus/TimerBonus")


func _on_grid_attempt_changed(add_char: bool, letter: String) -> void:
	if add_char:
		text += letter
	else:
		text = text.left(-1)


func _on_grid_clear() -> void:
	text = ""


func _on_panel_bonus_visibility_changed() -> void:
	if panel_bonus_obj.visible:
		timer_obj.start()


func _on_timer_bonus_timeout() -> void:
	panel_bonus_obj.hide()
