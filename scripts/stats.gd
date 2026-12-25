extends HBoxContainer

@onready var label_obj = $Time
@onready var tentativi_obj = $Tentativi

var time: float = 0.0
var shown_secs: int = -1 #ultimo secondo scritto a schermo

var attempts_n: int = 0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	set_timer(time + delta)


func set_attempts(value: int) -> void:
	attempts_n = value
	tentativi_obj.text = "1 tentativo" if attempts_n == 1 else "%d tentativi" % attempts_n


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
	label_obj.text = History.format_time(time)


func set_yesterday_mode() -> void:
	set_process(false)
