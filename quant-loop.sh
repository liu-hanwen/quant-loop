#!/bin/bash
# Quant Research Loop - Time-driven AI agent loop for quantitative strategy research
# Usage: ./quant-loop.sh --tool kiro --duration 4h [--project /path/to/research]

set -e

TOOL="kiro"
DEADLINE=""
DURATION=""
MAX_ITERATIONS=9999
COOLDOWN=5
PROJECT_DIR=""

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
  -h, --help              Show this help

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
PROMPT_FILE="$SCRIPT_DIR/CLAUDE.md"
RESEARCH_FILE="$PROJECT_DIR/research.json"
PROGRESS_FILE="$PROJECT_DIR/progress.txt"
ARCHIVE_DIR="$PROJECT_DIR/archive"
LAST_BRANCH_FILE="$PROJECT_DIR/.last-branch"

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

# Initialize progress file if missing
if [ ! -f "$PROGRESS_FILE" ]; then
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

echo "============================================="
echo "  Quant Research Loop"
echo "  Tool: $TOOL"
echo "  Project: $PROJECT_DIR"
echo "  Deadline: $DEADLINE_HUMAN"
echo "  Max iterations: $MAX_ITERATIONS"
echo "============================================="

ITERATION=0
while true; do
  NOW_EPOCH=$(date +%s)
  if [[ $NOW_EPOCH -ge $DEADLINE_EPOCH ]]; then
    echo ""
    echo "⏰ Deadline reached."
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

  PROMPT_CONTENT=$(cat "$PROMPT_FILE")

  # All tools run with cwd = PROJECT_DIR so the agent sees research.json, progress.txt, data/, etc.
  if [[ "$TOOL" == "amp" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && echo "$PROMPT_CONTENT" | amp --dangerously-allow-all 2>&1 | tee /dev/stderr) || true
  elif [[ "$TOOL" == "claude" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && claude --dangerously-skip-permissions --print < "$PROMPT_FILE" 2>&1 | tee /dev/stderr) || true
  elif [[ "$TOOL" == "kiro" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && kiro-cli chat --trust-all-tools --no-interactive "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || true
  elif [[ "$TOOL" == "copilot" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && copilot --autopilot --yolo -p "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || true
  elif [[ "$TOOL" == "opencode" ]]; then
    OUTPUT=$(cd "$PROJECT_DIR" && opencode run "$PROMPT_CONTENT" 2>&1 | tee /dev/stderr) || true
  fi

  echo "Iteration $ITERATION complete."

  NOW_EPOCH=$(date +%s)
  if [[ $NOW_EPOCH -lt $DEADLINE_EPOCH ]]; then
    echo "Cooling down ${COOLDOWN}s..."
    sleep "$COOLDOWN"
  fi
done

echo ""
echo "============================================="
echo "  Research loop finished after $ITERATION iterations"
echo "  Generating final report..."
echo "============================================="

if [ -f "$SCRIPT_DIR/generate_report.py" ]; then
  python3 "$SCRIPT_DIR/generate_report.py" --project "$PROJECT_DIR" --final 2>&1 || echo "Warning: Report generation failed."
fi

echo "Done. Check $PROJECT_DIR/progress.txt and $PROJECT_DIR/reports/ for results."
