extends PanelContainer

@onready var label_obj = $MarginContainer/Time
@onready var tentativi_obj = $MarginContainer/Tentativi

var time: float = 0.0
var shown_secs: int = -1 #ultimo secondo scritto a schermo

var attempts_n: int = 0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	set_timer(time + delta)


func set_attempts(value: int) -> void:
	attempts_n = value
	tentativi_obj.text = "T:%03d" % attempts_n


func add_attempt(word: String) -> void:
	if word.length() > 3:
		set_attempts(attempts_n + 1)


func set_timer(value: float) -> void:
	time = value
	
	# Aggiorno il testo solo quando cambia il secondo
	var total_secs = int(time)
	if total_secs == shown_secs:
		return
	shown_secs = total_secs
	
	var secs = total_secs % 60
	var mins = total_secs / 60 % 60
	var hours = total_secs / 3600 % 24
	if hours == 0:
		label_obj.text = "%02d:%02d" % [mins, secs]
	else:
		label_obj.text = "%02dh%02d:%02d" % [hours, mins, secs]


func set_yesterday_mode() -> void:
	set_process(false)
