"""Extract V2Ray URI configs and Sing-box JSON configs from text and attachments."""

from __future__ import annotations

import json
import re
from dataclasses import dataclass
from typing import Any

URI_SCHEMES = (
    "vmess",
    "vless",
    "trojan",
    "ss",
    "ssr",
    "hysteria2",
    "hysteria",
    "hy2",
    "tuic",
    "wireguard",
    "wg",
    "juicity",
    "naive+https",
    "naive+quic",
)

SINGBOX_PROXY_TYPES = {
    "vless",
    "vmess",
    "trojan",
    "shadowsocks",
    "shadowsocksr",
    "hysteria",
    "hysteria2",
    "tuic",
    "wireguard",
    "ssh",
    "http",
    "socks",
    "tor",
    "shadowtls",
}

_SCHEME_ALT = "|".join(re.escape(s) for s in URI_SCHEMES)
_URI_INLINE_RE = re.compile(
    rf"(?i)(?:{_SCHEME_ALT})://[^\s<>\"'`]+"
)
_LINE_START_URI_RE = re.compile(
    rf"(?i)^[\s\-*•]*(?:`)?((?:{_SCHEME_ALT})://[^\r\n<>\"'`]+?)(?:`)?\s*$"
)
_SCHEME_COUNT_RE = re.compile(rf"(?i)(?:{_SCHEME_ALT})://")


@dataclass(frozen=True)
class ExtractedConfig:
    """A single extracted raw configuration."""

    raw: str
    protocol: str
    kind: str  # "uri" or "singbox_json"


def _scheme_of(uri: str) -> str:
    return uri.split("://", 1)[0].lower()


def _is_singbox_proxy_outbound(obj: Any) -> bool:
    if not isinstance(obj, dict):
        return False
    otype = str(obj.get("type", "")).lower()
    if otype not in SINGBOX_PROXY_TYPES:
        return False
    # WireGuard in sing-box may use 'server' or 'local_address'/'peers'
    return any(k in obj for k in ("server", "peers", "server_port", "uuid", "password"))


def _classify_singbox_json(parsed: Any) -> bool:
    """Return True if parsed JSON looks like a Sing-box config or proxy outbound."""
    if isinstance(parsed, dict):
        outbounds = parsed.get("outbounds")
        if isinstance(outbounds, list) and any(
            _is_singbox_proxy_outbound(item) for item in outbounds
        ):
            return True
        if _is_singbox_proxy_outbound(parsed):
            return True
        return False
    if isinstance(parsed, list) and parsed:
        return any(_is_singbox_proxy_outbound(item) for item in parsed)
    return False


def _extract_json_blocks(text: str) -> list[str]:
    """Scan text for valid Sing-box JSON objects or outbound arrays."""
    results: list[str] = []
    decoder = json.JSONDecoder()
    idx = 0
    n = len(text)

    while idx < n:
        ch = text[idx]
        if ch not in "{[":
            idx += 1
            continue
        try:
            parsed, end_idx = decoder.raw_decode(text, idx)
        except json.JSONDecodeError:
            idx += 1
            continue

        if _classify_singbox_json(parsed):
            results.append(json.dumps(parsed, ensure_ascii=False, indent=2))
            idx = end_idx
        else:
            idx += 1

    return results


def _extract_uris(text: str) -> list[str]:
    """Extract V2Ray/Sing-box URI links from text, preserving unencoded line remarks."""
    uris: list[str] = []
    seen_spans: set[str] = set()

    for line in text.splitlines():
        line_stripped = line.strip()
        if not line_stripped:
            continue

        # If a line contains exactly one URI starting at the line, keep the whole line
        # so unencoded spaces inside #remark are preserved.
        if len(_SCHEME_COUNT_RE.findall(line_stripped)) == 1:
            m = _LINE_START_URI_RE.match(line_stripped)
            if m:
                candidate = m.group(1).strip()
                if candidate not in seen_spans:
                    seen_spans.add(candidate)
                    uris.append(candidate)
                continue

        for match in _URI_INLINE_RE.finditer(line_stripped):
            candidate = match.group(0).strip()
            if candidate not in seen_spans:
                seen_spans.add(candidate)
                uris.append(candidate)

    return uris


def extract_configs(text: str) -> list[ExtractedConfig]:
    """Extract both URI configs and Sing-box JSON configs from text."""
    if not text:
        return []

    configs: list[ExtractedConfig] = []

    for json_str in _extract_json_blocks(text):
        configs.append(
            ExtractedConfig(raw=json_str, protocol="singbox", kind="singbox_json")
        )

    for uri in _extract_uris(text):
        configs.append(
            ExtractedConfig(raw=uri, protocol=_scheme_of(uri), kind="uri")
        )

    return configs
