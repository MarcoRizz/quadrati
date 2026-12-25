class_name History
# Storico delle partite: un Dizionario {numero della griglia: risultato}.
# Le griglie sono giornaliere, quindi numeri consecutivi = giorni consecutivi.

const max_hints = 3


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


# Testo da condividere, senza rivelare le parole
static func get_share_text(num: int, result: Dictionary, streak: int) -> String:
	var found = int(result.found)
	var total = maxi(int(result.total), 1)
	var squares = found * 10 / total
	if found > 0:
		squares = maxi(squares, 1)
	
	var lines = [
		"QUADRATI #%d%s" % [num, " 🏆" if found >= total else ""],
		"%s%s %d%%" % ["🟩".repeat(squares), "⬜".repeat(10 - squares), found * 100 / total],
		"Parole %d/%d, bonus %d" % [found, result.total, result.bonus],
		"Tempo %s, tentativi %d, indizi %d" % [format_time(result.time), result.attempts, result.hints]
	]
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
