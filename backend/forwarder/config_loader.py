"""Load and atomically save JSON configuration, state, and stats files."""

from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path
from typing import Any


@dataclass(frozen=True)
class RepoPaths:
    """Resolved paths for config, state, and stats files."""

    root: Path

    @property
    def sources(self) -> Path:
        return self.root / "config" / "sources.json"

    @property
    def destinations(self) -> Path:
        return self.root / "config" / "destinations.json"

    @property
    def settings(self) -> Path:
        return self.root / "config" / "settings.json"

    @property
    def state(self) -> Path:
        return self.root / "data" / "state.json"

    @property
    def stats(self) -> Path:
        return self.root / "data" / "stats.json"


def load_json(path: Path, default: dict[str, Any] | None = None) -> dict[str, Any]:
    """Read a JSON object from disk, returning `default` if missing."""
    if not path.exists():
        return dict(default) if default is not None else {}
    with path.open("r", encoding="utf-8") as fh:
        data = json.load(fh)
    if not isinstance(data, dict):
        raise ValueError(f"Expected JSON object in {path}, got {type(data).__name__}")
    return data


def save_json(path: Path, data: dict[str, Any], compact: bool = False) -> None:
    """Write a JSON object atomically with UTF-8 encoding."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(path.suffix + ".tmp")
    with tmp_path.open("w", encoding="utf-8", newline="\n") as fh:
        if compact:
            json.dump(data, fh, ensure_ascii=False, separators=(",", ":"))
        else:
            json.dump(data, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    tmp_path.replace(path)


DEFAULT_SETTINGS: dict[str, Any] = {
    "enabled": True,
    "interval_hours": 3,
    "initial_fetch_limit": 20,
    "max_messages_per_source_run": 100,
    "max_posts_per_destination_run": 12,
    "delay_between_messages_sec": 3.0,
    "dedup_max_entries": 3000,
    "max_message_age_hours": 48,
    "fallback_resend_enabled": True,
    "fallback_resend_posts": 1,
    "tcp_check_enabled": False,
    "tcp_check_timeout_sec": 2.5,
    "extract_attachments": True,
    "max_attachment_size_kb": 512,
    "remove_telegram_from_remark": True,
    "replace_empty_remark_with_dest": False,
}

DEFAULT_STATE: dict[str, Any] = {
    "last_check_at": None,
    "source_cursors": {},
    "sent_hashes": {},
}

DEFAULT_STATS: dict[str, Any] = {
    "total_found": 0,
    "total_forwarded": 0,
    "total_duplicates_skipped": 0,
    "total_invalid_or_offline_skipped": 0,
    "last_run": {
        "started_at": None,
        "finished_at": None,
        "status": "never_run",
        "reason": None,
        "found_count": 0,
        "forwarded_count": 0,
        "duplicates_skipped": 0,
        "errors": [],
    },
    "run_history": [],
    "recent_configs": [],
}


def load_all(paths: RepoPaths) -> tuple[dict[str, Any], dict[str, Any], dict[str, Any], dict[str, Any], dict[str, Any]]:
    """Load sources, destinations, settings, state, and stats."""
    sources = load_json(paths.sources, {"sources": []})
    destinations = load_json(paths.destinations, {"destinations": []})
    raw_settings = load_json(paths.settings, {})
    settings = {**DEFAULT_SETTINGS, **raw_settings}
    state = {**DEFAULT_STATE, **load_json(paths.state, DEFAULT_STATE)}
    stats = {**DEFAULT_STATS, **load_json(paths.stats, DEFAULT_STATS)}
    return sources, destinations, settings, state, stats
