---
name: research
description: "Convert a strategy hypothesis into research.json for the quant research loop. Use when you have a hypothesis document and need to start the research loop. Triggers on: convert hypothesis, create research.json, start research, init research loop."
user-invocable: true
---

# Hypothesis → research.json Converter

Converts a strategy hypothesis document into `research.json` for the quant research loop.

---

## The Job

Read a hypothesis document (from `tasks/hypothesis-[name].md` or user-provided text) and produce `research.json`.

---

## Conversion Rules

1. **project**: Derive from hypothesis name, kebab-case
2. **branchName**: `research/[project-name]`
3. **hypothesis**: Core idea from the hypothesis doc (1-2 sentences)
4. **targets**: Map from "Target Metrics" section. Each entry: `{"metric": "...", "direction": "maximize|minimize", "threshold": null|number}`
5. **dataSource**: Map from "Data Source" section. Fields: `type` (local_csv|api|auto), `path`, `symbol`, `timeframe`, `notes`
6. **currentPhase**: Always start at `signal_exploration`
7. **phases**: Standard list: `["signal_exploration", "backtest_validation", "parameter_optimization", "robustness_check", "live_readiness"]`
8. **explorationBranches**: Empty array `[]`
9. **bestMetrics**: Empty object `{}`
10. **bestStrategyPath**: `null`
11. **iteration**: `0`

---

## Output Format

```json
{
  "project": "[name]",
  "branchName": "research/[name]",
  "hypothesis": "[core idea]",
  "targets": [
    {"metric": "sharpe_ratio", "direction": "maximize", "threshold": null},
    {"metric": "max_drawdown", "direction": "minimize", "threshold": 0.3}
  ],
  "dataSource": {
    "type": "local_csv",
    "path": "data/[file].csv",
    "symbol": "[SYMBOL]",
    "timeframe": "[tf]",
    "notes": ""
  },
  "currentPhase": "signal_exploration",
  "phases": ["signal_exploration", "backtest_validation", "parameter_optimization", "robustness_check", "live_readiness"],
  "explorationBranches": [],
  "bestMetrics": {},
  "bestStrategyPath": null,
  "iteration": 0
}
```

---

## Archiving

Before writing a new `research.json`, check if one exists with a different `branchName`. If so, archive it:
1. Create `archive/YYYY-MM-DD-[old-project]/`
2. Copy `research.json` and `progress.txt` there
3. Reset `progress.txt` from template

---

## Output

- **Format:** JSON
- **Location:** Same directory as `quant-loop.sh`
- **Filename:** `research.json`
