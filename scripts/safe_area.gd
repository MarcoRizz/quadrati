extends MarginContainer
# Tiene il gioco fuori da notch e barre di sistema e ne limita la larghezza sugli schermi larghi

const margin = 12.0
const max_content_width = 480.0
const min_top_mobile = 40.0 #alcuni telefoni non dichiarano la zona della fotocamera


func _ready() -> void:
	get_viewport().size_changed.connect(update_margins)
	update_margins()


func update_margins() -> void:
	var view_size = get_viewport_rect().size
	var top = margin
	var bottom = margin
	
	if OS.has_feature("mobile"):
		var window_size = Vector2(DisplayServer.window_get_size())
		var safe_area = Rect2(DisplayServer.get_display_safe_area())
		if window_size.y > 0 and safe_area.has_area():
			var ratio = view_size.y / window_size.y
			top = safe_area.position.y * ratio + margin
			bottom = maxf(window_size.y - safe_area.end.y, 0.0) * ratio + margin
		top = maxf(top, min_top_mobile)
	
	var side = maxf(margin, (view_size.x - max_content_width) / 2)
	add_theme_constant_override("margin_top", int(top))
	add_theme_constant_override("margin_bottom", int(bottom))
	add_theme_constant_override("margin_left", int(side))
	add_theme_constant_override("margin_right", int(side))
