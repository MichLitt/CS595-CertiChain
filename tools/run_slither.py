"""Run Slither static analysis on src/ and write a markdown report to reports/.

Assumes `slither` is on PATH (installed via `uv sync`).
"""

from __future__ import annotations

import json
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

import click

REPO_ROOT = Path(__file__).resolve().parent.parent
REPORTS_DIR = REPO_ROOT / "reports"
SEVERITY_ORDER = ["High", "Medium", "Low", "Informational", "Optimization"]


def run_slither(target: Path, json_out: Path) -> int:
    json_out.parent.mkdir(parents=True, exist_ok=True)
    json_out.unlink(missing_ok=True)
    cmd = ["slither", str(target), "--json", str(json_out)]
    click.echo(f"$ {' '.join(cmd)}")
    proc = subprocess.run(cmd, cwd=REPO_ROOT, check=False)
    # Slither returns non-zero when findings exist; that's not a runner error.
    return proc.returncode


def render_markdown(json_path: Path, md_path: Path) -> None:
    if not json_path.exists():
        click.echo(f"[warn] {json_path} missing; slither may have failed to write output")
        return
    data = json.loads(json_path.read_text())
    detectors = data.get("results", {}).get("detectors", [])
    buckets: dict[str, list[dict]] = defaultdict(list)
    for d in detectors:
        buckets[d.get("impact", "Informational")].append(d)

    lines = ["# Slither Report", ""]
    if not detectors:
        lines.append("_No findings._")
    else:
        for sev in SEVERITY_ORDER:
            items = buckets.get(sev, [])
            if not items:
                continue
            lines.append(f"## {sev} ({len(items)})")
            lines.append("")
            for i, item in enumerate(items, 1):
                check = item.get("check", "?")
                desc = item.get("description", "").strip()
                lines.append(f"### {i}. `{check}`")
                lines.append("")
                lines.append("```")
                lines.append(desc)
                lines.append("```")
                lines.append("")
    md_path.write_text("\n".join(lines))
    click.echo(f"wrote {md_path}")


@click.command()
@click.option("--target", default="src", show_default=True, help="Solidity source dir")
def main(target: str) -> None:
    """Run Slither and emit reports/slither.md."""
    target_path = REPO_ROOT / target
    json_out = REPORTS_DIR / "slither.json"
    md_out = REPORTS_DIR / "slither.md"
    run_slither(target_path, json_out)
    render_markdown(json_out, md_out)


if __name__ == "__main__":
    main(sys.argv[1:])
