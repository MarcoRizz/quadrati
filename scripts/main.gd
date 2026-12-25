extends CanvasLayer

const http_json_source = "https://script.google.com/macros/s/AKfycby6N9vEbuGpOp5Xn03sroodyP4UGcMLt2qHz2rnV-6AtMLJDodd3TvTnt_gZvTRpic/exec"
const http_timeout = 15.0 #secondi, oltre i quali uso la griglia salvata

const fileName_actual_grid := "user://savejson.save"
const fileName_actual_results := "user://savegame.save"
const fileName_old_grid := "user://lastsavedjson.save"
const fileName_old_results := "user://lastsavedgame.save"
const fileName_history := "user://history.save"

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

var todaysJson: Dictionary = {}
var todaysSave: Dictionary = {}
var history: Dictionary = {} # Vedi History

var ready_to_play = false # Da quando la imposto true salvo la partita alla chiusura dell'app


func _ready() -> void:
	game_obj.hide()
	midText_obj.show()
	yesterdayButton_obj.disabled = true # Finché non ho caricato la partita di oggi
	statsButton_obj.disabled = true
	connect_game()
	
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
	var ip_adress := ""
	if OS.has_feature("windows"):
		if OS.has_environment("COMPUTERNAME"):
			ip_adress = IP.resolve_hostname(OS.get_environment("COMPUTERNAME"), IP.TYPE_IPV4)
	elif OS.has_feature("android"):
		for ip in IP.get_local_addresses():
			# Salta gli indirizzi IP di loopback (localhost)
			if ip != "127.0.0.1":
				ip_adress = ip
	
	return "?userIp=%s&userAgent=%s&userLocale=%s" % [ip_adress.uri_encode(), OS.get_name().uri_encode(), OS.get_locale().uri_encode()]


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
	
	# Carico la schermata
	set_title(todaysJson)
	game_obj.load_game(todaysJson)
	game_obj.load_results(todaysSave)
	game_obj.show()
	midText_obj.hide()
	yesterdayButton_obj.disabled = false
	statsButton_obj.disabled = false
	ready_to_play = true


func load_history() -> void:
	history = load_json_file(fileName_history)
	# Recupero anche l'ultima partita archiviata, può essere precedente allo storico
	var old_json = load_json_file(fileName_old_grid)
	var old_save = load_json_file(fileName_old_results)
	if valid_game_file(old_json) and valid_save_file(old_save) and old_json.todaysNum == old_save.todaysNum:
		History.record(history, old_json, old_save)
	History.record(history, todaysJson, todaysSave)


func connect_game() -> void:
	game_obj.attempt_result.connect(_on_game_attempt_result)
	game_obj.game_complete.connect(_on_game_game_complete)
	game_obj.message.connect(show_message)


func show_message(text: String) -> void:
	toast_obj.show_message(text, game_obj.display_obj.global_position.y - 20) # Sopra la parola, senza coprirla


func set_title(json: Dictionary) -> void:
	title_obj.text = "QUADRATI #%d" % int(json.todaysNum)


func _notification(what: int) -> void:
	# Se ricevi una notifica di chiusura salvo le stats
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if ready_to_play and not game_obj.yesterday_mode:
			save_game()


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
	
	# Cancello Game vecchio e ne istanzio uno nuovo
	game_obj.free()
	game_obj = (yesterday_game_scene if toggled_on else main_game_scene).instantiate()
	game_obj.size_flags_vertical = Control.SIZE_EXPAND_FILL #opzione Expand in Container Sizing
	vbox_obj.add_child(game_obj)
	
	set_title(game_to_load)
	game_obj.yesterday_mode = toggled_on
	game_obj.load_game(game_to_load)
	game_obj.load_results(save_to_load)
	if toggled_on:
		game_obj.grid_target_scale = 0.5
	else:
		connect_game()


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
	winAnimation_obj.play(game_obj)


func _on_win_animation_finished() -> void:
	open_stats("Complimenti, hai vinto!")


# La scia dell'animazione resta sullo sfondo finché il pannello è aperto
func _on_stats_panel_visibility_changed() -> void:
	if is_node_ready() and not statsPanel_obj.visible:
		winAnimation_obj.close()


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
