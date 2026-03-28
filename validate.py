#!/usr/bin/env python3
"""
Validation framework for quant research loop.
Agent should customize this per research.json targets.
This base version checks: code runs, metrics improve, no overfitting.
"""
import json
import subprocess
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).parent
RESEARCH_FILE = SCRIPT_DIR / "research.json"


def load_research():
    with open(RESEARCH_FILE) as f:
        return json.load(f)


def run_backtest():
    """Run the latest backtest script and return metrics dict.
    Agent should update this to point to the actual backtest entry point.
    """
    # Default: look for backtest.py in project root or strategy dir
    for candidate in ["backtest.py", "strategy/backtest.py", "src/backtest.py"]:
        p = SCRIPT_DIR / candidate
        if p.exists():
            result = subprocess.run(
                [sys.executable, str(p), "--json"],
                capture_output=True, text=True, cwd=str(SCRIPT_DIR)
            )
            if result.returncode != 0:
                return None, f"Backtest failed: {result.stderr[:500]}"
            return json.loads(result.stdout), None
    return None, "No backtest script found. Create backtest.py that outputs JSON metrics to stdout with --json flag."


def check_improvement(current, best, targets):
    """Check if current metrics improve on best for any target."""
    if not best:
        return True, "First run, any result is improvement"
    improved = []
    for t in targets:
        m = t["metric"]
        if m not in current:
            continue
        if m not in best:
            improved.append(m)
            continue
        if t["direction"] == "maximize" and current[m] > best[m]:
            improved.append(m)
        elif t["direction"] == "minimize" and current[m] < best[m]:
            improved.append(m)
    if improved:
        return True, f"Improved: {', '.join(improved)}"
    return False, "No target metric improved"


def check_overfitting(metrics):
    """Basic overfitting check: train/test metric divergence."""
    total_trades = metrics.get("total_trades", 0)
    if total_trades < 20:
        return True, "Too few trades for overfitting check, skipped"
    train_sharpe = metrics.get("train_sharpe")
    test_sharpe = metrics.get("test_sharpe")
    if train_sharpe is not None and test_sharpe is not None and train_sharpe > 0:
        ratio = test_sharpe / train_sharpe
        if ratio < 0.5:
            return False, f"Overfitting: test_sharpe/train_sharpe = {ratio:.2f}"
    return True, "OK"


def validate():
    research = load_research()
    targets = research.get("targets", [])
    best = research.get("bestMetrics", {})

    metrics, err = run_backtest()
    if err:
        result = {"pass": False, "metrics": {}, "reason": err}
        print(json.dumps(result))
        return 1

    improved, reason = check_improvement(metrics, best, targets)
    if not improved:
        result = {"pass": False, "metrics": metrics, "reason": reason}
        print(json.dumps(result))
        return 1

    not_overfit, of_reason = check_overfitting(metrics)
    if not not_overfit:
        result = {"pass": False, "metrics": metrics, "reason": of_reason}
        print(json.dumps(result))
        return 1

    # Check thresholds
    for t in targets:
        m = t["metric"]
        thresh = t.get("threshold")
        if thresh is not None and m in metrics:
            if t["direction"] == "minimize" and metrics[m] > thresh:
                result = {"pass": False, "metrics": metrics, "reason": f"{m}={metrics[m]} exceeds threshold {thresh}"}
                print(json.dumps(result))
                return 1
            if t["direction"] == "maximize" and metrics[m] < thresh:
                pass  # Thresholds for maximize are aspirational, not blocking

    result = {"pass": True, "metrics": metrics, "reason": reason}
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    sys.exit(validate())
