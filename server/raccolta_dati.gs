/**
 * Riceve dal gioco i risultati e le opinioni dei giocatori e li scrive in due fogli,
 * "Risultati" e "Opinioni", creati da soli al primo invio.
 * Ogni giocatore ha una riga per partita (e per parola votata), aggiornata se il dato cambia.
 * Istruzioni in README.md
 */

// ID del foglio di calcolo su cui scrivere, è nel suo indirizzo: docs.google.com/spreadsheets/d/<ID>/edit
// Si può lasciare vuoto se lo script è stato creato dal menu Estensioni del foglio stesso.
const ID_FOGLIO_DATI = '';

const MAX_DATI = 200;
const MAX_CARATTERI = 200000;

const TABELLE = {
  result: {
    foglio: 'Risultati',
    colonne: ['Chiave', 'Aggiornato', 'Partita', 'Giocatore', 'Trovate', 'Totali', 'Bonus', 'Secondi', 'Tentativi', 'Indizi', 'Parole trovate', 'Parole bonus'],
    chiave: (giocatore, d) => giocatore + '|' + d.day,
    riga: (giocatore, d) => [d.day, giocatore, numero(d.found), numero(d.total), numero(d.bonus), numero(d.time),
      numero(d.attempts), numero(d.hints), parole(d.words), parole(d.bonusWords)],
  },
  opinion: {
    foglio: 'Opinioni',
    colonne: ['Chiave', 'Aggiornato', 'Partita', 'Giocatore', 'Parola', 'Voto', 'Segnalata'],
    chiave: (giocatore, d) => giocatore + '|' + d.day + '|' + parola(d.word),
    riga: (giocatore, d) => [d.day, giocatore, parola(d.word), Math.sign(Number(d.vote) || 0), d.flag === true ? 1 : 0],
  },
};

function doPost(e) {
  const blocco = LockService.getScriptLock();
  try {
    const testo = e.postData.contents;
    if (testo.length > MAX_CARATTERI) throw new Error('Troppi dati');
    const dati = JSON.parse(testo);
    if (!/^[0-9a-f]{32}$/.test(dati.player) || !Array.isArray(dati.items) || dati.items.length > MAX_DATI) {
      throw new Error('Formato non valido');
    }

    blocco.waitLock(15000); // Un solo giocatore alla volta scrive sul foglio
    for (const tipo of Object.keys(TABELLE)) {
      // Un dato non valido viene scartato, senza bloccare gli altri
      const validi = dati.items.filter(d => d && d.type === tipo && Number.isInteger(d.day) && d.day > 0 &&
        (tipo !== 'opinion' || parola(d.word)));
      if (validi.length) scrivi(TABELLE[tipo], dati.player, validi);
    }
    SpreadsheetApp.flush();
    return rispondi({ ok: true });
  } catch (errore) {
    console.error(errore);
    return rispondi({ ok: false });
  } finally {
    blocco.releaseLock();
  }
}

// Aggiorna le righe già presenti e aggiunge in fondo le nuove
function scrivi(tabella, giocatore, elementi) {
  const documento = ID_FOGLIO_DATI ? SpreadsheetApp.openById(ID_FOGLIO_DATI) : SpreadsheetApp.getActiveSpreadsheet();
  let foglio = documento.getSheetByName(tabella.foglio);
  if (!foglio) {
    foglio = documento.insertSheet(tabella.foglio);
    foglio.appendRow(tabella.colonne);
    foglio.setFrozenRows(1);
  }

  const righe = new Map();
  if (foglio.getLastRow() > 1) {
    foglio.getRange(2, 1, foglio.getLastRow() - 1, 1).getValues().forEach((r, i) => righe.set(r[0], i + 2));
  }

  const nuove = new Map();
  for (const d of elementi) {
    const chiave = tabella.chiave(giocatore, d);
    const valori = [chiave, new Date()].concat(tabella.riga(giocatore, d));
    if (righe.has(chiave)) {
      foglio.getRange(righe.get(chiave), 1, 1, valori.length).setValues([valori]);
    } else {
      nuove.set(chiave, valori);
    }
  }
  if (nuove.size) {
    foglio.getRange(foglio.getLastRow() + 1, 1, nuove.size, tabella.colonne.length).setValues([...nuove.values()]);
  }
}

function numero(valore) {
  return Math.max(0, Math.floor(Number(valore) || 0));
}

// Solo lettere maiuscole: così nessuno può scrivere formule nel foglio
function parola(valore) {
  return typeof valore === 'string' && /^[A-ZÀ-Ù]{1,16}$/.test(valore) ? valore : '';
}

function parole(elenco) {
  return Array.isArray(elenco) ? elenco.slice(0, 500).map(parola).filter(Boolean).join(' ') : '';
}

function rispondi(contenuto) {
  return ContentService.createTextOutput(JSON.stringify(contenuto)).setMimeType(ContentService.MimeType.JSON);
}
