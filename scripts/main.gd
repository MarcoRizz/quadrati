extends CanvasLayer

const http_json_source = "https://script.google.com/macros/s/AKfycby6N9vEbuGpOp5Xn03sroodyP4UGcMLt2qHz2rnV-6AtMLJDodd3TvTnt_gZvTRpic/exec"
const http_timeout = 15.0 #secondi, oltre i quali uso la griglia salvata

const fileName_actual_grid := "user://savejson.save"
const fileName_actual_results := "user://savegame.save"
const fileName_old_grid := "user://lastsavedjson.save"
const fileName_old_results := "user://lastsavedgame.save"
const fileName_history := "user://history.save"
const fileName_opinions := "user://opinions.save"

# Secondi entro cui invio i dati al server, i risultati cambiano spesso mentre si gioca
const result_send_delay = 120.0
const opinion_send_delay = 3.0

const main_game_scene = preload("res://scenes/main_game.tscn")
const yesterday_game_scene = preload("res://scenes/yesterday_game.tscn")

@onready var vbox_obj = $SafeArea/VBox
@onready var game_obj = $SafeArea/VBox/Game
@onready var midText_obj = $MidText
@onready var title_obj = $SafeArea/VBox/Header/Title
@onready var yesterdayButton_obj = $SafeArea/VBox/Header/YesterdayButton
@onready var statsButton_obj = $SafeArea/VBox/Header/StatsButton
@onready var statsPanel_obj = $StatsPanel
@onready var toast_obj = $Toast
@onready var winAnimation_obj = $WinAnimation
@onready var wordInfo_obj = $WordInfo
@onready var dataSender_obj = $DataSender

var todaysJson: Dictionary = {}
var todaysSave: Dictionary = {}
var history: Dictionary = {} # Vedi History
var shownJson: Dictionary = {} # Partita a schermo, di oggi o di ieri
var opinions: Dictionary = {} # {numero della griglia: {parola: opinione}}

var ready_to_play = false # Da quando la imposto true salvo la partita alla chiusura dell'app


func _ready() -> void:
	game_obj.hide()
	midText_obj.show()
	yesterdayButton_obj.disabled = true # Finché non ho caricato la partita di oggi
	statsButton_obj.disabled = true
	connect_game()
	dataSender_obj.url = http_json_source
	statsPanel_obj.set_send_data(dataSender_obj.enabled)
	
	# Richiedo il file json di oggi
	var http_request = HTTPRequest.new()
	http_request.timeout = http_timeout
	add_child(http_request)
	http_request.request_completed.connect(_http_request_completed)
	
	var error = http_request.request(http_json_source + get_client_params())
	if error != OK:
		print("An error occurred in the HTTP request, error ", error)
		load_saved_grid()


# Informazioni del client da allegare alla richiesta
func get_client_params() -> String:
	return "?userAgent=%s&userLocale=%s" % [OS.get_name().uri_encode(), OS.get_locale().uri_encode()]


# Called when the HTTP request is completed.
func _http_request_completed(result: int, _response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		print("An error occurred in the HTTP request, error ", result)
		load_saved_grid()
		return
	
	# Ricevo il grid odierno
	var received_json = parse_dictionary(body.get_string_from_utf8())
	if not valid_game_file(received_json):
		print("JSON not corresponding, load saved JSON")
		load_saved_grid()
		return
	todaysJson = received_json
	
	# Se è cambiato giorno archivio la griglia precedente e salvo quella nuova
	var local_saved_game = load_json_file(fileName_actual_grid)
	var local_is_valid = valid_game_file(local_saved_game)
	if not local_is_valid or local_saved_game.todaysNum != todaysJson.todaysNum:
		if local_is_valid:
			save_dictionary_file(local_saved_game, fileName_old_grid)
		save_dictionary_file(todaysJson, fileName_actual_grid)
	
	load_todays_data_to_game()


# Senza una griglia valida dal server uso l'ultima salvata
func load_saved_grid() -> void:
	var saved_json = load_json_file(fileName_actual_grid)
	if not valid_game_file(saved_json):
		print("No valid saved JSON")
		midText_obj.text = "Connessione assente,\nriprova più tardi"
		return
	todaysJson = saved_json
	load_todays_data_to_game()


func load_todays_data_to_game() -> void:
	# Carico il salvataggio precedente
	todaysSave = load_json_file(fileName_actual_results)
	var save_is_valid = valid_save_file(todaysSave)
	if not save_is_valid or todaysSave.todaysNum != todaysJson.todaysNum:
		if save_is_valid:
			# Copia il contenuto del file in un nuovo file fileName_old_results
			save_dictionary_file(todaysSave, fileName_old_results)
		#creo un nuovo Dizionario vuoto col numero odierno
		todaysSave = {"todaysNum": todaysJson.todaysNum, "wordsFinded": []}
	# I salvataggi delle versioni precedenti possono non avere questi campi
	todaysSave.merge({"bonusFinded": [], "stats": {}})
	
	load_history()
	load_opinions()
	
	# Carico la schermata
	set_shown_game(todaysJson)
	game_obj.load_game(todaysJson)
	game_obj.load_results(todaysSave)
	game_obj.show()
	midText_obj.hide()
	yesterdayButton_obj.disabled = false
	statsButton_obj.disabled = false
	ready_to_play = true
	dataSender_obj.schedule(5.0) # Ciò che era rimasto in coda


func load_history() -> void:
	history = load_json_file(fileName_history)
	# Recupero anche l'ultima partita archiviata, può essere precedente allo storico
	var old_json = load_json_file(fileName_old_grid)
	var old_save = load_json_file(fileName_old_results)
	if valid_game_file(old_json) and valid_save_file(old_save) and old_json.todaysNum == old_save.todaysNum:
		History.record(history, old_json, old_save)
	History.record(history, todaysJson, todaysSave)


# Tengo solo le opinioni delle partite ancora visibili, le altre sono già state inviate
func load_opinions() -> void:
	opinions = load_json_file(fileName_opinions)
	for day in opinions.keys():
		if int(day) < int(todaysJson.todaysNum) - 1 or not opinions[day] is Dictionary:
			opinions.erase(day)


func connect_game() -> void:
	game_obj.wordPanel_obj.show_info.connect(_on_show_word_info)
	if game_obj.yesterday_mode:
		return
	game_obj.attempt_result.connect(_on_game_attempt_result)
	game_obj.game_complete.connect(_on_game_game_complete)
	game_obj.message.connect(show_message)
	game_obj.new_aid.connect(func(text): toast_obj.show_fixed(text, game_obj.display_obj))
	game_obj.grid_obj.attempt_changed.connect(toast_obj.close_fixed.unbind(2)) # Inizia un nuovo tentativo


func show_message(text: String) -> void:
	toast_obj.show_message(text, game_obj.display_obj)


func set_shown_game(json: Dictionary) -> void:
	shownJson = json
	title_obj.text = "QUADRATI #%d" % int(json.todaysNum)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
	
	# Se ricevi una notifica di chiusura salvo le stats
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if ready_to_play and not game_obj.yesterday_mode:
			save_game()
		dataSender_obj.send() # Se non fa in tempo, ci riprova al prossimo avvio


# Tasto Indietro di Android: chiudo ciò che è aperto, poi il gioco
func go_back() -> void:
	if wordInfo_obj.visible:
		wordInfo_obj.hide()
	elif statsPanel_obj.visible:
		statsPanel_obj.hide()
	elif winAnimation_obj.playing:
		winAnimation_obj.finish()
	elif yesterdayButton_obj.button_pressed:
		yesterdayButton_obj.button_pressed = false
	else:
		if ready_to_play:
			save_game()
		get_tree().quit()


func valid_game_file(file: Dictionary) -> bool:
	return file.has_all(["grid", "words", "passingLinks", "startingLinks", "todaysNum"])


func valid_save_file(file: Dictionary) -> bool:
	return file.has_all(["todaysNum", "wordsFinded"])


func _on_yesterday_button_toggled(toggled_on: bool) -> void:
	var game_to_load = todaysJson
	var save_to_load = todaysSave
	if toggled_on:
		# Carico i dati vecchi
		game_to_load = load_json_file(fileName_old_grid)
		if not valid_game_file(game_to_load):
			show_message("Nessuna partita di ieri")
			yesterdayButton_obj.set_pressed_no_signal(false)
			return
		
		# Sono sicuro di procedere, salvo le stats della partita in corso
		save_game()
		
		save_to_load = load_json_file(fileName_old_results)
		if not valid_save_file(save_to_load) or save_to_load.todaysNum != game_to_load.todaysNum:
			save_to_load = {}
	
	yesterdayButton_obj.rotation = PI if toggled_on else 0.0
	
	toast_obj.close_fixed()
	
	# Cancello Game vecchio e ne istanzio uno nuovo
	game_obj.free()
	game_obj = (yesterday_game_scene if toggled_on else main_game_scene).instantiate()
	game_obj.size_flags_vertical = Control.SIZE_EXPAND_FILL #opzione Expand in Container Sizing
	vbox_obj.add_child(game_obj)
	
	set_shown_game(game_to_load)
	game_obj.yesterday_mode = toggled_on
	connect_game()
	game_obj.load_game(game_to_load)
	game_obj.load_results(save_to_load)
	if toggled_on:
		game_obj.grid_target_scale = 0.5


func load_json_file(fileName: String) -> Dictionary:
	if not FileAccess.file_exists(fileName):
		return {}
	return parse_dictionary(FileAccess.get_file_as_string(fileName))


# Restituisce un Dizionario vuoto se il testo non è un json valido
func parse_dictionary(json_as_text: String) -> Dictionary:
	var json = JSON.new()
	if json.parse(json_as_text) != OK:
		print("json parse error: ", json.get_error_message(), " at line ", json.get_error_line())
		return {}
	return json.data if json.data is Dictionary else {}


func save_dictionary_file(dizionario: Dictionary, file_path: String) -> bool:
	var file = FileAccess.open(file_path, FileAccess.WRITE)
	if not file:
		print("Errore: impossibile aprire il file per la scrittura.")
		return false
	
	file.store_string(JSON.stringify(dizionario))
	file.close()
	return true


func _on_game_game_complete() -> void:
	toast_obj.close_fixed()
	save_game()
	dataSender_obj.schedule(1.0)
	winAnimation_obj.play(game_obj)


func _on_win_animation_finished() -> void:
	open_stats("Complimenti, hai vinto!")


# La scia dell'animazione resta sullo sfondo finché il pannello è aperto
func _on_stats_panel_visibility_changed() -> void:
	if is_node_ready() and not statsPanel_obj.visible:
		winAnimation_obj.close()


func _on_send_data_toggled(toggled_on: bool) -> void:
	dataSender_obj.set_enabled(toggled_on)
	if toggled_on and not game_obj.yesterday_mode:
		save_game() # Rimetto in coda il risultato di oggi


func _on_replay_pressed() -> void:
	statsPanel_obj.hide()
	winAnimation_obj.play(game_obj)


func _on_game_attempt_result(result: Attempt.Result, word: String) -> void:
	match result:
		Attempt.Result.NEW_FIND:
			todaysSave.wordsFinded.append(word)
			save_game()
		Attempt.Result.BONUS:
			todaysSave.bonusFinded.append(word)
			save_game()


func _on_show_word_info(word: String) -> void:
	# Le definizioni sono facoltative, il formato è in server/README.md
	var words_info = shownJson.get("info")
	var info = words_info.get(word) if words_info is Dictionary else null
	var opinion = opinions.get(str(int(shownJson.todaysNum)), {}).get(word, {})
	wordInfo_obj.open(word, info if info is Dictionary else {}, opinion)


func _on_opinion_changed(word: String, opinion: Dictionary) -> void:
	var day = int(shownJson.todaysNum)
	opinions.get_or_add(str(day), {})[word] = opinion
	save_dictionary_file(opinions, fileName_opinions)
	
	var item = {"type": "opinion", "day": day, "word": word}
	item.merge(opinion)
	dataSender_obj.add("opinion:%d:%s" % [day, word], item, opinion_send_delay)


func _on_stats_button_pressed() -> void:
	open_stats("Statistiche")


func open_stats(title: String) -> void:
	if not game_obj.yesterday_mode:
		save_game() # Aggiorno tempo e tentativi
	statsPanel_obj.open(title, History.get_summary(history, int(todaysJson.todaysNum)),
		game_obj.completed and not game_obj.yesterday_mode)


# Copio negli appunti il risultato di oggi
func _on_share_pressed() -> void:
	var streak = History.get_summary(history, int(todaysJson.todaysNum)).streak
	DisplayServer.clipboard_set(History.get_share_text(todaysJson, todaysSave, streak))
	show_message("Risultato copiato negli appunti")


func save_game() -> void:
	todaysSave.stats = game_obj.get_stats()
	save_dictionary_file(todaysSave, fileName_actual_results)
	History.record(history, todaysJson, todaysSave)
	save_dictionary_file(history, fileName_history)
	
	# Invio il risultato solo se il giocatore ha trovato qualcosa
	var result = History.get_result(todaysJson, todaysSave)
	if result.found > 0 or result.bonus > 0:
		result.merge({"type": "result", "day": int(todaysJson.todaysNum), "words": todaysSave.wordsFinded, "bonusWords": todaysSave.bonusFinded})
		dataSender_obj.add("result:%d" % result.day, result, result_send_delay)
