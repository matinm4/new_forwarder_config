"""Clean Telegram references from remarks/tags and normalize configs for deduplication."""

from __future__ import annotations

import base64
import hashlib
import json
import re
from dataclasses import dataclass
from typing import Any
from urllib.parse import quote, unquote, urlsplit

from .extractor import ExtractedConfig

# Matches Telegram links (https://t.me/..., t.me/..., telegram.me/...) and @usernames
_TG_URL_RE = re.compile(
    r"(?i)(?:https?://)?(?:t\.me|telegram\.me|telegram\.dog)/[A-Za-z0-9_+/\-]+"
)
_TG_HANDLE_RE = re.compile(r"(?i)(?<![A-Za-z0-9_.])@[A-Za-z0-9_]{3,}")
_MULTI_SEP_RE = re.compile(r"\s*[|•·]+\s*(?:[|•·]+\s*)+")
_MULTI_SPACE_RE = re.compile(r"\s{2,}")
_EDGE_JUNK = " \t\r\n|-_:;/•·—–,"


@dataclass(frozen=True)
class CleanedConfig:
    """Cleaned configuration ready for deduplication and formatting."""

    cleaned: str
    protocol: str
    kind: str
    dedup_hash: str
    host: str | None
    port: int | None


def strip_telegram_refs(text: str, extra_tokens: list[str] | None = None) -> str:
    """Remove Telegram URLs, @handles, and optional source channel tokens from text."""
    if not text:
        return ""

    result = _TG_URL_RE.sub(" ", text)
    result = _TG_HANDLE_RE.sub(" ", result)

    if extra_tokens:
        for token in extra_tokens:
            clean_tok = token.strip().lstrip("@")
            if len(clean_tok) >= 3:
                result = re.sub(
                    rf"(?i)(?<![A-Za-z0-9_]){re.escape(clean_tok)}(?![A-Za-z0-9_])",
                    " ",
                    result,
                )

    result = _MULTI_SEP_RE.sub(" | ", result)
    result = _MULTI_SPACE_RE.sub(" ", result)
    return result.strip(_EDGE_JUNK)


def _decode_base64_str(payload: str) -> str | None:
    s = payload.strip()
    if not s:
        return None
    pad = (-len(s)) % 4
    s_padded = s + ("=" * pad)
    for decoder in (base64.b64decode, base64.urlsafe_b64decode):
        try:
            raw_bytes = decoder(s_padded.encode("ascii"))
            return raw_bytes.decode("utf-8")
        except Exception:
            continue
    return None


def _encode_base64_str(text: str) -> str:
    return base64.b64encode(text.encode("utf-8")).decode("ascii")


def _sha256(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()


def _parse_int_port(value: Any) -> int | None:
    try:
        port = int(value)
        return port if 1 <= port <= 65535 else None
    except (TypeError, ValueError):
        return None


def _extract_host_port_from_uri(base_uri: str) -> tuple[str | None, int | None]:
    try:
        parts = urlsplit(base_uri)
        if parts.hostname:
            return parts.hostname, parts.port
    except Exception:
        pass

    # Fallback for base64-encoded ss://... where urlsplit might fail
    if base_uri.lower().startswith("ss://"):
        body = base_uri[5:]
        if "@" in body:
            host_part = body.rsplit("@", 1)[1].split("?", 1)[0]
            if ":" in host_part:
                host, _, port_str = host_part.rpartition(":")
                return host.strip("[]"), _parse_int_port(port_str)
        else:
            decoded = _decode_base64_str(body.split("?", 1)[0])
            if decoded and "@" in decoded:
                host_part = decoded.rsplit("@", 1)[1]
                if ":" in host_part:
                    host, _, port_str = host_part.rpartition(":")
                    return host.strip("[]"), _parse_int_port(port_str)
    return None, None


def _clean_vmess(
    raw: str,
    remove_telegram: bool,
    extra_tokens: list[str] | None,
) -> CleanedConfig | None:
    payload = raw[len("vmess://") :]
    # Some vmess links accidentally append #remark outside the base64
    base_b64 = payload.split("#", 1)[0]
    decoded = _decode_base64_str(base_b64)
    if not decoded:
        return None

    try:
        data = json.loads(decoded)
    except json.JSONDecodeError:
        return None
    if not isinstance(data, dict):
        return None

    host = str(data.get("add", "")).strip() or None
    port = _parse_int_port(data.get("port"))
    if not host or not port:
        return None

    canonical = {k: v for k, v in data.items() if k != "ps"}
    dedup_hash = _sha256(
        "vmess://" + json.dumps(canonical, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
    )

    if remove_telegram and "ps" in data:
        cleaned_ps = strip_telegram_refs(str(data.get("ps", "")), extra_tokens)
        data["ps"] = cleaned_ps

    encoded = _encode_base64_str(
        json.dumps(data, ensure_ascii=False, separators=(",", ":"))
    )
    return CleanedConfig(
        cleaned=f"vmess://{encoded}",
        protocol="vmess",
        kind="uri",
        dedup_hash=dedup_hash,
        host=host,
        port=port,
    )


def _clean_standard_uri(
    raw: str,
    protocol: str,
    remove_telegram: bool,
    extra_tokens: list[str] | None,
) -> CleanedConfig | None:
    if "#" in raw:
        base_uri, raw_fragment = raw.split("#", 1)
    else:
        base_uri, raw_fragment = raw, ""

    base_uri = base_uri.strip()
    if "://" not in base_uri or len(base_uri.split("://", 1)[1]) < 3:
        return None

    host, port = _extract_host_port_from_uri(base_uri)
    # Normalize scheme to lowercase for dedup hashing
    scheme, rest = base_uri.split("://", 1)
    dedup_hash = _sha256(f"{scheme.lower()}://{rest}")

    if remove_telegram:
        decoded_frag = unquote(raw_fragment)
        cleaned_frag = strip_telegram_refs(decoded_frag, extra_tokens)
    else:
        cleaned_frag = unquote(raw_fragment).strip()

    if cleaned_frag:
        encoded_frag = quote(cleaned_frag, safe="-_.:/|()[]@")
        cleaned_uri = f"{base_uri}#{encoded_frag}"
    else:
        cleaned_uri = base_uri

    return CleanedConfig(
        cleaned=cleaned_uri,
        protocol=protocol,
        kind="uri",
        dedup_hash=dedup_hash,
        host=host,
        port=port,
    )


def _clean_singbox_outbound_tags(
    obj: Any,
    remove_telegram: bool,
    extra_tokens: list[str] | None,
) -> tuple[Any, str, str | None, int | None]:
    """Clean outbound tags in a Sing-box JSON structure and return canonical dedup hash."""
    host: str | None = None
    port: int | None = None
    proxy_canonical_list: list[dict[str, Any]] = []

    def process_outbound_list(outbounds: list[Any]) -> list[Any]:
        nonlocal host, port
        tag_map: dict[str, str] = {}
        updated: list[Any] = []

        for item in outbounds:
            if not isinstance(item, dict):
                updated.append(item)
                continue
            item_copy = dict(item)
            old_tag = str(item_copy.get("tag", ""))
            if remove_telegram and old_tag:
                new_tag = strip_telegram_refs(old_tag, extra_tokens) or f"{item_copy.get('type', 'proxy')}-node"
                if old_tag != new_tag:
                    tag_map[old_tag] = new_tag
                item_copy["tag"] = new_tag

            otype = str(item_copy.get("type", "")).lower()
            if otype not in {"direct", "block", "dns", "selector", "urltest"}:
                if host is None and item_copy.get("server"):
                    host = str(item_copy["server"])
                    port = _parse_int_port(item_copy.get("server_port"))
                canon = {k: v for k, v in item_copy.items() if k != "tag"}
                proxy_canonical_list.append(canon)
            updated.append(item_copy)

        if tag_map:
            for item in updated:
                if isinstance(item, dict) and isinstance(item.get("outbounds"), list):
                    item["outbounds"] = [
                        tag_map.get(str(ref), ref) for ref in item["outbounds"]
                    ]
        return updated

    data = json.loads(json.dumps(obj))  # deep copy
    if isinstance(data, dict) and isinstance(data.get("outbounds"), list):
        data["outbounds"] = process_outbound_list(data["outbounds"])
    elif isinstance(data, list):
        data = process_outbound_list(data)
    elif isinstance(data, dict):
        if remove_telegram and "tag" in data:
            data["tag"] = strip_telegram_refs(str(data["tag"]), extra_tokens) or str(
                data.get("type", "proxy")
            )
        if data.get("server"):
            host = str(data["server"])
            port = _parse_int_port(data.get("server_port"))
        proxy_canonical_list.append({k: v for k, v in data.items() if k != "tag"})

    dedup_hash = _sha256(
        "singbox://"
        + json.dumps(proxy_canonical_list, sort_keys=True, separators=(",", ":"), ensure_ascii=False)
    )
    return data, dedup_hash, host, port


def clean_config(
    item: ExtractedConfig,
    remove_telegram: bool = True,
    extra_tokens: list[str] | None = None,
) -> CleanedConfig | None:
    """Clean Telegram refs from a config and compute its normalized dedup hash."""
    if item.kind == "singbox_json":
        try:
            parsed = json.loads(item.raw)
        except json.JSONDecodeError:
            return None
        cleaned_obj, dedup_hash, host, port = _clean_singbox_outbound_tags(
            parsed, remove_telegram, extra_tokens
        )
        return CleanedConfig(
            cleaned=json.dumps(cleaned_obj, ensure_ascii=False, indent=2),
            protocol="singbox",
            kind="singbox_json",
            dedup_hash=dedup_hash,
            host=host,
            port=port,
        )

    if item.protocol == "vmess":
        return _clean_vmess(item.raw, remove_telegram, extra_tokens)

    return _clean_standard_uri(item.raw, item.protocol, remove_telegram, extra_tokens)


def apply_destination_remark(
    cleaned: CleanedConfig,
    remark_suffix: str,
    replace_empty_only: bool = False,
) -> str:
    """Optionally add destination tag/remark to a cleaned URI or Sing-box config."""
    suffix = remark_suffix.strip()
    if not suffix or cleaned.kind != "uri":
        return cleaned.cleaned

    if cleaned.protocol == "vmess":
        raw_b64 = cleaned.cleaned[len("vmess://") :]
        decoded = _decode_base64_str(raw_b64)
        if not decoded:
            return cleaned.cleaned
        try:
            data = json.loads(decoded)
        except json.JSONDecodeError:
            return cleaned.cleaned
        current_ps = str(data.get("ps", "")).strip()
        if not current_ps:
            data["ps"] = suffix
        elif not replace_empty_only and suffix not in current_ps:
            data["ps"] = f"{current_ps} | {suffix}"
        return "vmess://" + _encode_base64_str(
            json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        )

    if "#" in cleaned.cleaned:
        base_uri, frag = cleaned.cleaned.split("#", 1)
        current_frag = unquote(frag).strip()
    else:
        base_uri, current_frag = cleaned.cleaned, ""

    if not current_frag:
        new_frag = suffix
    elif not replace_empty_only and suffix not in current_frag:
        new_frag = f"{current_frag} | {suffix}"
    else:
        new_frag = current_frag

    return f"{base_uri}#{quote(new_frag, safe='-_.:/|()[]@')}"
