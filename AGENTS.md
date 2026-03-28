# Quant Research Loop — Agent Instructions

## Overview

Autonomous AI agent loop for CTA timing strategy research. Each iteration is a fresh AI instance (Amp or Claude Code) that advances the research by one step. Memory persists via git history, `progress.txt`, and `research.json`.

## Commands

```bash
# Run research loop with Claude Code
./quant-loop.sh --tool claude --duration 4h

# Run with deadline
./quant-loop.sh --tool claude --deadline "2026-03-29T10:00:00"

# Generate report manually
python3 generate_report.py
python3 generate_report.py --final
```

## Key Files

| File | Purpose |
|------|---------|
| `quant-loop.sh` | Time-driven bash loop spawning fresh AI instances |
| `prompt.md` | Prompt template for Amp |
| `CLAUDE.md` | Prompt template for Claude Code |
| `research.json` | Research state: hypothesis, targets, phase, best metrics |
| `research.json.example` | Example research config |
| `progress.txt` | Append-only log with Patterns, Anti-Patterns, Metrics History |
| `progress.txt.template` | Template for new progress files |
| `validate.py` | Validation framework — checks improvement + overfitting |
| `validate_example.py` | Example validation implementation |
| `generate_report.py` | HTML report generator |
| `skills/hypothesis/` | Skill: generate strategy hypothesis |
| `skills/research/` | Skill: convert hypothesis → research.json |

## Patterns

- Each iteration: read state → decide action → execute → validate → commit/record → update state
- Agent self-directs: chooses phase advancement, branching, or direction changes
- Anti-Patterns in progress.txt prevent repeating failed explorations
- Rust used only when Python is too slow (parameter search, event-driven backtest)
- Strategy logic must follow Occam's razor — simplicity over complexity
