extends HTTPRequest
# Invia al server i risultati e le opinioni dei giocatori, in forma anonima.
# I dati restano in coda su file finché il server non conferma di averli ricevuti.
# Ogni dato ha una chiave: se cambia prima dell'invio, sostituisce il precedente.

const file_name := "user://outbox.save"
const max_pending = 200

var url := ""
var enabled := true #il giocatore può disattivare l'invio
var player := "" #identificativo casuale, non legato alla persona o al dispositivo
var pending: Dictionary = {}
var last_sent: Dictionary = {} #ultimo valore confermato per ogni chiave, evita invii inutili

var sending: Dictionary = {} #dati della richiesta in corso
var following_redirect := false
var timer := Timer.new()


func _ready() -> void:
	timeout = 20.0
	max_redirects = 0 # Li gestisco in _on_request_completed
	request_completed.connect(_on_request_completed)
	timer.one_shot = true
	timer.timeout.connect(send)
	add_child(timer)
	load_file()


# Mette in coda un dato e lo invia entro delay secondi
func add(key: String, item: Dictionary, delay: float) -> void:
	if not enabled:
		return
	if pending.get(key, last_sent.get(key)) != item:
		pending.erase(key) # Lo sposto in fondo alla coda
		pending[key] = item.duplicate(true)
		while pending.size() > max_pending:
			pending.erase(pending.keys()[0])
		save_file()
	schedule(delay)


# Disattivando l'invio elimino anche ciò che è ancora in coda
func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		cancel_request()
		timer.stop()
		sending = {}
		pending = {}
		following_redirect = false
	save_file()


func schedule(delay: float) -> void:
	if not pending.is_empty() and (timer.is_stopped() or timer.time_left > delay):
		timer.start(maxf(delay, 0.01))


func send() -> void:
	if pending.is_empty() or not sending.is_empty() or url.is_empty():
		return
	
	timer.stop()
	var body = JSON.stringify({"player": player, "items": pending.values()})
	# text/plain è il formato che Google Apps Script riceve senza trasformazioni
	if request(url, ["Content-Type: text/plain;charset=utf-8"], HTTPClient.METHOD_POST, body) == OK:
		sending = pending.duplicate(true)


func _on_request_completed(result: int, _code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	# Google fornisce la risposta a un altro indirizzo, da leggere con GET (Godot ripeterebbe la POST)
	if result == RESULT_REDIRECT_LIMIT_REACHED and not following_redirect:
		for header in headers:
			if header.to_lower().begins_with("location:"):
				following_redirect = true
				if request(header.substr(9).strip_edges()) == OK:
					return
	following_redirect = false
	
	var sent = sending
	sending = {}
	
	# Google risponde 200 anche in caso di errore: conta solo la conferma esplicita
	var json = JSON.new()
	var received = result == RESULT_SUCCESS and json.parse(body.get_string_from_utf8()) == OK \
		and json.data is Dictionary and json.data.get("ok") == true
	if not received:
		print("Dati non ricevuti dal server, riproverò più tardi")
		return
	
	for key in sent:
		last_sent[key] = sent[key]
		if pending.get(key) == sent[key]:
			pending.erase(key)
	save_file()
	schedule(5.0) # Ciò che è cambiato durante l'invio


func load_file() -> void:
	var json = JSON.new()
	if FileAccess.file_exists(file_name) and json.parse(FileAccess.get_file_as_string(file_name)) == OK and json.data is Dictionary:
		player = str(json.data.get("player", ""))
		var saved = json.data.get("pending")
		if saved is Dictionary:
			pending = saved
		enabled = json.data.get("enabled") != false
	if player.length() != 32:
		player = Crypto.new().generate_random_bytes(16).hex_encode()
		save_file()


func save_file() -> void:
	var file = FileAccess.open(file_name, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"player": player, "enabled": enabled, "pending": pending}))
