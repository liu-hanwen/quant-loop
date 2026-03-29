#!/bin/bash
# Quant Research Loop - Time-driven AI agent loop for quantitative strategy research
# Usage: ./quant-loop.sh --tool kiro --duration 4h [--project /path/to/research]

set -e

TOOL="kiro"
DEADLINE=""
DURATION=""
MAX_ITERATIONS=9999
COOLDOWN=5
COMPACT_EVERY=10
PROJECT_DIR=""
ITER_TIMEOUT=1800  # 30min max per iteration (safety against hung agent)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<EOF
Usage: ./quant-loop.sh [OPTIONS]

Options:
  --tool TOOL             AI tool: kiro|copilot|opencode|amp|claude (default: kiro)
  --project DIR           Research project directory (default: current directory)
  --deadline DATETIME     Stop at this time (ISO 8601, e.g. "2026-03-29T10:00:00")
  --duration DURATION     Run for this long (e.g. "4h", "30m", "2h30m")
  --max-iterations N      Safety cap on iterations (default: 9999)
  --cooldown N            Seconds between iterations (default: 5)
  --iter-timeout N        Max seconds per iteration, kills hung agent (default: 1800)
  --compact-every N       Run memory compaction every N iterations (default: 10, 0=disable)
  -h, --help              Show this help

Hints:
  Create a hints/ folder in the project directory. Drop .md files there with
  your ideas (e.g. hints/try-atr-breakout.md). The agent reads and digests
  them into research guidance, then renames to consumed-*.md.

Examples:
  ./quant-loop.sh --tool kiro --duration 4h
  ./quant-loop.sh --tool copilot --duration 4h --project ~/research/btc-ma
  ./quant-loop.sh --tool opencode --duration 4h
  ./quant-loop.sh --deadline "2026-03-29T10:00:00"
  ./quant-loop.sh --duration 30m --max-iterations 5
EOF
  exit 0
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --tool)    TOOL="$2"; shift 2 ;;
    --tool=*)  TOOL="${1#*=}"; shift ;;
    --project)   PROJECT_DIR="$2"; shift 2 ;;
    --project=*) PROJECT_DIR="${1#*=}"; shift ;;
    --deadline)   DEADLINE="$2"; shift 2 ;;
    --deadline=*) DEADLINE="${1#*=}"; shift ;;
    --duration)   DURATION="$2"; shift 2 ;;
    --duration=*) DURATION="${1#*=}"; shift ;;
    --max-iterations)   MAX_ITERATIONS="$2"; shift 2 ;;
    --max-iterations=*) MAX_ITERATIONS="${1#*=}"; shift ;;
    --cooldown)   COOLDOWN="$2"; shift 2 ;;
    --cooldown=*) COOLDOWN="${1#*=}"; shift ;;
    --iter-timeout)   ITER_TIMEOUT="$2"; shift 2 ;;
    --iter-timeout=*) ITER_TIMEOUT="${1#*=}"; shift ;;
    --compact-every)   COMPACT_EVERY="$2"; shift 2 ;;
    --compact-every=*) COMPACT_EVERY="${1#*=}"; shift ;;
    -h|--help) usage ;;
    *) echo "Unknown option: $1"; usage ;;
  esac
done

if [[ "$TOOL" != "kiro" && "$TOOL" != "copilot" && "$TOOL" != "opencode" && "$TOOL" != "amp" && "$TOOL" != "claude" ]]; then
  echo "Error: Invalid tool '$TOOL'. Must be 'kiro', 'copilot', 'opencode', 'amp', or 'claude'."
  exit 1
fi

# Resolve project directory: --project > cwd
if [[ -z "$PROJECT_DIR" ]]; then
  PROJECT_DIR="$(pwd)"
fi
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"

# Prompt file lives with the script; state files live in the project
PROMPT_FILE="$SCRIPT_DIR/prompt.md"
COMPACT_PROMPT="$SCRIPT_DIR/compact.md"
RESEARCH_FILE="$PROJECT_DIR/research.json"
PROGRESS_FILE="$PROJECT_DIR/progress.txt"
ARCHIVE_DIR="$PROJECT_DIR/archive"
LAST_BRANCH_FILE="$PROJECT_DIR/.last-branch"
HINTS_DIR="$PROJECT_DIR/hints"

if [ ! -f "$RESEARCH_FILE" ]; then
  echo "Error: $RESEARCH_FILE not found."
  echo "Create one from the example: cp $SCRIPT_DIR/research.json.example $RESEARCH_FILE"
  exit 1
fi

# Resolve deadline
if [[ -n "$DURATION" ]]; then
  SECS=0
  remaining="$DURATION"
  if [[ "$remaining" =~ ([0-9]+)h ]]; then
    SECS=$((SECS + ${BASH_REMATCH[1]} * 3600))
    remaining="${remaining/${BASH_REMATCH[0]}/}"
  fi
  if [[ "$remaining" =~ ([0-9]+)m ]]; then
    SECS=$((SECS + ${BASH_REMATCH[1]} * 60))
  fi
  if [[ $SECS -eq 0 ]]; then
    echo "Error: Cannot parse duration '$DURATION'. Use format like '4h', '30m', '2h30m'."
    exit 1
  fi
  DEADLINE_EPOCH=$(($(date +%s) + SECS))
elif [[ -n "$DEADLINE" ]]; then
  DEADLINE_EPOCH=$(date -d "$DEADLINE" +%s 2>/dev/null) || {
    echo "Error: Cannot parse deadline '$DEADLINE'."
    exit 1
  }
else
  echo "Error: Must specify --deadline or --duration."
  exit 1
fi

DEADLINE_HUMAN=$(date -d "@$DEADLINE_EPOCH" "+%Y-%m-%d %H:%M:%S" 2>/dev/null || date -r "$DEADLINE_EPOCH" "+%Y-%m-%d %H:%M:%S")

# Archive previous run if branch changed
if [ -f "$RESEARCH_FILE" ] && [ -f "$LAST_BRANCH_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$RESEARCH_FILE" 2>/dev/null || echo "")
  LAST_BRANCH=$(cat "$LAST_BRANCH_FILE" 2>/dev/null || echo "")

  if [ -n "$CURRENT_BRANCH" ] && [ -n "$LAST_BRANCH" ] && [ "$CURRENT_BRANCH" != "$LAST_BRANCH" ]; then
    DATE=$(date +%Y-%m-%d)
    FOLDER_NAME=$(echo "$LAST_BRANCH" | sed 's|^research/||')
    ARCHIVE_FOLDER="$ARCHIVE_DIR/$DATE-$FOLDER_NAME"

    echo "Archiving previous run: $LAST_BRANCH"
    mkdir -p "$ARCHIVE_FOLDER"
    [ -f "$RESEARCH_FILE" ] && cp "$RESEARCH_FILE" "$ARCHIVE_FOLDER/"
    [ -f "$PROGRESS_FILE" ] && cp "$PROGRESS_FILE" "$ARCHIVE_FOLDER/"
    echo "   Archived to: $ARCHIVE_FOLDER"

    cat > "$PROGRESS_FILE" << PEOF
# Quant Research Progress Log
Started: $(date)
---

## Research Patterns

## Anti-Patterns

## Metrics History
| Iteration | Phase | Sharpe | MaxDD | Notes |
|-----------|-------|--------|-------|-------|

---
PEOF
  fi
fi

# Track current branch
if [ -f "$RESEARCH_FILE" ]; then
  CURRENT_BRANCH=$(jq -r '.branchName // empty' "$RESEARCH_FILE" 2>/dev/null || echo "")
  [ -n "$CURRENT_BRANCH" ] && echo "$CURRENT_BRANCH" > "$LAST_BRANCH_FILE"
fi

# Initialize progress file if missing or missing structure
PROGRESS_TEMPLATE="# Quant Research Progress Log
Started: $(date)
---

## Research Patterns

## Anti-Patterns

## Metrics History
| Iteration | Phase | Sharpe | MaxDD | Notes |
|-----------|-------|--------|-------|-------|

---"

if [ ! -f "$PROGRESS_FILE" ]; then
  echo "$PROGRESS_TEMPLATE" > "$PROGRESS_FILE"
elif ! grep -q "## Research Patterns" "$PROGRESS_FILE" 2>/dev/null; then
  # progress.txt exists but missing structure — prepend template, keep existing content
  echo "⚠️  progress.txt missing top sections, prepending structure..."
  EXISTING=$(cat "$PROGRESS_FILE")
  echo "$PROGRESS_TEMPLATE" > "$PROGRESS_FILE"
  echo "" >> "$PROGRESS_FILE"
  echo "$EXISTING" >> "$PROGRESS_FILE"
fi

echo "============================================="
echo "  Quant Research Loop"
echo "  Tool: $TOOL"
echo "  Project: $PROJECT_DIR"
echo "  Deadline: $DEADLINE_HUMAN"
echo "  Max iterations: $MAX_ITERATIONS"
echo "  Iter timeout: ${ITER_TIMEOUT}s"
echo "  Compact every: ${COMPACT_EVERY} iterations"
echo "============================================="
echo "  💡 Drop ideas into $PROJECT_DIR/hints/ while the loop runs"
echo "============================================="

ITERATION=0
LAST_GOOD_COMMIT=""

record_good_commit() {
  LAST_GOOD_COMMIT=$(cd "$PROJECT_DIR" && git rev-parse HEAD 2>/dev/null || echo "")
  if [ -n "$LAST_GOOD_COMMIT" ]; then
    (cd "$PROJECT_DIR" && git tag -f "last-good-iter" HEAD 2>/dev/null) || true
  fi
}

rollback_if_dirty() {
  if [ -z "$LAST_GOOD_COMMIT" ]; then return; fi
  cd "$PROJECT_DIR"
  if ! git diff --quiet HEAD 2>/dev/null || ! git diff --cached --quiet HEAD 2>/dev/null; then
    echo "⚠️  Iteration left uncommitted changes. Rolling back to last good state..."
    git checkout -- . 2>/dev/null || true
    git clean -fd 2>/dev/null || true
    echo "   Rolled back to commit: $(git log --oneline -1)"
  fi
}

record_good_commit

while true; do
  NOW_EPOCH=$(date +%s)

  # Deadline check: only BEFORE starting a new iteration
  # A running iteration always finishes (capped by iter-timeout)
  if [[ $NOW_EPOCH -ge $DEADLINE_EPOCH ]]; then
    echo ""
    echo "⏰ Deadline reached. No new iterations will start."
    break
  fi

  ITERATION=$((ITERATION + 1))
  if [[ $ITERATION -gt $MAX_ITERATIONS ]]; then
    echo ""
    echo "🛑 Max iterations ($MAX_ITERATIONS) reached."
    break
  fi

  REMAINING=$(( (DEADLINE_EPOCH - NOW_EPOCH) / 60 ))
  echo ""
  echo "==============================================================="
  echo "  Iteration $ITERATION ($TOOL) — ${REMAINING}min remaining"
  echo "==============================================================="

  # --- Hints detection ---
  HINT_NOTICE=""
  if [ -d "$HINTS_DIR" ]; then
    PENDING=$(find "$HINTS_DIR" -maxdepth 1 -name '*.md' ! -name 'consumed-*' 2>/dev/null | head -20)
    if [ -n "$PENDING" ]; then
      COUNT=$(echo "$PENDING" | wc -l)
      echo "  📌 Found $COUNT pending hint(s) in hints/"
      HINT_NOTICE="

## Pending User Hints

There are new hint files in the hints/ directory. Before deciding what to do:
1. Read each pending .md file in hints/ (skip files starting with 'consumed-')
2. Digest the ideas into concrete research directions
3. Record your interpretation in progress.txt under a new section: ## User Hint Digest
4. Rename each processed file: hints/foo.md → hints/consumed-foo.md
5. Factor the digested guidance into your decision for this iteration"
    fi
  fi

  PROMPT_CONTENT="$(cat "$PROMPT_FILE")${HINT_NOTICE}"

  # --- Run agent with timeout ---
  ITER_EXIT=0
  if [[ "$TOOL" == "amp" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && timeout "$ITER_TIMEOUT" bash -c 'echo "$1" | amp --dangerously-allow-all 2>&1' _ "$PROMPT_CONTENT" | tee /dev/stderr) || ITER_EXIT=$?
  elif [[ "$TOOL" == "claude" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && timeout "$ITER_TIMEOUT" claude --dangerously-skip-permissions --print <<< "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || ITER_EXIT=$?
  elif [[ "$TOOL" == "kiro" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && timeout "$ITER_TIMEOUT" kiro-cli chat --trust-all-tools --no-interactive "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || ITER_EXIT=$?
  elif [[ "$TOOL" == "copilot" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && timeout "$ITER_TIMEOUT" copilot --autopilot --yolo -p "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || ITER_EXIT=$?
  elif [[ "$TOOL" == "opencode" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && timeout "$ITER_TIMEOUT" opencode run "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || ITER_EXIT=$?
  fi

  if [[ $ITER_EXIT -eq 124 ]]; then
    echo ""
    echo "⚠️  Iteration $ITERATION timed out after ${ITER_TIMEOUT}s. Rolling back..."
    rollback_if_dirty
  elif [[ $ITER_EXIT -ne 0 ]]; then
    echo ""
    echo "⚠️  Iteration $ITERATION exited with code $ITER_EXIT. Checking state..."
    rollback_if_dirty
  else
    echo "Iteration $ITERATION complete."
    record_good_commit
  fi

  # --- Compaction check ---
  if [[ $COMPACT_EVERY -gt 0 && $((ITERATION % COMPACT_EVERY)) -eq 0 ]]; then
    NOW_EPOCH=$(date +%s)
    if [[ $NOW_EPOCH -lt $DEADLINE_EPOCH ]]; then
      echo ""
      echo "🗜️  Compacting progress.txt (every ${COMPACT_EVERY} iterations)..."
      COMPACT_CONTENT="$(cat "$COMPACT_PROMPT")"
      COMPACT_EXIT=0
      if [[ "$TOOL" == "amp" ]]; then
        (cd "$PROJECT_DIR" && timeout 300 bash -c 'echo "$1" | amp --dangerously-allow-all 2>&1' _ "$COMPACT_CONTENT" | tee /dev/stderr) || COMPACT_EXIT=$?
      elif [[ "$TOOL" == "claude" ]]; then
        (cd "$PROJECT_DIR" && timeout 300 claude --dangerously-skip-permissions --print <<< "$COMPACT_CONTENT" 2>&1 | tee /dev/stderr) || COMPACT_EXIT=$?
      elif [[ "$TOOL" == "kiro" ]]; then
        (cd "$PROJECT_DIR" && timeout 300 kiro-cli chat --trust-all-tools --no-interactive "$COMPACT_CONTENT" 2>&1 | tee /dev/stderr) || COMPACT_EXIT=$?
      elif [[ "$TOOL" == "copilot" ]]; then
        (cd "$PROJECT_DIR" && timeout 300 copilot --autopilot --yolo -p "$COMPACT_CONTENT" 2>&1 | tee /dev/stderr) || COMPACT_EXIT=$?
      elif [[ "$TOOL" == "opencode" ]]; then
        (cd "$PROJECT_DIR" && timeout 300 opencode run "$COMPACT_CONTENT" 2>&1 | tee /dev/stderr) || COMPACT_EXIT=$?
      fi
      if [[ $COMPACT_EXIT -ne 0 ]]; then
        echo "⚠️  Compaction failed (exit $COMPACT_EXIT), continuing anyway."
      else
        echo "✅ Compaction done."
      fi
    fi
  fi

  NOW_EPOCH=$(date +%s)
  if [[ $NOW_EPOCH -lt $DEADLINE_EPOCH ]]; then
    echo "Cooling down ${COOLDOWN}s..."
    sleep "$COOLDOWN"
  fi
done

# Final safety: clean up any dirty state
rollback_if_dirty

echo ""
echo "============================================="
echo "  Research loop finished after $ITERATION iterations"
echo "  Generating final report..."
echo "============================================="

if [ -f "$SCRIPT_DIR/generate_report.py" ]; then
  python3 "$SCRIPT_DIR/generate_report.py" --project "$PROJECT_DIR" --final 2>&1 || echo "Warning: Report generation failed."
fi

echo "Done. Check $PROJECT_DIR/progress.txt and $PROJECT_DIR/reports/ for results."
if [ -n "$LAST_GOOD_COMMIT" ]; then
  echo "Last verified good commit: $LAST_GOOD_COMMIT"
fi
