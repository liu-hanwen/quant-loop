---
name: hypothesis
description: "Generate a strategy research hypothesis for the quant research loop. Use when starting a new strategy research, planning a trading idea, or when asked to create a hypothesis. Triggers on: create hypothesis, research idea, strategy hypothesis, plan strategy."
user-invocable: true
---

# Strategy Hypothesis Generator

Create structured strategy research hypotheses for the quant research loop.

---

## The Job

1. Receive a strategy idea from the user
2. Ask 3-5 clarifying questions (with lettered options)
3. Generate a structured hypothesis document
4. Save to `tasks/hypothesis-[name].md`

**Important:** Do NOT start implementing. Just create the hypothesis.

---

## Step 1: Clarifying Questions

Ask only critical questions. Format with lettered options for quick response ("1A, 2C, 3B").

Key questions:

```
1. Strategy type?
   A. Trend following / Momentum
   B. Mean reversion
   C. Breakout
   D. Volatility-based
   E. Multi-factor combination
   F. Other: [specify]

2. Asset(s) and timeframe?
   A. Crypto (BTC/ETH) — daily
   B. Crypto — intraday (1h/4h)
   C. Futures (commodity/index) — daily
   D. Equities — daily
   E. Other: [specify]

3. What metrics do you care about most?
   A. Sharpe ratio (risk-adjusted return)
   B. Maximum drawdown (capital preservation)
   C. Win rate + profit factor
   D. Annual return
   E. Balanced — all of the above

4. Data source?
   A. I have local CSV/parquet files
   B. Fetch from API (akshare/ccxt/yfinance)
   C. I'll provide data separately
   D. Agent should figure it out

5. Research time budget?
   A. Quick exploration (1-2 hours)
   B. Thorough research (4-8 hours)
   C. Deep dive (1+ days)
   D. Other: [specify]
```

---

## Step 2: Hypothesis Document Structure

```markdown
# Hypothesis: [Strategy Name]

## Core Idea
[1-2 sentences: what market behavior are you trying to exploit?]

## Signal Logic (Initial)
[Describe the initial signal idea. Keep it simple — 1-2 conditions max.]

## Assets & Timeframe
- Asset(s): [e.g., BTC/USDT]
- Timeframe: [e.g., 1d]
- Data period: [e.g., 2020-01 to 2025-12]

## Target Metrics
[List metrics and optional thresholds]
- Sharpe ratio: maximize (threshold: >1.0 if specified)
- Max drawdown: minimize (threshold: <30% if specified)
- etc.

## Data Source
[How to get the data]

## Research Boundaries
- What this research WILL explore
- What this research will NOT explore (scope limits)

## Initial Hypotheses to Test
1. [First thing to try]
2. [Second variation]
3. [What would disprove this strategy?]

## Risk Considerations
- [Known risks: overfitting, regime change, liquidity, etc.]
```

---

## Output

- **Format:** Markdown (`.md`)
- **Location:** `tasks/`
- **Filename:** `hypothesis-[name].md` (kebab-case)
