"""Run `forge test --gas-report`, parse the table, and emit reports/gas.md with USD estimates.

USD cost formula:
    usd = gas_units * gas_price_gwei * 1e-9 * eth_usd
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

import click

REPO_ROOT = Path(__file__).resolve().parent.parent
REPORTS_DIR = REPO_ROOT / "reports"

# Matches a gas-report function row:
#   | funcName     | 1234 | 5678 | 9012 | 3 |
ROW_RE = re.compile(
    r"^\|\s*(?P<name>[A-Za-z_][A-Za-z0-9_]*)\s*\|"
    r"\s*(?P<min>\d+)\s*\|"
    r"\s*(?P<avg>\d+)\s*\|"
    r"\s*(?P<med>\d+)\s*\|"
    r"\s*(?P<max>\d+)\s*\|"
    r"\s*(?P<calls>\d+)\s*\|\s*$"
)
CONTRACT_RE = re.compile(
    r"^\|\s+(?:[^:|]+:)?(?P<contract>[A-Za-z_][A-Za-z0-9_]*)\s+[Cc]ontract\s+\|"
)


def run_forge() -> str:
    cmd = ["forge", "test", "--gas-report"]
    click.echo(f"$ {' '.join(cmd)}")
    proc = subprocess.run(cmd, cwd=REPO_ROOT, capture_output=True, text=True, check=False)
    if proc.returncode != 0:
        click.echo(proc.stdout)
        click.echo(proc.stderr, err=True)
        raise click.ClickException(f"forge test exited {proc.returncode}")
    return proc.stdout


def parse(output: str) -> list[dict]:
    rows: list[dict] = []
    current_contract = "?"
    for line in output.splitlines():
        m_contract = CONTRACT_RE.match(line)
        if m_contract:
            current_contract = m_contract.group("contract")
            continue
        m_row = ROW_RE.match(line)
        if m_row:
            rows.append(
                {
                    "contract": current_contract,
                    "function": m_row.group("name"),
                    "avg": int(m_row.group("avg")),
                    "min": int(m_row.group("min")),
                    "max": int(m_row.group("max")),
                    "calls": int(m_row.group("calls")),
                }
            )
    return rows


def render(rows: list[dict], gas_price_gwei: float, eth_usd: float, out_path: Path) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    lines = [
        "# Gas Report",
        "",
        f"- gas price: **{gas_price_gwei} gwei**",
        f"- ETH/USD:   **${eth_usd:,.2f}**",
        "",
        "| Contract | Function | Avg Gas | USD | Min | Max | Calls |",
        "| --- | --- | ---: | ---: | ---: | ---: | ---: |",
    ]
    for r in rows:
        usd = r["avg"] * gas_price_gwei * 1e-9 * eth_usd
        lines.append(
            f"| {r['contract']} | `{r['function']}` | {r['avg']:,} | ${usd:.4f} "
            f"| {r['min']:,} | {r['max']:,} | {r['calls']} |"
        )
    if not rows:
        lines.append("| _no rows parsed_ |")
    out_path.write_text("\n".join(lines))
    click.echo(f"wrote {out_path}")


@click.command()
@click.option("--gas-price", "gas_price_gwei", default=30.0, show_default=True,
              help="Gas price in gwei for USD estimation")
@click.option("--eth-usd", default=3000.0, show_default=True, help="ETH/USD price")
def main(gas_price_gwei: float, eth_usd: float) -> None:
    """Run forge gas report and emit reports/gas.md."""
    output = run_forge()
    rows = parse(output)
    render(rows, gas_price_gwei, eth_usd, REPORTS_DIR / "gas.md")


if __name__ == "__main__":
    main(sys.argv[1:])
