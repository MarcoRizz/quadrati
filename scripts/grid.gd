extends Control

const result_time = 0.5 #secondi in cui mostro il risultato
const prefix_result_time = 1.0 #di più se ci sono lettere corrette da leggere
const prefix_color = Color(0.45, 0.85, 0.4)

const hint_obj = preload("res://scripts/hint_arrow.gd")

@onready var path: Line2D = $GridContainer/Path
@onready var grid_obj = $GridContainer
@onready var timer_obj = $Timer

@onready var tiles = [[$GridContainer/tile00, $GridContainer/tile01, $GridContainer/tile02, $GridContainer/tile03],
					  [$GridContainer/tile10, $GridContainer/tile11, $GridContainer/tile12, $GridContainer/tile13],
					  [$GridContainer/tile20, $GridContainer/tile21, $GridContainer/tile22, $GridContainer/tile23],
					  [$GridContainer/tile30, $GridContainer/tile31, $GridContainer/tile32, $GridContainer/tile33]]

signal attempt_changed(add_char: bool, char: String)
signal clear()

var attempt_tiles: Array[Object]
var ready_for_attempt = false
var valid_attempt = false
var number_shown = false
var heatmap_shown = false

var rot_on = 0 #comando di rotazione: -1 antiorario, 0 fermo, +1 orario
var rot_last = 0.0 #ultimo angolo statico, in radianti [0, 2PI)
var rot_speed = 2.0

var hints_list: Array[Node2D] = []

var yesterday_mode = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	get_tree().call_group("tiles_group", "show_number", number_shown)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if rot_on != 0:
		grid_obj.rotation += delta * rot_speed * rot_on
		
		var rot_target = rot_last + (PI / 2 * rot_on)
		
		# Verifica se l'angolo ha superato il limite
		if (rot_on == 1 and grid_obj.rotation > rot_target) or (rot_on == -1 and grid_obj.rotation < rot_target):
			# Correggi l'angolo
			rot_last = fposmod(rot_target, TAU)
			grid_obj.rotation = rot_last
			rot_on = 0  # Ferma la rotazione
			# Se sto ancora mostrando un risultato ci pensa il timer
			ready_for_attempt = timer_obj.is_stopped()

		for tile in get_tree().get_nodes_in_group("tiles_group"):
				tile.rotation = -grid_obj.rotation


func _input(event):
	if event.is_action_released("click"):
		if not valid_attempt and timer_obj.is_stopped():
			#potrei avere un path plottato
			path.mod_clear_points()
			path.default_color = Color.YELLOW


func instantiate(data: Dictionary) -> void:
	# Assegno le lettere
	get_tree().call_group("tiles_group", "set_letter", data.grid)
	
	# Assegno le tessere iniziali
	var index = 0
	for tile in data.startingLinks:
		tiles[tile[0]][tile[1]].startingWords.append(data.words[index])
		index += 1
	
	# Assegno le parole di passaggio
	get_tree().call_group("tiles_group", "set_passingWords", data.passingLinks, data.words)
	
	# Aggiorno la griglia
	get_tree().call_group("tiles_group", "number_update", yesterday_mode)
	timer_obj.start()


func _on_tile_attempt_start(recived_tile: Object, letter: String) -> void:
	if ready_for_attempt:
		path.mod_clear_points()
		path.default_color = Color.YELLOW
		valid_attempt = true
		
		#aggiungo selezione
		path.mod_add_point(recived_tile.position + recived_tile.size / 2)
		attempt_tiles.append(recived_tile)
		recived_tile.selection_ok()
		
		#attivo il segnale attempt_changed
		attempt_changed.emit(true, letter)

func _on_tile_selection_attempt(recived_tile: Object, selected: bool, letter: String):
	if valid_attempt:
		var attempt_len = attempt_tiles.size()
		#capisco se sto tornando indietro o progredendo
		if selected:
			if attempt_len > 1 and recived_tile == attempt_tiles[-2]:
				# Se la tile selezionata è la penultima significa che sto tornando indietro --> undo ultima selezione
				path.mod_remove_point(path.get_point_count() - 1)
				attempt_tiles[-1].remove_selection()
				attempt_tiles.resize(attempt_len - 1)
				
				attempt_changed.emit(not selected, letter)
		else:
			if recived_tile.grid_vect.distance_to(attempt_tiles[-1].grid_vect) < 1.5:
				#aggiungo selezione
				path.mod_add_point(recived_tile.position + recived_tile.size / 2)
				attempt_tiles.append(recived_tile)
				recived_tile.selection_ok()
				
				attempt_changed.emit(not selected, letter)


# correct_letters: per una parola sbagliata, quante lettere iniziali evidenziare
func set_answer(result: Attempt.Result, word: String, correct_letters := 0) -> void:
	var color: Color
	match result:
		Attempt.Result.WRONG:
			color = Color(1, 0.6, 0.6)
		Attempt.Result.NEW_FIND:
			color = Color(0.6, 1, 0.6)
		Attempt.Result.REPEATED:
			color = Color(0.6, 0.6, 0.6)
		Attempt.Result.BONUS:
			color = Color.LIGHT_SEA_GREEN
	
	path.default_color = color
	ready_for_attempt = false
	valid_attempt = false
	get_tree().call_group("tiles_group", "set_result", color)
	if correct_letters > 0:
		path.highlight(correct_letters, prefix_color)
		for tile in attempt_tiles.slice(0, correct_letters):
			tile.set_result(prefix_color)
	
	if result == Attempt.Result.NEW_FIND:
		remove_word(word)
		if heatmap_shown:
			update_heatmap() # Subito, senza aspettare che il risultato scompaia
		# se era presente un indizio collegato, lo elimino
		for hint_i in hints_list.duplicate():
			if word == hint_i.word or (attempt_tiles[0].grid_vect == hint_i.grid_pos and attempt_tiles[1].grid_vect - attempt_tiles[0].grid_vect == hint_i.direction):
				hints_list.erase(hint_i)
				hint_i.queue_free()
	
	# aspetto il tempo di mostrare il risultato
	timer_obj.start(prefix_result_time if correct_letters > 0 else result_time)


func remove_word(word: String) -> void:
	get_tree().call_group("tiles_group", "remove_word", word)


func _on_rotate_clockwise_pressed() -> void:
	rot_on = 1 if rot_on == 0 else rot_on
	ready_for_attempt = false


func _on_rotate_counter_clockwise_pressed() -> void:
	rot_on = -1 if rot_on == 0 else rot_on
	ready_for_attempt = false


func show_path(grid_coords: Array) -> void:
	if rot_on == 0:
		path.mod_clear_points()
		path.default_color = Color(0.3, 0.5, 1)
		for i_coord in grid_coords:
			var i_tile = tiles[i_coord.x][i_coord.y]
			path.mod_add_point(i_tile.position + i_tile.size / 2)


func _on_timer_timeout() -> void:
	attempt_tiles.clear()
	path.mod_clear_points()
	get_tree().call_group("tiles_group", "clear", yesterday_mode)
	get_tree().call_group("tiles_group", "show_number", number_shown and not yesterday_mode)
	if heatmap_shown:
		update_heatmap()
	clear.emit()
		
	ready_for_attempt = not yesterday_mode and rot_on == 0


# Coloro ogni lettera in base a quante parole ancora da trovare la usano
func update_heatmap() -> void:
	var all_tiles = get_tree().get_nodes_in_group("tiles_group")
	var max_words = 1
	for tile in all_tiles:
		max_words = maxi(max_words, tile.passingWords.size())
	for tile in all_tiles:
		tile.set_heat(float(tile.passingWords.size()) / max_words)


func set_yesterday_mode() -> void:
	yesterday_mode = true


func add_hint(center: Vector2, direction: Vector2, word: String) -> void:
	var new_hint = hint_obj.new()
	new_hint.place(tiles[center[0]][center[1]].position + tiles[center[0]][center[1]].size / 2, center, direction, word)
	grid_obj.add_child(new_hint)
	hints_list.append(new_hint)
