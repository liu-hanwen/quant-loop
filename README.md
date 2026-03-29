# Quant Research Loop

[中文文档](README-cn.md)

Autonomous AI agent loop for CTA timing strategy research. Based on the [Ralph pattern](https://ghuntley.com/ralph/), adapted from software development to quantitative research.

Each iteration spawns a fresh AI instance that reads the current research state, decides what to do next, executes, validates, and commits. The loop runs until a time deadline, continuously improving the strategy.

## Prerequisites

- One of: [Kiro CLI](https://kiro.dev), [Claude Code](https://docs.anthropic.com/en/docs/claude-code), [Amp CLI](https://ampcode.com), [GitHub Copilot CLI](https://githubnext.com/projects/copilot-cli), or [OpenCode](https://opencode.ai)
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
# Run for 4 hours (default tool: kiro)
./quant-loop.sh --duration 4h

# Run with a specific tool against a separate project
./quant-loop.sh --tool claude --duration 4h --project ~/research/btc-ma

# Run until a specific time
./quant-loop.sh --tool amp --deadline "2026-03-29T10:00:00"

# Quick test (30 min, max 3 iterations)
./quant-loop.sh --duration 30m --max-iterations 3
```

### 4. Drop hints while it runs

Create `.md` files in the project's `hints/` folder. The next iteration will read, digest, and act on them:

```bash
echo "Try ATR-based breakout with 20-period lookback" > hints/try-atr-breakout.md
```

Processed hints are renamed to `consumed-*.md` automatically.

### 5. Check results

```bash
# Generate HTML report
python3 generate_report.py

# Check research state
cat research.json | jq '{phase: .currentPhase, iteration: .iteration, best: .bestMetrics}'
```

## How It Works

```
┌──────────────────────────────────────────────────────┐
│  quant-loop.sh (time-driven outer loop)              │
│                                                      │
│  while time < deadline:                              │
│    ┌─ check hints/ for pending .md files             │
│    │                                                 │
│    ├─ spawn fresh AI instance ───────────────┐       │
│    │    1. Read research.json + progress.txt  │       │
│    │    2. Read Anti-Patterns first           │       │
│    │    3. Digest any pending hints           │       │
│    │    4. Decide next action                 │       │
│    │    5. Execute (code/backtest)            │       │
│    │    6. Run validate.py                    │       │
│    │    7. Commit or record failure           │       │
│    │    8. Update state files                 │       │
│    │  ─────────────────────────────────────────       │
│    │                                                 │
│    ├─ on failure/timeout: rollback to last good      │
│    │                                                 │
│    └─ every N iterations: spawn compact agent        │
│         → compress progress.txt                      │
│         → clean up dead-end scripts                  │
│                                                      │
│  Generate final HTML report                          │
└──────────────────────────────────────────────────────┘
```

## Options

| Flag | Default | Description |
|------|---------|-------------|
| `--tool TOOL` | `kiro` | AI tool: `kiro`, `claude`, `amp`, `copilot`, `opencode` |
| `--project DIR` | current dir | Research project directory |
| `--duration DURATION` | — | Run duration (e.g. `4h`, `30m`, `2h30m`) |
| `--deadline DATETIME` | — | Stop time (ISO 8601) |
| `--max-iterations N` | `9999` | Safety cap on iterations |
| `--cooldown N` | `5` | Seconds between iterations |
| `--iter-timeout N` | `1800` | Max seconds per iteration |
| `--compact-every N` | `10` | Memory compaction interval (0 = disable) |

## Key Files

| File | Purpose |
|------|---------|
| `quant-loop.sh` | Time-driven bash loop |
| `prompt.md` | Agent prompt template |
| `compact.md` | Memory compaction prompt |
| `research.json` | Research state (hypothesis, targets, phase, metrics) |
| `progress.txt` | Agent memory (patterns, anti-patterns, metrics history) |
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

### Framework ↔ Project Separation

The loop framework (`quant-loop.sh`, `prompt.md`, `compact.md`, skills) lives in one directory. Research projects live separately. Use `--project` to point the loop at any project:

```bash
./quant-loop.sh --tool kiro --duration 4h --project ~/research/my-strategy
```

A project directory contains: `research.json`, `progress.txt`, `hints/`, strategy code, and data.

### Time-Driven, Not Task-Driven

The loop runs until the deadline. Strategy research can always be improved — the loop continuously explores, optimizes, and validates.

### Agent Self-Direction

Each iteration, the agent reads the current state and decides what to do. It may:
- Advance to the next research phase
- Go back to fix issues found in later phases
- Branch to explore alternative signal ideas
- Abandon dead-end directions (recorded as anti-patterns)
- Build Rust components when Python is too slow

### Hints — Steer the Agent Mid-Run

Drop `.md` files into the project's `hints/` folder while the loop is running. The next iteration picks them up, digests the ideas into research guidance, and renames them to `consumed-*.md`.

### Memory Compaction

Every N iterations (default: 10), the loop spawns a dedicated compaction agent that:
- Promotes insights from iteration logs into the persistent Patterns / Anti-Patterns sections
- Replaces old iteration logs with a compact summary (keeps last 5)
- Deletes scripts associated with abandoned directions (recoverable via git)

This prevents `progress.txt` from growing unboundedly.

### Anti-Pattern Memory

Failed directions are recorded in `progress.txt` under `## Anti-Patterns`. Every iteration reads this section first to avoid repeating mistakes.

### Validation Gate

`validate.py` checks every iteration:
- Code runs without errors
- Target metrics improved vs. previous best
- No overfitting (train/test divergence check)

Only validated improvements get committed. Failed iterations are rolled back, with learnings recorded in `progress.txt`.

## References

- [Geoffrey Huntley's Ralph pattern](https://ghuntley.com/ralph/)
- [Kiro CLI](https://kiro.dev)
- [Amp documentation](https://ampcode.com/manual)
- [Claude Code documentation](https://docs.anthropic.com/en/docs/claude-code)
