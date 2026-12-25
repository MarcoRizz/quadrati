extends Button

@export var hints_left: int = History.max_hints

@onready var label_obj = $Label


func _ready() -> void:
	label_obj.text = str(hints_left)


func set_hints_left(value: int) -> void:
	hints_left = value
	label_obj.text = str(hints_left)
	
	disabled = hints_left <= 0
	modulate.a = 0.4 if disabled else 1.0
