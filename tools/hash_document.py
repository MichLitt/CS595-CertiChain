"""Compute SHA-256 and keccak256 hashes of a credential document.

The keccak256 output is what gets anchored on-chain (matches Solidity `keccak256`).
SHA-256 is provided alongside for off-chain display / legacy comparisons.
"""

from __future__ import annotations

import hashlib
import sys
from pathlib import Path

import click
from eth_utils import keccak


def hash_file(path: Path) -> tuple[str, str]:
    data = path.read_bytes()
    sha256 = hashlib.sha256(data).hexdigest()
    keccak256 = keccak(data).hex()
    return sha256, keccak256


@click.command()
@click.argument("path", type=click.Path(exists=True, dir_okay=False, path_type=Path))
def main(path: Path) -> None:
    """Print SHA-256 and keccak256 hashes of PATH."""
    sha256, keccak256 = hash_file(path)
    click.echo(f"file:      {path}")
    click.echo(f"bytes:     {path.stat().st_size}")
    click.echo(f"sha256:    0x{sha256}")
    click.echo(f"keccak256: 0x{keccak256}")


if __name__ == "__main__":
    main(sys.argv[1:])
