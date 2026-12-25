extends PanelContainer
# Messaggio breve che scompare da solo

const visible_time = 1.2 #secondi
const fade_time = 0.3

@onready var label_obj = $Label

var tween: Tween


# center_y: altezza dello schermo a cui centrare il messaggio
func show_message(text: String, center_y: float) -> void:
	label_obj.text = text
	reset_size()
	position = Vector2((get_viewport_rect().size.x - size.x) / 2, center_y - size.y / 2)
	modulate.a = 1.0
	show()
	
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_interval(visible_time)
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(hide)
