#!/bin/zsh
# Daily graphify update — Git (AST) + OneDrive raw (Sonnet semantic) → cross-domain merge
# Schedule: weekdays at 9:45 Europe/Rome via LaunchAgent
# Source: /Users/tommasoelia/Git/loop/

set -euo pipefail

# TZ-aware guard — plist fires both 07:45 and 08:45 UTC,
# only one is 9:45 Europe/Rome depending on DST. Skip wrong one.
hour=$(date '+%-H')
min=$(date '+%-M')
if [[ "$hour" -ne 9 ]] || [[ "$min" -lt 40 ]]; then
    echo "TZ guard: skipping — local time $(date '+%H:%M') not ~09:45"
    exit 0
fi

export PATH="/Users/tommasoelia/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"

GRAPHIFY="/Users/tommasoelia/.local/bin/graphify"
CLAUDE="/Users/tommasoelia/.local/bin/claude"
GIT_DIR="/Users/tommasoelia/Git"
RAW_DIR="/Users/tommasoelia/Library/CloudStorage/OneDrive-HitachiGroup/Documents/raw"
LOG="/Users/tommasoelia/Library/Logs/graphify-daily.log"
MERGED_OUT="${RAW_DIR}/graphify-out/cross-domain-graph.json"
MERGED_HTML="${RAW_DIR}/graphify-out/graph.html"
MODEL="claude-sonnet-4-6"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"; }

log "=== graphify daily update start (model: $MODEL) ==="

# ── 1. Git: AST-only update (code, no LLM) ─────────────────────────────────
log "Step 1/4 — Git AST update: $GIT_DIR"
cd "$GIT_DIR"
$GRAPHIFY update . \
  && log "Git graph updated (AST)" \
  || log "WARNING: Git AST update failed (continuing)"

# ── 2. OneDrive raw: full incremental update via Claude (semantic + AST) ────
# Uses graphify --update skill through Claude Code non-interactive mode.
# Detects changed docs/images/papers and re-extracts with Sonnet subagents.
log "Step 2/4 — OneDrive semantic update via $MODEL: $RAW_DIR"
cd "$RAW_DIR"
$CLAUDE \
  --print \
  --model "$MODEL" \
  --dangerously-skip-permissions \
  -p "Run an incremental graphify update on the directory: ${RAW_DIR}
Use the graphify skill (/graphify ${RAW_DIR} --update).
Steps:
1. Detect new/changed files since last run using graphify --update
2. Re-extract only changed files (AST for code, semantic via Sonnet for docs/images/papers)
3. Rebuild and save graph.json
4. Do NOT regenerate HTML (we merge first in the next step)
Working directory is already ${RAW_DIR}. The graphify-out/ folder is at ${RAW_DIR}/graphify-out/.
Be concise — this runs unattended." \
  >> "$LOG" 2>&1 \
  && log "OneDrive semantic update complete" \
  || log "WARNING: OneDrive semantic update failed (continuing)"

# ── 3. Merge Git + OneDrive graphs ──────────────────────────────────────────
log "Step 3/4 — Merging graphs -> $MERGED_OUT"
$GRAPHIFY merge-graphs \
  "${GIT_DIR}/graphify-out/graph.json" \
  "${RAW_DIR}/graphify-out/graph.json" \
  --out "$MERGED_OUT" \
  && log "Merge complete" \
  || { log "ERROR: merge failed"; exit 1; }

# ── 4. Regenerate HTML visualization ────────────────────────────────────────
log "Step 4/4 — Generating HTML visualization"
cd "$RAW_DIR"
GRAPHIFY_VIZ_NODE_LIMIT=200000 $GRAPHIFY export html \
  --graph "$MERGED_OUT" \
  && log "HTML written: $MERGED_HTML" \
  || log "WARNING: HTML generation failed"

log "=== graphify daily update complete ==="
