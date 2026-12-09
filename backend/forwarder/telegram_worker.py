"""Telethon worker that fetches new configs, cleans/deduplicates them, and forwards to destinations."""

from __future__ import annotations

import asyncio
import io
import os
import re
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

from telethon import TelegramClient
from telethon.errors import ChannelPrivateError, FloodWaitError
from telethon.sessions import StringSession
from telethon.tl.types import Channel, ChannelForbidden

from .cleaner import CleanedConfig, clean_config
from .config_loader import RepoPaths, load_all, save_json
from .extractor import extract_configs
from .formatter import FormattedPost, format_destination_posts
from .health_check import check_tcp

SUPPORTED_DOC_EXTS = {".txt", ".json", ".conf", ".yaml", ".yml"}
INTERVAL_TOLERANCE = timedelta(minutes=5)
# shortcut: 64-bit SHA-256 prefix keeps state.json under GitHub's 1 MB Contents API limit up to ~10 destinations; switch to split state files or the Git Blobs API beyond that
DEDUP_HASH_LEN = 16
MAX_FLOOD_WAIT_SEC = 300


@dataclass
class SourcedConfig:
    """Cleaned config tagged with the source channel and message timestamp it came from."""

    source_id: str
    config: CleanedConfig
    msg_timestamp: float = 0.0


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def parse_iso_dt(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        dt = datetime.fromisoformat(value)
        if dt.tzinfo is None:
            dt = dt.replace(tzinfo=timezone.utc)
        return dt
    except ValueError:
        return None


def is_run_due(settings: dict[str, Any], state: dict[str, Any], force: bool = False) -> tuple[bool, str]:
    """Determine whether the pipeline should run based on enabled flag and interval_hours."""
    if not settings.get("enabled", True) and not force:
        return False, "Forwarder is disabled in config/settings.json"

    if force:
        return True, "Forced execution"

    last_check = parse_iso_dt(state.get("last_check_at"))
    if last_check is None:
        return True, "No previous run recorded"

    interval_hours = max(1, int(settings.get("interval_hours", 3)))
    required_delta = timedelta(hours=interval_hours) - INTERVAL_TOLERANCE
    elapsed = utc_now() - last_check
    if elapsed >= required_delta:
        return True, f"Interval elapsed ({elapsed.total_seconds() / 3600:.2f}h >= {interval_hours}h)"
    return False, f"Interval not yet reached ({elapsed.total_seconds() / 3600:.2f}h < {interval_hours}h)"


_TG_PUBLIC_URL_RE = re.compile(
    r"^(?:https?://)?(?:t\.me|telegram\.me|telegram\.dog)/(?:s/)?([A-Za-z][A-Za-z0-9_]{3,})(?:/\d+)?/?$"
)


def _normalize_channel_ref(raw_ref: str | int) -> str | int:
    if isinstance(raw_ref, int):
        return raw_ref
    s = str(raw_ref).strip()
    if s.lstrip("-").isdigit():
        return int(s)
    match = _TG_PUBLIC_URL_RE.match(s)
    if match:
        return f"@{match.group(1)}"
    return s


def _canonical_channel_id(raw_ref: str | int) -> str:
    return str(_normalize_channel_ref(raw_ref)).strip().lstrip("@").lower()


def _dest_identities(destination: dict[str, Any]) -> set[str]:
    return {
        _canonical_channel_id(v)
        for v in (destination.get("id", ""), destination.get("username", ""))
        if str(v).strip()
    }


def _msg_epoch(msg: Any) -> float:
    dt = getattr(msg, "date", None)
    if dt is None:
        return 0.0
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.timestamp()


def _source_key(source: dict[str, Any]) -> str:
    return str(source.get("id") or source.get("username") or "").strip()


def _dest_key(dest: dict[str, Any]) -> str:
    return str(dest.get("id") or dest.get("username") or "").strip()


def _collect_source_tokens(source: dict[str, Any]) -> list[str]:
    tokens: list[str] = []
    for field in ("id", "username"):
        val = str(source.get(field, "")).strip()
        if val:
            tokens.append(val)
    return tokens


def _describe_entity(entity: Any) -> str:
    etype = type(entity).__name__
    if isinstance(entity, ChannelForbidden):
        return (
            f"{etype}(id={entity.id}, broadcast={entity.broadcast}, "
            f"megagroup={entity.megagroup}, until_date={entity.until_date})"
        )
    if isinstance(entity, Channel):
        return (
            f"{etype}(id={entity.id}, username={entity.username}, "
            f"broadcast={entity.broadcast}, megagroup={entity.megagroup}, "
            f"left={entity.left}, restricted={entity.restricted})"
        )
    return etype


async def _iter_source_messages(
    client: TelegramClient,
    entity: Any,
    cursor: int | None,
    initial_limit: int,
    max_per_run: int,
) -> list[Any]:
    # Pull and return newest messages first so fresh configs always take priority over older ones.
    kwargs: dict[str, Any] = (
        {"min_id": cursor, "limit": max_per_run}
        if cursor and cursor > 0
        else {"limit": initial_limit}
    )
    messages = [msg async for msg in client.iter_messages(entity, **kwargs)]
    messages.sort(key=lambda m: (_msg_epoch(m), m.id), reverse=True)
    return messages


async def _fetch_source_messages(
    client: TelegramClient,
    source: dict[str, Any],
    cursor: int | None,
    settings: dict[str, Any],
    max_age_hours: float | None = None,
) -> tuple[list[tuple[str, bytes | None, str | None, float]], int | None]:
    """Fetch newest messages (text + optional attachment) after `cursor`, skipping entries older than `max_age_hours`."""
    ref = _normalize_channel_ref(source.get("username") or source.get("id", ""))
    entity = await client.get_entity(ref)

    initial_limit = max(1, int(settings.get("initial_fetch_limit", 20)))
    max_per_run = max(1, int(settings.get("max_messages_per_source_run", 100)))
    extract_attachments = bool(settings.get("extract_attachments", True))
    max_att_bytes = max(1, int(settings.get("max_attachment_size_kb", 512))) * 1024
    cutoff_ts = (
        utc_now().timestamp() - (max_age_hours * 3600.0)
        if max_age_hours is not None and max_age_hours > 0
        else None
    )

    try:
        messages = await _iter_source_messages(
            client, entity, cursor, initial_limit, max_per_run
        )
    except ChannelPrivateError as first_exc:
        entity_info = _describe_entity(entity)
        raise ChannelPrivateError(request=first_exc.request) from RuntimeError(
            f"Entity details: {entity_info}"
        )

    payloads: list[tuple[str, bytes | None, str | None, float]] = []
    highest_id = cursor

    for msg in messages:
        if highest_id is None or msg.id > highest_id:
            highest_id = msg.id

        msg_ts = _msg_epoch(msg)
        if cutoff_ts is not None and 0 < msg_ts < cutoff_ts:
            break

        text = msg.raw_text or msg.message or ""
        att_bytes: bytes | None = None
        att_name: str | None = None

        if extract_attachments and msg.document:
            doc_size = getattr(msg.document, "size", 0) or 0
            file_name = None
            for attr in getattr(msg.document, "attributes", []) or []:
                if hasattr(attr, "file_name") and attr.file_name:
                    file_name = str(attr.file_name)
                    break
            ext = Path(file_name).suffix.lower() if file_name else ""
            if ext in SUPPORTED_DOC_EXTS and 0 < doc_size <= max_att_bytes:
                buf = io.BytesIO()
                await client.download_media(msg.document, file=buf)
                att_bytes = buf.getvalue()
                att_name = file_name

        if text or att_bytes:
            payloads.append((text, att_bytes, att_name, msg_ts))

    return payloads, highest_id


async def _filter_tcp_reachable(
    items: list[SourcedConfig],
    timeout_sec: float,
) -> tuple[list[SourcedConfig], int]:
    """Filter configs using deduplicated async TCP handshake checks."""
    sem = asyncio.Semaphore(20)
    endpoint_cache: dict[tuple[str | None, int | None], bool] = {}

    async def probe(host: str | None, port: int | None) -> bool:
        key = (host, port)
        if key in endpoint_cache:
            return endpoint_cache[key]
        async with sem:
            if key in endpoint_cache:
                return endpoint_cache[key]
            ok = await check_tcp(host, port, timeout=timeout_sec)
            endpoint_cache[key] = ok
            return ok

    unique_endpoints = {(item.config.host, item.config.port) for item in items}
    await asyncio.gather(*(probe(h, p) for h, p in unique_endpoints))

    passed = [item for item in items if endpoint_cache.get((item.config.host, item.config.port), False)]
    failed_count = len(items) - len(passed)
    return passed, failed_count


async def _send_post_with_retry(
    client: TelegramClient,
    entity: Any,
    post: FormattedPost,
) -> int | None:
    """Send a single post, waiting out Telegram's full FloodWaitError cooldown up to MAX_FLOOD_WAIT_SEC."""
    for attempt in range(3):
        try:
            if post.as_document and post.document_content is not None:
                bio = io.BytesIO(post.document_content.encode("utf-8"))
                bio.name = post.document_name or "singbox.json"
                sent = await client.send_file(
                    entity,
                    file=bio,
                    caption=post.text,
                    parse_mode=post.parse_mode,
                )
            else:
                sent = await client.send_message(
                    entity,
                    message=post.text,
                    parse_mode=post.parse_mode,
                    link_preview=False,
                )
            return getattr(sent, "id", None)
        except FloodWaitError as exc:
            wait_s = int(exc.seconds) + 2
            if wait_s > MAX_FLOOD_WAIT_SEC:
                raise RuntimeError(
                    f"FloodWaitError requires {exc.seconds}s (> {MAX_FLOOD_WAIT_SEC}s cap)"
                ) from exc
            print(f"FloodWaitError: sleeping {wait_s}s (attempt {attempt + 1}/3)")
            await asyncio.sleep(wait_s)
    raise RuntimeError("Exceeded retry attempts after FloodWaitError")


def interleave_round_robin(queues: list[tuple[Any, list[Any]]]) -> list[tuple[Any, Any]]:
    """Interleave destination post queues one post per turn to stay under per-channel burst limits."""
    interleaved: list[tuple[Any, Any]] = []
    max_len = max((len(items) for _, items in queues), default=0)
    for idx in range(max_len):
        for owner, items in queues:
            if idx < len(items):
                interleaved.append((owner, items[idx]))
    return interleaved


def process_extracted_payloads(
    source_id: str,
    payloads: list[tuple[str, bytes | None, str | None, float]],
    source_tokens: list[str],
    remove_telegram_from_remark: bool,
) -> tuple[list[SourcedConfig], int]:
    """Pure helper: extract and clean configs from fetched message payloads."""
    cleaned_items: list[SourcedConfig] = []
    invalid_count = 0

    for text, att_bytes, _att_name, msg_ts in payloads:
        combined_texts = [text] if text else []
        if att_bytes:
            try:
                combined_texts.append(att_bytes.decode("utf-8", errors="ignore"))
            except Exception:
                pass

        for chunk in combined_texts:
            for extracted in extract_configs(chunk):
                cleaned = clean_config(
                    extracted,
                    remove_telegram=remove_telegram_from_remark,
                    extra_tokens=source_tokens,
                )
                if cleaned is None:
                    invalid_count += 1
                    continue
                cleaned_items.append(
                    SourcedConfig(source_id=source_id, config=cleaned, msg_timestamp=msg_ts)
                )

    return cleaned_items, invalid_count


def select_configs_for_destination(
    candidates: list[SourcedConfig],
    destination: dict[str, Any],
    sent_hashes: list[str],
    source_identities: dict[str, str] | None = None,
    dedup_against_history: bool = True,
) -> tuple[list[CleanedConfig], int]:
    """Pure helper: prioritize newest configs, skip self-loops, filter by source/protocol, and deduplicate."""
    dest_idents = _dest_identities(destination)
    allowed_sources = {
        str(s).strip() for s in (destination.get("source_ids") or []) if str(s).strip()
    }
    allowed_protocols = {
        str(p).strip().lower()
        for p in (destination.get("allowed_protocols") or [])
        if str(p).strip()
    }

    seen = {h[:DEDUP_HASH_LEN] for h in sent_hashes} if dedup_against_history else set()
    ordered = sorted(candidates, key=lambda c: c.msg_timestamp, reverse=True)
    selected: list[CleanedConfig] = []
    duplicates_skipped = 0

    for item in ordered:
        src_ident = (
            source_identities.get(item.source_id)
            if source_identities
            else None
        ) or _canonical_channel_id(item.source_id)
        if src_ident in dest_idents:
            continue
        if allowed_sources and item.source_id not in allowed_sources:
            continue
        if allowed_protocols and item.config.protocol.lower() not in allowed_protocols:
            continue
        short_hash = item.config.dedup_hash[:DEDUP_HASH_LEN]
        if short_hash in seen:
            duplicates_skipped += 1
            continue
        seen.add(short_hash)
        selected.append(item.config)

    return selected, duplicates_skipped


async def run_forwarder(repo_root: Path, force: bool = False, dry_run: bool = False) -> int:
    """Execute one full check-extract-clean-forward cycle."""
    paths = RepoPaths(repo_root)
    sources_doc, destinations_doc, settings, state, stats = load_all(paths)

    due, reason = is_run_due(settings, state, force=force)
    if not due:
        print(f"Skipping run: {reason}")
        return 0

    api_id_str = os.environ.get("TELEGRAM_API_ID", "").strip()
    api_hash = os.environ.get("TELEGRAM_API_HASH", "").strip()
    session_str = os.environ.get("TELEGRAM_SESSION_STRING", "").strip()

    if not api_id_str or not api_hash or not session_str:
        raise RuntimeError(
            "Missing TELEGRAM_API_ID, TELEGRAM_API_HASH, or TELEGRAM_SESSION_STRING environment variables."
        )

    api_id = int(api_id_str)
    started_at = utc_now()
    errors: list[str] = []

    sources = [s for s in sources_doc.get("sources", []) if s.get("enabled", True)]
    destinations = [
        d for d in destinations_doc.get("destinations", []) if d.get("enabled", True)
    ]

    if not sources or not destinations:
        print("No enabled sources or destinations configured.")
        state["last_check_at"] = started_at.isoformat()
        stats["last_run"] = {
            "started_at": started_at.isoformat(),
            "finished_at": utc_now().isoformat(),
            "status": "idle",
            "reason": "No enabled sources or destinations",
            "found_count": 0,
            "forwarded_count": 0,
            "duplicates_skipped": 0,
            "errors": [],
        }
        save_json(paths.state, state, compact=True)
        save_json(paths.stats, stats)
        return 0

    remove_tg = bool(settings.get("remove_telegram_from_remark", True))
    replace_empty_remark = bool(settings.get("replace_empty_remark_with_dest", False))
    dedup_max = max(100, int(settings.get("dedup_max_entries", 3000)))
    max_posts_dest = max(1, int(settings.get("max_posts_per_destination_run", 12)))
    max_age_hours = max(0, int(settings.get("max_message_age_hours", 48)))
    fallback_resend_enabled = bool(settings.get("fallback_resend_enabled", True))
    fallback_resend_posts = max(1, int(settings.get("fallback_resend_posts", 1)))
    tcp_enabled = bool(settings.get("tcp_check_enabled", False))
    tcp_timeout = float(settings.get("tcp_check_timeout_sec", 2.5))
    delay_sec = max(0.0, float(settings.get("delay_between_messages_sec", 3.0)))

    all_candidates: list[SourcedConfig] = []
    invalid_or_offline = 0
    failed_sources: set[str] = set()

    client = TelegramClient(StringSession(session_str), api_id, api_hash)
    await client.connect()
    try:
        if not await client.is_user_authorized():
            raise RuntimeError("Telegram session string is not authorized or has expired.")

        cursors: dict[str, int] = state.setdefault("source_cursors", {})
        successful_sources = 0
        for source in sources:
            s_key = _source_key(source)
            if not s_key:
                continue
            try:
                payloads, highest_id = await _fetch_source_messages(
                    client,
                    source,
                    cursors.get(s_key),
                    settings,
                    max_age_hours=max_age_hours or None,
                )
                successful_sources += 1
                if highest_id is not None and not dry_run:
                    cursors[s_key] = highest_id

                extracted_items, invalid_cnt = process_extracted_payloads(
                    source_id=s_key,
                    payloads=payloads,
                    source_tokens=_collect_source_tokens(source),
                    remove_telegram_from_remark=remove_tg,
                )
                invalid_or_offline += invalid_cnt
                all_candidates.extend(extracted_items)
                print(
                    f"Source {s_key}: fetched {len(payloads)} new message(s) within {max_age_hours or 'all'}h, extracted {len(extracted_items)} config(s)."
                )
            except ChannelPrivateError as exc:
                failed_sources.add(s_key)
                cause = f" [{exc.__cause__}]" if exc.__cause__ else ""
                err_msg = (
                    f"Source {s_key} error: Telegram API returned CHANNEL_PRIVATE{cause}. "
                    "Verify with the session account in Telegram that it is not banned, "
                    "not limited in @SpamBot, and can view this channel."
                )
                print(err_msg)
                errors.append(err_msg)
            except Exception as exc:
                failed_sources.add(s_key)
                err_msg = f"Source {s_key} error: {exc}"
                print(err_msg)
                errors.append(err_msg)

        if tcp_enabled and all_candidates:
            all_candidates, failed_cnt = await _filter_tcp_reachable(all_candidates, tcp_timeout)
            invalid_or_offline += failed_cnt
            print(f"TCP check: {len(all_candidates)} reachable, {failed_cnt} unreachable skipped.")

        found_count = len(all_candidates)
        forwarded_count = 0
        duplicates_skipped = 0
        sent_hashes_map: dict[str, list[str]] = state.setdefault("sent_hashes", {})
        for k, vals in list(sent_hashes_map.items()):
            sent_hashes_map[k] = [str(h)[:DEDUP_HASH_LEN] for h in vals][-dedup_max:]
        recent_configs: list[dict[str, Any]] = list(stats.get("recent_configs", []))

        source_map = {_source_key(s): s for s in sources if _source_key(s)}
        source_identities = {
            key: _canonical_channel_id(s.get("username") or s.get("id", ""))
            for key, s in source_map.items()
        }
        source_by_identity = {ident: key for key, ident in source_identities.items()}
        fallback_cache: dict[str, list[SourcedConfig]] = {}

        async def load_fallback_configs(source_keys: list[str]) -> list[SourcedConfig]:
            pool: list[SourcedConfig] = []
            for s_key in source_keys:
                if s_key not in fallback_cache:
                    src = source_map.get(s_key)
                    if not src or s_key in failed_sources:
                        fallback_cache[s_key] = []
                    else:
                        try:
                            age_limits = [max_age_hours, None] if max_age_hours > 0 else [None]
                            items: list[SourcedConfig] = []
                            for age_limit in age_limits:
                                fb_payloads, _ = await _fetch_source_messages(
                                    client, src, cursor=None, settings=settings, max_age_hours=age_limit
                                )
                                items, _ = process_extracted_payloads(
                                    source_id=s_key,
                                    payloads=fb_payloads,
                                    source_tokens=_collect_source_tokens(src),
                                    remove_telegram_from_remark=remove_tg,
                                )
                                if items:
                                    break
                            if tcp_enabled and items:
                                items, _ = await _filter_tcp_reachable(items, tcp_timeout)
                            fallback_cache[s_key] = items
                        except Exception as exc:
                            print(f"Source {s_key} fallback fetch error: {exc}")
                            fallback_cache[s_key] = []
                pool.extend(fallback_cache[s_key])
            return pool

        dest_contexts: dict[str, dict[str, Any]] = {}
        send_queues: list[tuple[str, list[FormattedPost]]] = []

        for dest in destinations:
            d_key = _dest_key(dest)
            if not d_key:
                continue
            dest_hashes = sent_hashes_map.setdefault(d_key, [])
            selected, dup_cnt = select_configs_for_destination(
                all_candidates, dest, dest_hashes, source_identities=source_identities
            )
            duplicates_skipped += dup_cnt
            post_limit = max_posts_dest

            if not selected and fallback_resend_enabled:
                allowed_srcs = {
                    str(s).strip() for s in (dest.get("source_ids") or []) if str(s).strip()
                }
                dest_idents = _dest_identities(dest)
                eligible_keys = [
                    k
                    for k in source_map
                    if source_identities[k] not in dest_idents
                    and (not allowed_srcs or k in allowed_srcs)
                ]
                fb_pool = await load_fallback_configs(eligible_keys)
                selected, _ = select_configs_for_destination(
                    fb_pool,
                    dest,
                    [],
                    source_identities=source_identities,
                    dedup_against_history=False,
                )
                post_limit = fallback_resend_posts
                if selected:
                    print(
                        f"Destination {d_key}: 0 new unique configs ({dup_cnt} duplicates skipped); "
                        f"resending latest configs (up to {fallback_resend_posts} fallback post(s))."
                    )

            if not selected:
                print(f"Destination {d_key}: 0 new unique configs ({dup_cnt} duplicates skipped).")
                continue

            posts = format_destination_posts(
                selected,
                dest,
                replace_empty_remark_with_dest=replace_empty_remark,
            )[:post_limit]

            try:
                dest_ref = _normalize_channel_ref(dest.get("username") or dest.get("id", ""))
                dest_entity = await client.get_entity(dest_ref)
            except Exception as exc:
                err_msg = f"Destination {d_key} resolve error: {exc}"
                print(err_msg)
                errors.append(err_msg)
                continue

            dest_contexts[d_key] = {
                "entity": dest_entity,
                "hashes": dest_hashes,
                "hash_set": set(dest_hashes),
                "matching_source_key": source_by_identity.get(_canonical_channel_id(dest_ref)),
                "sent_configs": 0,
                "sent_posts": 0,
                "failed": False,
            }
            send_queues.append((d_key, posts))

        schedule = interleave_round_robin(send_queues)
        for idx, (d_key, post) in enumerate(schedule):
            ctx = dest_contexts[d_key]
            if ctx["failed"]:
                continue
            try:
                if not dry_run:
                    sent_msg_id = await _send_post_with_retry(client, ctx["entity"], post)
                    matching_src = ctx["matching_source_key"]
                    if matching_src and sent_msg_id and sent_msg_id > cursors.get(matching_src, 0):
                        cursors[matching_src] = sent_msg_id
                    if idx < len(schedule) - 1 and delay_sec > 0:
                        await asyncio.sleep(delay_sec)

                ctx["sent_posts"] += 1
                for cfg in post.configs:
                    short_hash = cfg.dedup_hash[:DEDUP_HASH_LEN]
                    if short_hash not in ctx["hash_set"]:
                        ctx["hashes"].append(short_hash)
                        ctx["hash_set"].add(short_hash)
                    ctx["sent_configs"] += 1
                    forwarded_count += 1
                    recent_configs.insert(
                        0,
                        {
                            "protocol": cfg.protocol,
                            "host": cfg.host or "",
                            "port": cfg.port,
                            "destination": d_key,
                            "hash": cfg.dedup_hash[:12],
                            "preview": cfg.cleaned[:180],
                            "sent_at": utc_now().isoformat(),
                        },
                    )
            except Exception as exc:
                err_msg = f"Destination {d_key} send error: {exc}"
                print(err_msg)
                errors.append(err_msg)
                ctx["failed"] = True

        for d_key, ctx in dest_contexts.items():
            if len(ctx["hashes"]) > dedup_max:
                sent_hashes_map[d_key] = ctx["hashes"][-dedup_max:]
            print(
                f"Destination {d_key}: forwarded {ctx['sent_configs']} config(s) in {ctx['sent_posts']} post(s)."
            )
    finally:
        await client.disconnect()

    finished_at = utc_now()
    if not errors:
        status = "success"
    elif successful_sources > 0 or forwarded_count > 0 or found_count > 0:
        status = "partial_error"
    else:
        status = "error"

    run_summary = {
        "started_at": started_at.isoformat(),
        "finished_at": finished_at.isoformat(),
        "status": status,
        "reason": reason,
        "found_count": found_count,
        "forwarded_count": forwarded_count,
        "duplicates_skipped": duplicates_skipped,
        "errors": errors,
    }

    if not dry_run:
        state["last_check_at"] = started_at.isoformat()
        stats["total_found"] = int(stats.get("total_found", 0)) + found_count
        stats["total_forwarded"] = int(stats.get("total_forwarded", 0)) + forwarded_count
        stats["total_duplicates_skipped"] = int(stats.get("total_duplicates_skipped", 0)) + duplicates_skipped
        stats["total_invalid_or_offline_skipped"] = (
            int(stats.get("total_invalid_or_offline_skipped", 0)) + invalid_or_offline
        )
        stats["last_run"] = run_summary

        history = list(stats.get("run_history", []))
        history.insert(0, run_summary)
        stats["run_history"] = history[:30]
        stats["recent_configs"] = recent_configs[:50]

        save_json(paths.state, state, compact=True)
        save_json(paths.stats, stats)

    return 1 if (errors and successful_sources == 0 and forwarded_count == 0 and found_count == 0) else 0
