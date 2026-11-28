import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from forwarder.extractor import extract_configs


def test_extract_multiple_uri_schemes():
    text = """
    Here are new configs from @source_chan:
    vless://11111111-1111-1111-1111-111111111111@example.com:443?type=ws&security=tls#🇩🇪 Germany @source_chan
    `trojan://secret@tr.example.com:443?sni=tr.example.com#TR | t.me/source_chan`
    hy2://pass@hy.example.com:8443?sni=hy.example.com#HY2_Node
    """
    items = extract_configs(text)
    protocols = [c.protocol for c in items]
    assert protocols == ["vless", "trojan", "hy2"]
    assert "🇩🇪 Germany @source_chan" in items[0].raw
    assert items[1].raw.startswith("trojan://")
    assert not items[1].raw.endswith("`")


def test_extract_singbox_json_block():
    singbox_obj = {
        "outbounds": [
            {
                "type": "vless",
                "tag": "Node @source_chan",
                "server": "1.2.3.4",
                "server_port": 443,
                "uuid": "11111111-1111-1111-1111-111111111111",
            },
            {
                "type": "selector",
                "tag": "proxy",
                "outbounds": ["Node @source_chan"],
            },
        ]
    }
    text = f"Sing-box config:\n{json.dumps(singbox_obj, indent=2)}\nJoin @source_chan"
    items = extract_configs(text)
    assert len(items) == 1
    assert items[0].kind == "singbox_json"
    assert items[0].protocol == "singbox"
