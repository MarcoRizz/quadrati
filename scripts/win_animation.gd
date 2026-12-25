extends Control
# Animazione di fine partita, ispirata al solitario di Windows XP.
# I percorsi delle parole compaiono in sequenza sulla griglia, poi saltano via rimbalzando
# e lasciano una scia. Alla fine saltano via anche le tessere, con una pioggia di coriandoli.

signal finished()

const step_time = 1.0 / 120 #passo della simulazione
const steps_per_stamp = 4 #ogni quanti passi lascio un'impronta nella scia
const first_interval = 0.6 #secondi tra le prime parole
const last_interval = 0.15 #secondi tra le parole a regime
const slow_words = 12 #parole dopo le quali sono a regime
const hold_time = 0.12 #secondi in cui il percorso completo resta fermo
const tiles_delay = 0.7
const tile_interval = 0.16
const bounce_factor = 0.8
const skip_delay = 0.4 #per non saltare l'animazione con un tocco involontario
const skip_hint_time = 3.0

const outline_color = Color(0.1, 0.12, 0.18)
const path_radius = 27.0
const path_width = 24.0
const outline_width = 2.5
const letter_size = 32

const tile_texture = preload("res://assets/tile.png")

var trail_viewport := SubViewport.new() #non viene mai ripulito, quindi conserva la scia
var trail_layer := Node2D.new()
var trail_texture := TextureRect.new()
var overlay := Control.new() #ciò che si muove, ridisegnato ad ogni frame

var game: Control
var playing := false
var time := 0.0
var step_left := 0.0
var step_count := 0
var next_time := 0.0
var hue := 0.0

var words: Array = [] #parole ancora da mostrare
var words_shown := 0
var last_word := ""
var last_color := Color.WHITE
var traces: Array[Dictionary] = [] #percorsi che si stanno disegnando sulla griglia
var pile: Array[Dictionary] = [] #tessere in attesa di saltare
var pile_ready := false
var bodies: Array[Dictionary] = [] #percorsi e tessere in volo
var stamps: Array[Dictionary] = [] #impronte da aggiungere alla scia in questo frame
var sparks: Array[Dictionary] = []


func _ready() -> void:
	hide()
	set_process(false)
	
	trail_viewport.transparent_bg = true
	trail_viewport.disable_3d = true
	trail_viewport.size_2d_override_stretch = true
	trail_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	trail_viewport.add_child(trail_layer)
	add_child(trail_viewport)
	
	trail_texture.texture = trail_viewport.get_texture()
	trail_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for layer in [trail_texture, overlay]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	trail_layer.draw.connect(_draw_trail)
	overlay.draw.connect(_draw_overlay)
	resized.connect(update_trail_size)


# La scia ha la risoluzione reale dello schermo
func update_trail_size() -> void:
	var pixels = Vector2i((size * get_viewport().get_final_transform().get_scale()).ceil())
	trail_viewport.size = pixels.max(Vector2i(2, 2))
	trail_viewport.size_2d_override = Vector2i(size).max(Vector2i(2, 2))


# new_game: la partita completata, le parole compaiono nell'ordine in cui sono state trovate
func play(new_game: Control) -> void:
	game = new_game
	words = Array(game.words_finded)
	words_shown = 0
	last_word = ""
	time = 0.0
	step_left = 0.0
	next_time = 0.3
	pile_ready = false
	hue = randf()
	for list in [traces, pile, bodies, stamps, sparks]:
		list.clear()
	
	update_trail_size()
	trail_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	trail_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	playing = true
	show()
	set_process(true)


# Termina l'animazione, la scia resta visibile fino a close()
func finish() -> void:
	if not playing:
		return
	playing = false
	last_word = ""
	for list in [traces, pile, bodies, stamps]:
		list.clear()
	trail_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	game.grid_gridCont_obj.modulate.a = 1.0
	launch_confetti()
	finished.emit()


func close() -> void:
	finish()
	sparks.clear()
	set_process(false)
	hide()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and time > skip_delay:
		finish()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	time += delta
	
	if playing:
		stamps.clear()
		update_words()
		update_traces()
		update_tiles()
		step_left += delta
		while step_left >= step_time:
			step_left -= step_time
			step_count += 1
			move_bodies()
		trail_layer.queue_redraw()
		if pile_ready and pile.is_empty() and bodies.is_empty():
			finish()
	elif sparks.is_empty():
		set_process(false) # Non resta nulla da muovere
	
	update_sparks(delta)
	overlay.queue_redraw()


# ---- Sequenza ----

func update_words() -> void:
	if words.is_empty() or time < next_time:
		return
	
	var word: String = words.pop_front()
	var interval = lerpf(first_interval, last_interval, minf(float(words_shown) / slow_words, 1.0))
	words_shown += 1
	next_time = time + (interval if not words.is_empty() else tiles_delay)
	
	var body = {"letters": word, "points": PackedVector2Array(), "color": random_color(), "is_tile": false}
	for coord in game.find_path_from_json(word):
		var tile = game.grid_obj.tiles[coord.x][coord.y]
		body.points.append(get_tile_center(tile))
		body.scale = tile.get_global_transform().get_scale().x
	if body.points.is_empty():
		return
	
	last_word = word
	last_color = body.color
	traces.append({"body": body, "start": time, "duration": clampf(interval, 0.25, 0.5)})


# Disegno progressivamente i percorsi, una volta completi li lancio
func update_traces() -> void:
	for trace in traces.duplicate():
		if time > trace.start + trace.duration + hold_time:
			traces.erase(trace)
			launch(trace.body, 1.0)


func update_tiles() -> void:
	if not words.is_empty() or not traces.is_empty() or time < next_time:
		return
	
	if not pile_ready:
		# Le tessere della griglia lasciano il posto a quelle dell'animazione
		pile_ready = true
		last_word = ""
		next_time = time + tiles_delay
		for column in game.grid_obj.tiles:
			for tile in column:
				pile.append({
					"letters": tile.get_letter(), "points": PackedVector2Array([get_tile_center(tile)]),
					"scale": tile.get_global_transform().get_scale().x, "color": random_color(), "is_tile": true, "start": time
				})
		pile.shuffle()
		game.grid_gridCont_obj.modulate.a = 0.0
	elif not pile.is_empty():
		next_time = time + tile_interval
		launch(pile.pop_back(), 1.3)


# Tinte casuali, ma sempre ben distinte dalla precedente
func random_color() -> Color:
	hue = fposmod(hue + randf_range(0.2, 0.8), 1.0)
	return Color.from_hsv(hue, randf_range(0.45, 0.75), 1.0)


func get_tile_center(tile: Control) -> Vector2:
	return tile.get_global_transform() * (tile.size / 2)


# ---- Movimento ----

func launch(body: Dictionary, strength: float) -> void:
	# Le velocità sono proporzionate allo schermo
	var direction = 1 if randf() < 0.5 else -1
	body.velocity = Vector2(direction * randf_range(0.3, 0.75) * size.x, -randf_range(0.25, 0.9) * size.y * strength)
	body.position = Vector2.ZERO
	
	var half = get_half_size(body)
	var bounds = Rect2(body.points[0], Vector2.ZERO)
	for point in body.points:
		bounds = bounds.expand(point)
	body.bounds = bounds.grow(half)
	bodies.append(body)
	
	for point in body.points:
		add_sparks(point, body.color, 3, 0.25)


func get_half_size(body: Dictionary) -> float:
	return (40.0 if body.is_tile else path_radius + outline_width) * body.scale


func move_bodies() -> void:
	var gravity = size.y * 1.9
	for body in bodies.duplicate():
		body.velocity.y += gravity * step_time
		body.position += body.velocity * step_time
		
		var overflow = body.bounds.end.y + body.position.y - size.y
		if overflow > 0 and body.velocity.y > 0:
			body.position.y -= overflow
			body.velocity.y *= -bounce_factor
			if body.velocity.y < -size.y * 0.15:
				add_sparks(Vector2(body.bounds.get_center().x + body.position.x, size.y - 4), body.color, 8, 0.45)
		
		if step_count % steps_per_stamp == 0:
			var stamp = body.duplicate()
			stamps.append(stamp)
		
		if body.bounds.position.x + body.position.x > size.x or body.bounds.end.x + body.position.x < 0:
			bodies.erase(body)


# strength: velocità massima in altezze dello schermo al secondo
func add_sparks(from: Vector2, color: Color, amount: int, strength: float) -> void:
	for i in amount:
		var velocity = Vector2.from_angle(randf_range(-PI, 0)) * randf_range(0.3, 1.0) * strength * size.y
		sparks.append({
			"position": from, "velocity": velocity, "color": color.lightened(0.3), "life": 0.0,
			"duration": randf_range(0.4, 0.8), "side": randf_range(3, 6), "angle": randf() * TAU, "spin": randf_range(-12, 12), "gravity": 1.0
		})


# Due getti di coriandoli dagli angoli in basso
func launch_confetti() -> void:
	for i in 140:
		var from_left = i % 2 == 0
		var velocity = Vector2(randf_range(0.05, 0.9) * size.x * (1 if from_left else -1), -randf_range(0.7, 1.7) * size.y)
		sparks.append({
			"position": Vector2(0.0 if from_left else size.x, size.y), "velocity": velocity, "color": random_color(), "life": 0.0,
			"duration": randf_range(2.0, 3.5), "side": randf_range(6, 11), "angle": randf() * TAU, "spin": randf_range(-9, 9), "gravity": 0.6
		})


func update_sparks(delta: float) -> void:
	for spark in sparks:
		spark.life += delta
		spark.velocity.y += size.y * 1.9 * spark.gravity * delta
		spark.velocity *= 1.0 - minf(1.2 * delta, 1.0) # Attrito dell'aria
		spark.position += spark.velocity * delta
		spark.angle += spark.spin * delta
	sparks = sparks.filter(func(spark): return spark.life < spark.duration)


# ---- Disegno ----

func _draw_trail() -> void:
	for stamp in stamps:
		draw_body(trail_layer, stamp, stamp.position)


func _draw_overlay() -> void:
	for body in bodies:
		draw_body(overlay, body, body.position)
	
	for tile in pile:
		# Piccolo salto di scala alla comparsa
		var progress = minf((time - tile.start) / 0.35, 1.0)
		draw_body(overlay, tile, Vector2.ZERO, 1.0 + 0.2 * sin(progress * PI))
	
	for trace in traces:
		var progress = clampf((time - trace.start) / trace.duration, 0.0, 1.0)
		draw_partial_path(trace.body, progress)
	
	for spark in sparks:
		overlay.draw_set_transform(spark.position, spark.angle)
		var color: Color = spark.color
		color.a = minf((spark.duration - spark.life) / 0.3, 1.0)
		overlay.draw_rect(Rect2(-spark.side / 2, -spark.side / 3, spark.side, spark.side / 1.5), color)
	overlay.draw_set_transform(Vector2.ZERO)
	
	if last_word != "":
		var display: Control = game.display_obj
		draw_text(overlay, display.get_global_rect().get_center(), last_word, 38, last_color, 12)
	
	if playing and time < skip_hint_time:
		var alpha = minf(skip_hint_time - time, 1.0)
		# Al posto di tempo e tentativi
		var area: Rect2 = game.stats_obj.get_global_rect()
		overlay.draw_rect(area, Color(outline_color, alpha))
		draw_text(overlay, area.get_center(), "Tocca per saltare", 16, Color(1, 1, 1, alpha))


# progress: da 0 (solo la prima lettera) a 1 (tutta la parola)
func draw_partial_path(body: Dictionary, progress: float) -> void:
	var reached = progress * (body.points.size() - 1)
	var letters_n = int(reached) + 1
	var points: PackedVector2Array = body.points.slice(0, letters_n)
	if letters_n < body.points.size():
		points.append(points[-1].lerp(body.points[letters_n], reached - int(reached)))
	draw_path(overlay, points, body.letters.left(letters_n), body.color, body.scale)


func draw_body(canvas: CanvasItem, body: Dictionary, offset: Vector2, zoom := 1.0) -> void:
	if body.is_tile:
		var half = Vector2.ONE * get_half_size(body) * zoom
		var rect = Rect2(body.points[0] + offset - half, half * 2)
		canvas.draw_rect(rect.grow(1.5 * body.scale), outline_color)
		canvas.draw_texture_rect(tile_texture, rect, false, body.color)
		draw_text(canvas, body.points[0] + offset, body.letters, int(letter_size * 1.12 * body.scale * zoom), outline_color)
	else:
		draw_path(canvas, Transform2D(0, offset) * body.points, body.letters, body.color, body.scale)


func draw_path(canvas: CanvasItem, points: PackedVector2Array, letters: String, color: Color, path_scale: float) -> void:
	# Prima il contorno, poi il riempimento
	for border in [outline_width * path_scale, 0.0]:
		var fill = outline_color if border > 0 else color
		# Un segmento alla volta: draw_polyline crea delle punte negli angoli stretti
		for i in range(1, points.size()):
			canvas.draw_line(points[i - 1], points[i], fill, path_width * path_scale + border * 2)
		for i in points.size():
			# L'ultimo punto può non avere ancora raggiunto la sua lettera
			var radius = path_radius if i < letters.length() else path_width / 2
			canvas.draw_circle(points[i], radius * path_scale + border, fill, true, -1.0, true)
	for i in letters.length():
		draw_text(canvas, points[i], letters[i], int(letter_size * path_scale), outline_color)


func draw_text(canvas: CanvasItem, center: Vector2, text: String, font_size: int, color: Color, outline := 0) -> void:
	var font = get_theme_default_font()
	var width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var baseline = center + Vector2(-width / 2, (font.get_ascent(font_size) - font.get_descent(font_size)) / 2)
	if outline > 0:
		canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, Color(outline_color, color.a))
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
