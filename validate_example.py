#!/usr/bin/env python3
"""
Example: validate a simple MA crossover strategy.
Shows how to customize validate.py for a specific strategy.
"""
import json
import sys
import numpy as np

def fake_backtest():
    """Simulate backtest results for demonstration."""
    np.random.seed(42)
    returns = np.random.normal(0.001, 0.02, 252)
    sharpe = np.mean(returns) / np.std(returns) * np.sqrt(252)
    cumulative = np.cumprod(1 + returns)
    peak = np.maximum.accumulate(cumulative)
    max_dd = np.min(cumulative / peak - 1)
    wins = np.sum(returns > 0)
    return {
        "sharpe_ratio": round(float(sharpe), 3),
        "max_drawdown": round(float(abs(max_dd)), 3),
        "win_rate": round(float(wins / len(returns)), 3),
        "profit_factor": round(float(np.sum(returns[returns > 0]) / abs(np.sum(returns[returns < 0]))), 3),
        "annual_return": round(float(cumulative[-1] / cumulative[0] - 1), 3),
        "total_trades": len(returns),
        "train_sharpe": round(float(sharpe * 1.1), 3),
        "test_sharpe": round(float(sharpe * 0.85), 3),
    }

def main():
    metrics = fake_backtest()
    # Simulate: first run always passes
    result = {"pass": True, "metrics": metrics, "reason": "First run, baseline established"}
    print(json.dumps(result, indent=2))
    return 0

if __name__ == "__main__":
    sys.exit(main())
