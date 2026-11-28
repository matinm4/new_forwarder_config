import base64
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from forwarder.cleaner import apply_destination_remark, clean_config, strip_telegram_refs
from forwarder.extractor import ExtractedConfig


def _make_vmess(ps: str, host: str = "1.2.3.4", port: int = 443) -> str:
    payload = {
        "v": "2",
        "ps": ps,
        "add": host,
        "port": str(port),
        "id": "11111111-1111-1111-1111-111111111111",
        "aid": "0",
        "net": "ws",
        "type": "none",
        "host": "cdn.example.com",
        "path": "/ws",
        "tls": "tls",
    }
    b64 = base64.b64encode(json.dumps(payload).encode("utf-8")).decode("ascii")
    return f"vmess://{b64}"


def test_strip_telegram_refs_preserves_country():
    cleaned = strip_telegram_refs("🇩🇪 Germany | @source_chan | https://t.me/mychan", ["source_chan"])
    assert cleaned == "🇩🇪 Germany"


def test_vmess_clean_and_dedup_ignores_remark():
    c1 = clean_config(
        ExtractedConfig(raw=_make_vmess("🇩🇪 DE @chan1"), protocol="vmess", kind="uri"),
        remove_telegram=True,
        extra_tokens=["chan1"],
    )
    c2 = clean_config(
        ExtractedConfig(raw=_make_vmess("🇩🇪 DE https://t.me/chan2"), protocol="vmess", kind="uri"),
        remove_telegram=True,
        extra_tokens=["chan2"],
    )
    assert c1 is not None and c2 is not None
    assert c1.dedup_hash == c2.dedup_hash
    decoded = json.loads(base64.b64decode(c1.cleaned[len("vmess://") :]).decode("utf-8"))
    assert decoded["ps"] == "🇩🇪 DE"


def test_vless_clean_and_destination_remark():
    raw = "vless://11111111-1111-1111-1111-111111111111@v.example.com:443?security=tls#🇺🇸%20USA%20%40old_chan"
    cleaned = clean_config(
        ExtractedConfig(raw=raw, protocol="vless", kind="uri"),
        remove_telegram=True,
        extra_tokens=["old_chan"],
    )
    assert cleaned is not None
    assert "@old_chan" not in cleaned.cleaned
    assert "USA" in cleaned.cleaned
    with_dest = apply_destination_remark(cleaned, "@my_dest")
    assert "@my_dest" in with_dest


def test_singbox_tag_cleanup_updates_selector_refs():
    sb = {
        "outbounds": [
            {
                "type": "vless",
                "tag": "🇩🇪 DE @src_channel",
                "server": "1.2.3.4",
                "server_port": 443,
                "uuid": "abc",
            },
            {
                "type": "selector",
                "tag": "auto",
                "outbounds": ["🇩🇪 DE @src_channel"],
            },
        ]
    }
    cleaned = clean_config(
        ExtractedConfig(raw=json.dumps(sb), protocol="singbox", kind="singbox_json"),
        remove_telegram=True,
        extra_tokens=["src_channel"],
    )
    assert cleaned is not None
    parsed = json.loads(cleaned.cleaned)
    assert parsed["outbounds"][0]["tag"] == "🇩🇪 DE"
    assert parsed["outbounds"][1]["outbounds"] == ["🇩🇪 DE"]
