#!/usr/bin/env python3
"""Simple MA crossover backtest. Outputs JSON metrics when called with --json."""
import csv, json, sys, math
from pathlib import Path

DATA = Path(__file__).parent / "data" / "btc_daily.csv"
FAST, SLOW = 10, 30
COST = 0.001  # 0.1% per trade


def load():
    with open(DATA) as f:
        return [{"date": r["date"], "close": float(r["close"])} for r in csv.DictReader(f)]


def ma(prices, n):
    out = [None] * len(prices)
    for i in range(n - 1, len(prices)):
        out[i] = sum(prices[i - n + 1:i + 1]) / n
    return out


def run():
    rows = load()
    closes = [r["close"] for r in rows]
    fast = ma(closes, FAST)
    slow = ma(closes, SLOW)

    pos, trades, rets = 0, 0, []
    entry_price = 0.0

    for i in range(SLOW, len(closes)):
        if fast[i] > slow[i] and pos == 0:
            pos, entry_price, trades = 1, closes[i], trades + 1
        elif fast[i] < slow[i] and pos == 1:
            ret = (closes[i] / entry_price - 1) - 2 * COST
            rets.append(ret)
            pos, trades = 0, trades + 1

    if not rets:
        rets = [0.0]

    mean_r = sum(rets) / len(rets)
    std_r = math.sqrt(sum((r - mean_r) ** 2 for r in rets) / max(len(rets) - 1, 1)) or 1e-9
    sharpe = mean_r / std_r * math.sqrt(252 / max(len(rets), 1) * len(rets))

    cum = 1.0
    peak = 1.0
    max_dd = 0.0
    for r in rets:
        cum *= (1 + r)
        peak = max(peak, cum)
        max_dd = max(max_dd, 1 - cum / peak)

    wins = sum(1 for r in rets if r > 0)
    pos_sum = sum(r for r in rets if r > 0) or 1e-9
    neg_sum = abs(sum(r for r in rets if r < 0)) or 1e-9

    # Split for overfitting check
    mid = len(rets) // 2
    train, test = rets[:mid] or [0], rets[mid:] or [0]
    t_mean = sum(train) / len(train)
    t_std = math.sqrt(sum((r - t_mean) ** 2 for r in train) / max(len(train) - 1, 1)) or 1e-9
    ts_mean = sum(test) / len(test)
    ts_std = math.sqrt(sum((r - ts_mean) ** 2 for r in test) / max(len(test) - 1, 1)) or 1e-9

    return {
        "sharpe_ratio": round(sharpe, 4),
        "max_drawdown": round(max_dd, 4),
        "win_rate": round(wins / len(rets), 4),
        "profit_factor": round(pos_sum / neg_sum, 4),
        "annual_return": round(cum - 1, 4),
        "total_trades": trades,
        "train_sharpe": round(t_mean / t_std * math.sqrt(len(train)), 4),
        "test_sharpe": round(ts_mean / ts_std * math.sqrt(len(test)), 4),
    }


if __name__ == "__main__":
    m = run()
    if "--json" in sys.argv:
        print(json.dumps(m))
    else:
        for k, v in m.items():
            print(f"  {k}: {v}")
