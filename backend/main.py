"""CLI entrypoint for the Telegram V2Ray & Sing-box config forwarder."""

from __future__ import annotations

import argparse
import asyncio
import sys
from pathlib import Path

from forwarder.telegram_worker import run_forwarder


def main() -> int:
    parser = argparse.ArgumentParser(description="Telegram V2Ray & Sing-box Config Forwarder")
    parser.add_argument(
        "--repo-root",
        type=Path,
        default=Path(__file__).resolve().parent.parent,
        help="Path to repository root containing config/ and data/",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Bypass interval_hours check and run immediately",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Fetch and process configs without sending messages or saving state",
    )
    args = parser.parse_args()
    return asyncio.run(
        run_forwarder(repo_root=args.repo_root, force=args.force, dry_run=args.dry_run)
    )


if __name__ == "__main__":
    sys.exit(main())
