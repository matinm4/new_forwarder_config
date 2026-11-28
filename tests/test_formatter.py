import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from forwarder.cleaner import CleanedConfig
from forwarder.formatter import TELEGRAM_MAX_MESSAGE_LEN, format_destination_posts


def test_format_batches_and_appends_footer():
    configs = [
        CleanedConfig(
            cleaned=f"vless://uuid-{i}@host{i}.example.com:443#Node{i}",
            protocol="vless",
            kind="uri",
            dedup_hash=f"hash{i}",
            host=f"host{i}.example.com",
            port=443,
        )
        for i in range(7)
    ]
    dest = {
        "footer_text": "🚀 Fast Configs\n@my_channel",
        "wrap_in_code_block": True,
        "configs_per_message": 3,
        "remark_suffix": "@my_channel",
    }
    posts = format_destination_posts(configs, dest)
    assert len(posts) == 3
    assert len(posts[0].configs) == 3
    assert len(posts[1].configs) == 3
    assert len(posts[2].configs) == 1
    for post in posts:
        assert "🚀 Fast Configs" in post.text
        assert "@my_channel" in post.text
        assert "<code>" in post.text
        assert len(post.text) <= TELEGRAM_MAX_MESSAGE_LEN


def test_oversized_singbox_falls_back_to_document():
    big_singbox = json.dumps(
        {
            "outbounds": [
                {"type": "vless", "tag": f"n{i}", "server": "example.com", "server_port": 443, "uuid": "x" * 60}
                for i in range(40)
            ]
        },
        indent=2,
    )
    cfg = CleanedConfig(
        cleaned=big_singbox,
        protocol="singbox",
        kind="singbox_json",
        dedup_hash="abcdef123456",
        host="example.com",
        port=443,
    )
    posts = format_destination_posts([cfg], {"footer_text": "@my_channel"})
    assert len(posts) == 1
    assert posts[0].as_document is True
    assert posts[0].document_name is not None and posts[0].document_name.endswith(".json")
