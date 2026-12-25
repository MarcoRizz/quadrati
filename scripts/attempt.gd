class_name Attempt
# Esito di un tentativo, condiviso da tutti gli script

enum Result {
	NEW_FIND, #nuova parola trovata
	WRONG,    #parola sbagliata
	REPEATED, #parola già trovata in precedenza
	BONUS     #parola bonus
}
