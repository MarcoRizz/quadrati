class_name History
# Storico delle partite: un Dizionario {numero della griglia: risultato}.
# Le griglie sono giornaliere, quindi numeri consecutivi = giorni consecutivi.

const max_hints = 3
const squares_per_line = 10 #nel testo condiviso


# Aggiorna lo storico con il risultato di una partita, se è stata trovata almeno una parola
static func record(days: Dictionary, json: Dictionary, save: Dictionary) -> void:
	var result = get_result(json, save)
	if result.found > 0 or result.bonus > 0:
		days[str(int(json.todaysNum))] = result


static func get_result(json: Dictionary, save: Dictionary) -> Dictionary:
	var stats: Dictionary = save.get("stats", {})
	return {
		"found": save.wordsFinded.size(),
		"total": json.words.size(),
		"bonus": save.get("bonusFinded", []).size(),
		"time": int(stats.get("timer", 0)),
		"attempts": int(stats.get("attempts_n", 0)),
		"hints": max_hints - int(stats.get("hints_left", max_hints))
	}


static func get_summary(days: Dictionary, today: int) -> Dictionary:
	var summary = {
		"streak": 0, "best_streak": 0, "played": days.size(),
		"completed": 0, "found_percent": 0, "best_time": 0
	}
	var found = 0
	var total = 0
	var nums = []
	for key in days:
		nums.append(int(key))
		var day = days[key]
		found += int(day.found)
		total += int(day.total)
		if day.found >= day.total:
			summary.completed += 1
			if summary.best_time == 0 or day.time < summary.best_time:
				summary.best_time = int(day.time)
	if total > 0:
		summary.found_percent = found * 100 / total
	
	nums.sort()
	var run = 0
	for i in nums.size():
		run = run + 1 if i > 0 and nums[i] == nums[i - 1] + 1 else 1
		summary.best_streak = maxi(summary.best_streak, run)
	# La serie resta valida se oggi non ho ancora giocato
	if not nums.is_empty() and nums[-1] >= today - 1:
		summary.streak = run
	return summary


# Parole trovate e totali per ogni lunghezza: {4: [trovate, totali], ...}
static func get_groups(json: Dictionary, save: Dictionary) -> Dictionary:
	var groups = {}
	for word in json.words:
		var group = groups.get_or_add(word.length(), [0, 0])
		group[1] += 1
		if save.wordsFinded.has(word):
			group[0] += 1
	return groups


# Testo da condividere, senza rivelare le parole
static func get_share_text(json: Dictionary, save: Dictionary, streak: int) -> String:
	var result = get_result(json, save)
	var groups = get_groups(json, save)
	var lengths = groups.keys()
	lengths.sort()
	
	var lines = ["QUADRATI #%d%s" % [int(json.todaysNum), " 🏆" if result.found >= result.total else ""]]
	for length in lengths:
		var found = groups[length][0]
		var total = groups[length][1]
		lines.append("%d lettere %d/%d" % [length, found, total])
		var squares = "🟩".repeat(found) + "⬜".repeat(total - found)
		for i in range(0, total, squares_per_line):
			lines.append(squares.substr(i, squares_per_line))
	lines.append("Parole %d/%d, bonus %d" % [result.found, result.total, result.bonus])
	lines.append("Tempo %s, tentativi %d, indizi %d" % [format_time(result.time), result.attempts, result.hints])
	if streak > 1:
		lines.append("🔥 %d giorni di fila" % streak)
	return "\n".join(lines)


static func format_time(seconds: float) -> String:
	var total_secs = int(seconds)
	var secs = total_secs % 60
	var mins = total_secs / 60 % 60
	var hours = total_secs / 3600
	if hours == 0:
		return "%02d:%02d" % [mins, secs]
	return "%dh%02d:%02d" % [hours, mins, secs]
