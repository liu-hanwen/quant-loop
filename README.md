# Quant Research Loop

Autonomous AI agent loop for CTA timing strategy research. Based on the [Ralph pattern](https://ghuntley.com/ralph/), adapted from software development to quantitative research.

Each iteration spawns a fresh AI instance (Amp or Claude Code) that reads the current research state, decides what to do next, executes, validates, and commits. The loop runs until a time deadline, continuously improving the strategy.

## Prerequisites

- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) or [Amp CLI](https://ampcode.com)
- `jq` installed
- Python 3.8+
- A git repository for your research project

## Quick Start

### 1. Create a hypothesis

Use the hypothesis skill to generate a strategy research plan:

```
Load the hypothesis skill and create a hypothesis for [your strategy idea]
```

### 2. Convert to research.json

```
Load the research skill and convert tasks/hypothesis-[name].md to research.json
```

### 3. Run the loop

```bash
# Run for 4 hours
./quant-loop.sh --tool claude --duration 4h

# Run until a specific time
./quant-loop.sh --tool claude --deadline "2026-03-29T10:00:00"

# Quick test (30 min, max 3 iterations)
./quant-loop.sh --tool claude --duration 30m --max-iterations 3
```

### 4. Check results

```bash
# Generate HTML report
python3 generate_report.py

# View progress
cat progress.txt

# Check research state
cat research.json | jq '{phase: .currentPhase, iteration: .iteration, best: .bestMetrics}'
```

## How It Works

```
┌─────────────────────────────────────────────┐
│  quant-loop.sh (time-driven outer loop)     │
│                                             │
│  while time < deadline:                     │
│    spawn fresh AI instance ──────────┐      │
│    │                                 │      │
│    │  1. Read research.json          │      │
│    │  2. Read progress.txt           │      │
│    │  3. Decide next action          │      │
│    │  4. Execute (code/backtest)     │      │
│    │  5. Run validate.py             │      │
│    │  6. Commit or record failure    │      │
│    │  7. Update state files          │      │
│    │                                 │      │
│    └─────────────────────────────────┘      │
│                                             │
│  Generate final HTML report                 │
└─────────────────────────────────────────────┘
```

## Key Files

| File | Purpose |
|------|---------|
| `quant-loop.sh` | Time-driven bash loop |
| `prompt.md` / `CLAUDE.md` | Agent prompt (Amp / Claude Code) |
| `research.json` | Research state (hypothesis, targets, phase, metrics) |
| `progress.txt` | Append-only memory (patterns, anti-patterns, metrics history) |
| `validate.py` | Validation: checks improvement + no overfitting |
| `generate_report.py` | HTML report generator |
| `skills/hypothesis/` | Skill: create strategy hypothesis |
| `skills/research/` | Skill: hypothesis → research.json |

## Research Phases

1. **signal_exploration** — Design and test trading signals
2. **backtest_validation** — Validate with vectorized backtest
3. **parameter_optimization** — Search parameter space
4. **robustness_check** — Out-of-sample, walk-forward, parameter perturbation
5. **live_readiness** — Slippage, commission, execution feasibility

The agent advances/regresses phases autonomously based on results.

## Key Concepts

### Time-Driven, Not Task-Driven

Unlike software development loops that stop when tasks are done, this loop runs until the deadline. Strategy research can always be improved — the loop continuously explores, optimizes, and validates.

### Agent Self-Direction

Each iteration, the agent reads the current state and decides what to do. It may:
- Advance to the next research phase
- Go back to fix issues found in later phases
- Branch to explore alternative signal ideas
- Abandon dead-end directions (recorded as anti-patterns)
- Build Rust components when Python is too slow

### Anti-Pattern Memory

Failed directions are recorded in `progress.txt` under `## Anti-Patterns`. Every iteration reads this section first to avoid repeating mistakes.

### Validation Gate

`validate.py` checks every iteration:
- Code runs without errors
- Target metrics improved vs. previous best
- No overfitting (train/test divergence check)

Only validated improvements get committed.

## References

- [Geoffrey Huntley's Ralph pattern](https://ghuntley.com/ralph/)
- [Amp documentation](https://ampcode.com/manual)
- [Claude Code documentation](https://docs.anthropic.com/en/docs/claude-code)
