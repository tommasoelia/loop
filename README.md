# graphify-automation

Automazione giornaliera per aggiornare e unire i grafi di conoscenza graphify del filesystem locale.

---

## A cosa serve

Ogni giorno feriale alle 9:45 (ora italiana), questo sistema:

1. **Aggiorna il grafo Git** — ri-estrae tutti i repository in `/Users/tommasoelia/Git` tramite analisi AST (struttura del codice, import, chiamate tra funzioni). Nessun LLM coinvolto, è veloce e gratuito.
2. **Aggiorna il grafo OneDrive** — rileva file nuovi o modificati in `/Users/tommasoelia/Library/CloudStorage/OneDrive-HitachiGroup/Documents/raw` e usa **Claude Sonnet** per estrarre entità semantiche da documenti, PDF, immagini e fogli Excel.
3. **Unisce i due grafi** — produce `cross-domain-graph.json` con nodi da entrambe le sorgenti, mostrando connessioni tra codice e documentazione di progetto.
4. **Genera la visualizzazione HTML** — `graph.html` navigabile nel browser, aggregata per community.

---

## Come è fatto

```
graphify-automation/
├── graphify-daily-update.sh          # script principale
├── com.tommasoelia.graphify-daily.plist  # LaunchAgent macOS (schedule)
└── README.md                         # questo file
```

### Stack

| Componente | Ruolo |
|---|---|
| `graphify` CLI (`graphifyy` su PyPI) | estrazione AST, merge grafi, export HTML |
| `claude` CLI (Claude Code) | semantic extraction documenti via Sonnet |
| macOS LaunchAgent | scheduling lun–ven 9:45 |

### Flusso dettagliato

```
LaunchAgent (9:45 CEST)
  └─ graphify-daily-update.sh
       ├─ Step 1: graphify update /Git        ← AST puro, no LLM
       ├─ Step 2: claude --print --model claude-sonnet-4-6
       │            └─ /graphify /raw --update  ← semantic via Sonnet
       ├─ Step 3: graphify merge-graphs        ← unisce i due graph.json
       └─ Step 4: graphify export html         ← genera graph.html
```

### Output

| File | Posizione | Contenuto |
|---|---|---|
| `graph.json` | `/Git/graphify-out/` | grafo codice (168k+ nodi) |
| `graph.json` | `/raw/graphify-out/` | grafo documenti 360Flow-Motion |
| `cross-domain-graph.json` | `/raw/graphify-out/` | grafo unificato |
| `graph.html` | `/raw/graphify-out/` | visualizzazione interattiva |
| `graphify-daily.log` | `~/Library/Logs/` | log di ogni run |

---

## Guida di installazione

### Prerequisiti

```bash
# graphify
uv tool install graphifyy

# claude CLI (Claude Code)
# già installato in ~/.local/bin/claude se si usa Claude Code
```

### Prima installazione

```bash
# 1. Clona o copia questa cartella in /Users/tommasoelia/Git/graphify-automation/

# 2. Rendi eseguibile lo script
chmod +x graphify-daily-update.sh

# 3. Copia il plist in LaunchAgents
cp com.tommasoelia.graphify-daily.plist ~/Library/LaunchAgents/

# 4. Carica il LaunchAgent
launchctl load ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist

# 5. Verifica che sia registrato
launchctl list | grep graphify
# output atteso: -  0  com.tommasoelia.graphify-daily
```

### Test manuale

```bash
# Esegui subito (fuori schedule)
launchctl start com.tommasoelia.graphify-daily

# Oppure direttamente
/bin/zsh graphify-daily-update.sh

# Controlla il log
tail -f ~/Library/Logs/graphify-daily.log
```

### Disabilitare / abilitare

```bash
# Disabilita (non gira più alla schedule)
launchctl unload ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist

# Riabilita
launchctl load ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist
```

---

## Manutenzione

### Cambio ora solare / legale

Il plist usa UTC. Aggiorna `Hour` nel plist e ricarica:

| Periodo | UTC | Hour nel plist |
|---|---|---|
| Ora legale CEST (mar–ott) | 07:45 | `7` |
| Ora solare CET (ott–mar) | 08:45 | `8` |

```bash
# dopo aver modificato il plist
launchctl unload ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist
cp com.tommasoelia.graphify-daily.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist
```

### Cambiare modello Claude

Nel file `graphify-daily-update.sh`, riga `MODEL=`:

```bash
MODEL="claude-sonnet-4-6"   # default
MODEL="claude-opus-4-8"     # più potente, più lento
MODEL="claude-haiku-4-5-20251001"  # più veloce, meno dettagliato
```

### Log e debug

```bash
# Log in tempo reale
tail -f ~/Library/Logs/graphify-daily.log

# Controlla ultimo exit code
launchctl list | grep graphify
# colonna 2: exit code dell'ultima run (0 = OK)
```

### Rimozione completa

```bash
launchctl unload ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist
rm ~/Library/LaunchAgents/com.tommasoelia.graphify-daily.plist
rm -rf /Users/tommasoelia/Git/graphify-automation
```
