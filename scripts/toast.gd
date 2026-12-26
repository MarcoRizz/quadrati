extends PanelContainer
# Messaggio breve che scompare da solo, oppure fisso finché non viene chiuso

const visible_time = 1.2 #secondi
const fade_time = 0.3
const move_speed = 12.0
const front_z = 10 #sopra ai pannelli
const fixed_z = 2 #un messaggio fisso resta sotto ai pannelli

@onready var label_obj = $Label

var tween: Tween
var word_obj: Label #la parola in corso, il messaggio non deve coprirla
var fixed_text := "" #ricompare quando finisce un messaggio breve


func _ready() -> void:
	set_process(visible)
	visibility_changed.connect(func(): set_process(visible))


# La parola si sposta quando cambia la dimensione del pannello, il messaggio la segue
func _process(delta: float) -> void:
	position = position.lerp(get_target_position(), minf(delta * move_speed, 1.0))


func show_message(text: String, new_word_obj: Label) -> void:
	set_text(text, new_word_obj, front_z)
	tween = create_tween()
	tween.tween_interval(visible_time)
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(_on_message_end)


# Il messaggio resta visibile fino a close_fixed()
func show_fixed(text: String, new_word_obj: Label) -> void:
	fixed_text = text
	set_text(text, new_word_obj, fixed_z)


func close_fixed() -> void:
	if fixed_text.is_empty():
		return
	fixed_text = ""
	if tween and tween.is_running():
		return # C'è un messaggio breve, scompare da solo
	tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_time)
	tween.tween_callback(hide)


func _on_message_end() -> void:
	if fixed_text.is_empty():
		hide()
	else:
		show_fixed(fixed_text, word_obj)


func set_text(text: String, new_word_obj: Label, new_z: int) -> void:
	if tween:
		tween.kill()
	word_obj = new_word_obj
	z_index = new_z
	label_obj.text = text
	reset_size()
	position = get_target_position()
	modulate.a = 1.0
	show()


func get_target_position() -> Vector2:
	if not is_instance_valid(word_obj):
		return position
	
	# Un messaggio fisso prende il posto della parola quando è vuoto, per non coprire il pannello
	var word_rect = word_obj.get_global_rect()
	var center_y = word_rect.position.y - 20
	if z_index == fixed_z and word_obj.text.is_empty():
		center_y = word_rect.get_center().y
	return Vector2((get_viewport_rect().size.x - size.x) / 2, center_y - size.y / 2)
