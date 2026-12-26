# Dati scambiati con il server

## Definizioni delle parole (dal server al gioco)

Nel JSON della partita si può aggiungere il campo facoltativo `info`, con una voce per parola, scritta come in `words` e `bonus`.

```json
"info": {
  "CRUNE": {
    "voci": [{
      "lemma": "cruna",
      "definizioni": ["foro dell'ago in cui passa il filo"],
      "fonte": "Wikizionario",
      "url": "https://it.wiktionary.org/wiki/cruna",
      "licenza": "CC BY-SA 4.0"
    }]
  },
  "ULNE": { "lemmi": ["ulna"] }
}
```

- `voci`: le definizioni, raggruppate per lemma. Il lemma compare solo se è diverso dalla parola.
- `fonte`, `url` e `licenza`: compaiono in fondo al testo, con i link alla pagina e alla licenza Creative Commons.
- `lemmi`: per le parole di cui si conosce solo il lemma. Il gioco scrive "Forma di ulna" e la ricerca sul web usa il lemma.
- Le parole senza informazioni si possono omettere: resta solo la ricerca sul web.

## Risultati e opinioni (dal gioco al server)

Il gioco li invia con una richiesta POST allo stesso indirizzo da cui scarica la partita.
Finché il server non risponde `{"ok": true}` i dati restano in coda sul dispositivo e vengono ritentati.
Il giocatore può disattivare l'invio dal pannello statistiche: in quel caso si svuota anche la coda.

### Installazione

1. Apri il progetto Apps Script che fornisce la partita e aggiungi un file con il contenuto di `raccolta_dati.gs`.
   Se il progetto contiene già una funzione `doPost`, le due vanno unite.
2. Scrivi in `ID_FOGLIO_DATI` l'ID del foglio che deve raccogliere i dati. Meglio un foglio separato da quello delle partite.
3. **Esegui il deployment > Gestisci deployment > Modifica > Versione: Nuova versione > Esegui il deployment.**
   Va modificato il deployment esistente: crearne uno nuovo cambia l'indirizzo.
4. Autorizza l'accesso ai fogli se Google lo chiede.

### Cosa viene inviato

- **Risultato:** numero della partita, parole trovate e totali, bonus, tempo, tentativi, indizi usati ed elenco delle parole trovate.
- **Opinione:** numero della partita, parola, voto (1, -1, oppure 0 se tolto) e segnalazione.
- **Giocatore:** un codice casuale creato alla prima apertura, che serve a non contare due volte la stessa persona.
  Non contiene nome, email o dati del dispositivo, e cambia se il gioco viene reinstallato.
