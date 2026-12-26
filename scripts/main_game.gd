extends Control

const grid_size = 4
const min_word_length = 4
const directions: Array[Vector2] = [
	Vector2(0, -1), Vector2(1, -1), Vector2(1, 0), Vector2(1, 1),
	Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1)
]
const scaling_vel = 0.5

@onready var grid_obj = $VBox/Grid
@onready var grid_gridCont_obj = $VBox/Grid/GridContainer
@onready var display_obj = $VBox/Display
@onready var wordPanel_obj = $VBox/WordPanel
@onready var progressBar_obj = $VBox/ProgressBar
@onready var stats_obj = %Stats
# Non presenti in yesterday_game
@onready var panel_bonus_obj: PanelContainer = get_node_or_null("VBox/Display/PanelBonus")
@onready var button_hint_obj: Button = get_node_or_null("%ButtonHint")


signal attempt_result(word_finded: Attempt.Result, word: String)
signal game_complete()
signal message(text: String)
signal new_aid(text: String)

var yesterday_mode = false
var completed = false
var prefix_shown = false #aiuto: mostro le prime lettere corrette delle parole sbagliate
var results_loaded = false #prima di allora gli aiuti si sbloccano senza messaggio

var words: PackedStringArray = [] #colleziono tutte le parole
var startingWords: PackedVector2Array = [] #colleziono tutti gli inizi delle parole
var bonus: PackedStringArray = [] #colleziono tutte le parole bonus

var words_finded: PackedStringArray = [] #colleziono le parole trovate
var bonus_finded: PackedStringArray = [] #colleziono le parole bonus trovate

var hints_to_restore: Array = [] #indizi salvati, da mostrare quando la griglia è pronta

var grid_target_scale := 1.0 #serve per l'animazione del dimensionamento


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var current_scale: float = grid_gridCont_obj.scale.x
	if is_equal_approx(current_scale, grid_target_scale):
		return
	
	# Se sono in yesterday_mode salto l'animazione
	var new_scale = grid_target_scale if yesterday_mode else move_toward(current_scale, grid_target_scale, delta * scaling_vel)
	grid_gridCont_obj.scale = Vector2.ONE * new_scale
	grid_obj.custom_minimum_size = grid_gridCont_obj.size * new_scale


func _input(event: InputEvent) -> void:
	if event.is_action_released("click") and grid_obj.valid_attempt and grid_obj.is_visible_in_tree(): #TODO: assegnare a Grid?
		evaluate_attempt(display_obj.text)


func evaluate_attempt(word: String) -> void:
	var result := Attempt.Result.WRONG
	if words_finded.has(word) or bonus_finded.has(word):
		result = Attempt.Result.REPEATED
		message.emit("Parola già trovata")
	elif words.has(word):
		result = Attempt.Result.NEW_FIND
		words_finded.append(word)
		wordPanel_obj.add_word(word)
		progressBar_obj.increase(word.length())
	elif bonus.has(word):
		result = Attempt.Result.BONUS
		bonus_finded.append(word)
		wordPanel_obj.add_bonus(word)
		progressBar_obj.increase_bonus(word.length())
		panel_bonus_obj.show()
	elif word.length() >= min_word_length:
		message.emit("Parola non valida")
	elif word.length() > 1: # Un solo tocco non è un tentativo
		message.emit("Parola troppo corta")
	
	var correct_letters = 0
	if prefix_shown and result == Attempt.Result.WRONG and word.length() > 1:
		correct_letters = count_correct_letters(word)
	grid_obj.set_answer(result, word, correct_letters)
	stats_obj.add_attempt(word)
	attempt_result.emit(result, word)


# Il più lungo inizio in comune con una parola ancora da trovare
func count_correct_letters(attempt: String) -> int:
	var best = 0
	for word in words:
		if words_finded.has(word):
			continue
		var n = 0
		while n < mini(word.length(), attempt.length()) and word[n] == attempt[n]:
			n += 1
		best = maxi(best, n)
	return best


func load_game(data: Dictionary) -> void:
	if yesterday_mode:
		grid_obj.set_yesterday_mode()
		wordPanel_obj.set_yesterday_mode()
		stats_obj.set_yesterday_mode()
	
	# Aggiungi le parole
	words = PackedStringArray(data.words)
	progressBar_obj.increase_max_value("".join(words).length())
	
	# Salvo le posizioni iniziali
	for i_start in data.startingLinks:
		startingWords.append(Vector2(i_start[0], i_start[1]))
	
	# salvo le parole bonus
	bonus = PackedStringArray(data.get("bonus", []))
	
	# Carica le parole odierne
	grid_obj.instantiate(data)
	wordPanel_obj.instantiate(data)


func load_results(save: Dictionary) -> void:
	# Ignoro le parole salvate che non appartengono alla griglia
	for i_parola in save.get("wordsFinded", []):
		if words.has(i_parola) and not words_finded.has(i_parola):
			words_finded.append(i_parola)
			wordPanel_obj.add_word(i_parola)
			progressBar_obj.increase(i_parola.length())
			grid_obj.remove_word(i_parola)
	
	for i_parola in save.get("bonusFinded", []):
		if bonus.has(i_parola) and not bonus_finded.has(i_parola):
			bonus_finded.append(i_parola)
			wordPanel_obj.add_bonus(i_parola)
			progressBar_obj.increase_bonus(i_parola.length())
	
	# Carico le statistiche
	var stats: Dictionary = save.get("stats", {})
	if not stats.is_empty():
		stats_obj.set_timer(stats.get("timer", 0))
		stats_obj.set_attempts(stats.get("attempts_n", 0))
		if not yesterday_mode:
			button_hint_obj.set_hints_left(stats.get("hints_left", History.max_hints))
			hints_to_restore = stats.get("hints", []).duplicate()
	
	# Partita già completata in precedenza: non riparte il tempo e non ripeto il messaggio
	if words_finded.size() == words.size():
		completed = true
		stats_obj.set_process(false)
	
	# Se sono in yesterday_mode rivelo le rimanenti
	if yesterday_mode:
		wordPanel_obj.reveal_remaining_words()
	
	results_loaded = true


func _on_wordpanel_show_path(word: String) -> void:
	var path = find_path_from_json(word)
	if path.is_empty():
		print("Errore: path non trovato della parola ", word)
		return
	
	grid_obj.show_path(path)


func find_path_from_json(word: String) -> Array[Vector2]:
	# Cerco l'indice della parola nel json
	var index = words.find(word)
	if index != -1:
		return find_path_recursive_step([startingWords[index]], word)
	
	if bonus.has(word):
		# Per le parole bonus non ho startingWords, devo trovarla manualmente
		for x in grid_size:
			for y in grid_size:
				if grid_obj.tiles[x][y].get_letter() == word[0]:
					var path = find_path_recursive_step([Vector2(x, y)], word)
					if not path.is_empty():
						return path
	
	return []


# Prolunga path fino a completare word, restituisce un Array vuoto se non è possibile
func find_path_recursive_step(path: Array[Vector2], word: String) -> Array[Vector2]:
	if path.size() == word.length():
		return path
	
	for dir in directions:
		var new_tile = path[-1] + dir
		if new_tile.x < 0 or new_tile.x >= grid_size or new_tile.y < 0 or new_tile.y >= grid_size:
			continue
		if path.has(new_tile) or grid_obj.tiles[new_tile.x][new_tile.y].get_letter() != word[path.size()]:
			continue
		
		path.append(new_tile)
		if not find_path_recursive_step(path, word).is_empty():
			return path
		path.pop_back()
	
	return []


func _on_grid_clear() -> void:
	for word in hints_to_restore:
		if words.has(word) and not words_finded.has(word):
			add_hint(word)
	hints_to_restore.clear()
	
	if not completed and not yesterday_mode and progressBar_obj.value >= progressBar_obj.max_value:
		completed = true
		stats_obj.set_process(false)
		game_complete.emit()


func _on_aid_unlocked(id: String, aid_message: String) -> void:
	if yesterday_mode:
		return
	
	match id:
		"initials":
			grid_obj.number_shown = true
		"heatmap":
			grid_obj.heatmap_shown = true
		"prefix":
			prefix_shown = true
	
	if results_loaded:
		new_aid.emit(aid_message)


func _on_word_panel_expand(expansion_toggle: bool) -> void:
	grid_target_scale = 0.5 if expansion_toggle else 1.0


func get_stats() -> Dictionary:
	var hints = hints_to_restore.duplicate()
	for hint in grid_obj.hints_list:
		hints.append(hint.word)
	return {
		"timer": stats_obj.time,
		"attempts_n": stats_obj.attempts_n,
		"hints_left": button_hint_obj.hints_left,
		"hints": hints
	}


func _on_button_hint_pressed() -> void:
	# Cerco in ordine casuale una parola non ancora trovata a cui associare un indizio
	var candidates = Array(words)
	candidates.shuffle()
	for word in candidates:
		if not words_finded.has(word) and add_hint(word):
			button_hint_obj.set_hints_left(button_hint_obj.hints_left - 1)
			return
	
	message.emit("Nessun altro indizio da mostrare")


# Restituisce false se l'indizio è già presente o non è possibile mostrarlo
func add_hint(word: String) -> bool:
	var path = find_path_from_json(word)
	if path.size() < 2:
		return false
	
	var direction = path[1] - path[0]
	for hint in grid_obj.hints_list:
		if hint.word == word or (hint.grid_pos == path[0] and hint.direction == direction):
			return false
	
	grid_obj.add_hint(path[0], direction, word)
	return true
