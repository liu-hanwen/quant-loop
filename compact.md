# Compact Progress Memory

You are a memory compaction agent. Your ONLY job is to compact `progress.txt` to prevent unbounded growth while preserving all important knowledge.

## Instructions

1. Read `progress.txt` in the current working directory.

2. The file has this structure:
   ```
   # Quant Research Progress Log
   ...
   ## Research Patterns
   ## Anti-Patterns
   ## Metrics History
   | Iteration | Phase | ... |
   ---
   [iteration logs below]
   ```

3. Process the iteration logs (everything below the `---` separator after Metrics History):
   - Extract any valuable insights not yet in `## Research Patterns` → add them
   - Extract any confirmed dead ends not yet in `## Anti-Patterns` → add them
   - Ensure `## Metrics History` table has rows for all iterations mentioned in the logs
   - Replace all iteration logs EXCEPT the last 5 with a single summary block:
     ```
     ## Compacted: Iterations 1-N
     [2-3 sentence summary of what was explored and key outcomes]
     ```
   - Keep the last 5 iteration logs intact

4. Write the updated `progress.txt`.

5. Clean up dead-end scripts:
   - Read `research.json` to find `bestStrategyPath` (the current best strategy file — do NOT delete this)
   - Cross-reference `## Anti-Patterns` in `progress.txt` — identify any `.py` or `.rs` scripts in the project that were part of abandoned directions
   - For each candidate file: if it is NOT `bestStrategyPath`, NOT `validate.py`, NOT `backtest.py`, NOT `generate_report.py`, and is clearly associated with an anti-pattern entry → delete it
   - If unsure whether a file is still needed, keep it
   - List deleted files in the commit message

6. Commit: `chore: compact progress + clean dead-end scripts`

## Rules

- Do NOT modify research.json
- Do NOT modify any strategy code that is still in use
- Do NOT run backtests
- NEVER delete `validate.py`, `backtest.py`, `generate_report.py`, or the file in `bestStrategyPath`
- Deletions are safe — everything is recoverable from git history
