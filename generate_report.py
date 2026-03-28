#!/usr/bin/env python3
"""Generate HTML research report from research.json + progress.txt."""
import argparse
import json
import re
import sys
from datetime import datetime
from pathlib import Path

SCRIPT_DIR = Path(__file__).parent

HTML_TEMPLATE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>{title}</title>
<style>
  body {{ font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; max-width: 900px; margin: 0 auto; padding: 20px; background: #f8f9fa; color: #333; }}
  h1 {{ border-bottom: 2px solid #2563eb; padding-bottom: 8px; }}
  h2 {{ color: #2563eb; margin-top: 32px; }}
  .card {{ background: #fff; border-radius: 8px; padding: 16px; margin: 12px 0; box-shadow: 0 1px 3px rgba(0,0,0,0.1); }}
  .metric {{ display: inline-block; margin: 8px 16px 8px 0; padding: 8px 16px; background: #eff6ff; border-radius: 6px; }}
  .metric .label {{ font-size: 12px; color: #666; }}
  .metric .value {{ font-size: 24px; font-weight: bold; color: #2563eb; }}
  table {{ width: 100%; border-collapse: collapse; margin: 12px 0; }}
  th, td {{ padding: 8px 12px; text-align: left; border-bottom: 1px solid #e5e7eb; }}
  th {{ background: #f1f5f9; font-weight: 600; }}
  .anti {{ color: #dc2626; }}
  .pattern {{ color: #16a34a; }}
  .phase {{ display: inline-block; padding: 2px 10px; border-radius: 12px; font-size: 13px; background: #dbeafe; color: #1e40af; }}
  pre {{ background: #1e293b; color: #e2e8f0; padding: 16px; border-radius: 8px; overflow-x: auto; }}
  .final-badge {{ background: #dc2626; color: #fff; padding: 4px 12px; border-radius: 12px; font-size: 13px; }}
  canvas {{ max-width: 100%; }}
</style>
<script src="https://cdn.jsdelivr.net/npm/chart.js@4/dist/chart.umd.min.js"></script>
</head>
<body>
<h1>{title} {final_badge}</h1>
<p><strong>Hypothesis:</strong> {hypothesis}</p>
<p><strong>Phase:</strong> <span class="phase">{phase}</span> &nbsp; <strong>Iteration:</strong> {iteration} &nbsp; <strong>Generated:</strong> {timestamp}</p>

<h2>Best Metrics</h2>
<div class="card">{metrics_html}</div>

<h2>Metrics History</h2>
<div class="card"><canvas id="metricsChart" height="120"></canvas></div>

<h2>Exploration Branches</h2>
<div class="card">{branches_html}</div>

<h2>Research Patterns</h2>
<div class="card">{patterns_html}</div>

<h2>Anti-Patterns</h2>
<div class="card">{anti_patterns_html}</div>

<h2>Recent Iterations</h2>
{iterations_html}

{strategy_section}

<script>
const ctx = document.getElementById('metricsChart');
if (ctx) {{
  const data = {chart_data_json};
  if (data.labels.length > 0) {{
    new Chart(ctx, {{
      type: 'line',
      data: {{
        labels: data.labels,
        datasets: data.datasets.map((ds, i) => ({{
          ...ds,
          borderColor: ['#2563eb','#dc2626','#16a34a','#f59e0b','#8b5cf6'][i % 5],
          backgroundColor: 'transparent',
          tension: 0.3
        }}))
      }},
      options: {{ responsive: true, scales: {{ y: {{ beginAtZero: false }} }} }}
    }});
  }}
}}
</script>
</body>
</html>"""


def parse_progress(text):
    """Extract patterns, anti-patterns, metrics history, and iteration logs."""
    patterns, anti, metrics_rows, iterations = [], [], [], []

    section = None
    current_iter = []
    in_table = False

    for line in text.split("\n"):
        stripped = line.strip()
        if stripped.startswith("## Research Patterns"):
            section = "patterns"
            continue
        elif stripped.startswith("## Anti-Patterns"):
            section = "anti"
            continue
        elif stripped.startswith("## Metrics History"):
            section = "metrics"
            continue
        elif re.match(r"^## \d{4}", stripped) or re.match(r"^## .*Iteration", stripped):
            if current_iter:
                iterations.append("\n".join(current_iter))
            current_iter = [stripped]
            section = "iter"
            continue
        elif stripped.startswith("## "):
            section = None
            continue

        if section == "patterns" and stripped.startswith("- "):
            patterns.append(stripped[2:])
        elif section == "anti" and stripped.startswith("- "):
            anti.append(stripped[2:])
        elif section == "metrics":
            if stripped.startswith("|") and not stripped.startswith("|--") and not stripped.startswith("| Iteration"):
                cols = [c.strip() for c in stripped.split("|")[1:-1]]
                if len(cols) >= 3:
                    metrics_rows.append(cols)
        elif section == "iter":
            if stripped == "---":
                iterations.append("\n".join(current_iter))
                current_iter = []
                section = None
            else:
                current_iter.append(line)

    if current_iter:
        iterations.append("\n".join(current_iter))

    return patterns, anti, metrics_rows, iterations


def build_chart_data(metrics_rows):
    """Build Chart.js data from metrics history table rows."""
    labels = []
    datasets_dict = {}
    for row in metrics_rows:
        labels.append(row[0] if row else "?")
        for i, val in enumerate(row[2:], start=2):  # skip iteration and phase columns
            name = ["Sharpe", "MaxDD", "WinRate", "PF"][i - 2] if i - 2 < 4 else f"Col{i}"
            if name not in datasets_dict:
                datasets_dict[name] = {"label": name, "data": []}
            try:
                datasets_dict[name]["data"].append(float(val))
            except (ValueError, IndexError):
                datasets_dict[name]["data"].append(None)
    return {"labels": labels, "datasets": list(datasets_dict.values())}


def generate(is_final=False, project_dir=None):
    base = Path(project_dir) if project_dir else SCRIPT_DIR
    research_file = base / "research.json"
    progress_file = base / "progress.txt"
    reports_dir = base / "reports"

    research = json.loads(research_file.read_text()) if research_file.exists() else {}
    progress_text = progress_file.read_text() if progress_file.exists() else ""

    patterns, anti, metrics_rows, iterations = parse_progress(progress_text)

    best = research.get("bestMetrics", {})
    metrics_html = "".join(
        f'<div class="metric"><div class="label">{k}</div><div class="value">{v}</div></div>'
        for k, v in best.items()
    ) or "<p>No metrics yet.</p>"

    branches = research.get("explorationBranches", [])
    if branches:
        branches_html = "<table><tr><th>Branch</th><th>Status</th><th>Notes</th></tr>"
        for b in branches:
            branches_html += f"<tr><td>{b.get('name','')}</td><td>{b.get('status','')}</td><td>{b.get('notes','')}</td></tr>"
        branches_html += "</table>"
    else:
        branches_html = "<p>No exploration branches yet.</p>"

    patterns_html = "".join(f'<p class="pattern">✓ {p}</p>' for p in patterns) or "<p>None yet.</p>"
    anti_patterns_html = "".join(f'<p class="anti">✗ {a}</p>' for a in anti) or "<p>None yet.</p>"

    recent = iterations[-10:] if iterations else []
    iterations_html = "".join(f'<div class="card"><pre>{it}</pre></div>' for it in reversed(recent)) or '<div class="card"><p>No iterations yet.</p></div>'

    chart_data = build_chart_data(metrics_rows)

    strategy_section = ""
    if is_final and research.get("bestStrategyPath"):
        strategy_section = f'<h2>Best Strategy</h2><div class="card"><p>Code: <code>{research["bestStrategyPath"]}</code></p></div>'

    title = f"Research: {research.get('project', 'Unknown')}"
    html = HTML_TEMPLATE.format(
        title=title,
        hypothesis=research.get("hypothesis", "N/A"),
        phase=research.get("currentPhase", "N/A"),
        iteration=research.get("iteration", 0),
        timestamp=datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        final_badge='<span class="final-badge">FINAL</span>' if is_final else "",
        metrics_html=metrics_html,
        branches_html=branches_html,
        patterns_html=patterns_html,
        anti_patterns_html=anti_patterns_html,
        iterations_html=iterations_html,
        chart_data_json=json.dumps(chart_data),
        strategy_section=strategy_section,
    )

    reports_dir.mkdir(exist_ok=True)
    suffix = "final" if is_final else datetime.now().strftime("%Y%m%d-%H%M%S")
    out = reports_dir / f"report-{suffix}.html"
    out.write_text(html)
    print(f"Report: {out}")
    return str(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--final", action="store_true")
    parser.add_argument("--project", default=None, help="Project directory (default: script dir)")
    args = parser.parse_args()
    generate(is_final=args.final, project_dir=args.project)
