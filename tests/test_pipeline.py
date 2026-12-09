import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from forwarder.telegram_worker import (
    DEDUP_HASH_LEN,
    _normalize_channel_ref,
    interleave_round_robin,
    is_run_due,
    process_extracted_payloads,
    select_configs_for_destination,
)


def test_interval_gating():
    now = datetime.now(timezone.utc)
    settings = {"enabled": True, "interval_hours": 3}

    due, _ = is_run_due(settings, {"last_check_at": (now - timedelta(hours=1)).isoformat()})
    assert due is False

    due, _ = is_run_due(settings, {"last_check_at": (now - timedelta(hours=3)).isoformat()})
    assert due is True

    due, _ = is_run_due(settings, {"last_check_at": (now - timedelta(minutes=10)).isoformat()}, force=True)
    assert due is True

    due, _ = is_run_due({"enabled": False, "interval_hours": 3}, {"last_check_at": None}, force=False)
    assert due is False


def test_dedup_and_routing_filters():
    payloads = [
        (
            "vless://11111111-1111-1111-1111-111111111111@a.example.com:443#NL @src1\n"
            "vless://11111111-1111-1111-1111-111111111111@a.example.com:443#NL @other\n"
            "trojan://pass@b.example.com:443#DE",
            None,
            None,
        )
    ]
    extracted, invalid = process_extracted_payloads("src1", payloads, ["src1"], True)
    assert invalid == 0
    assert len(extracted) == 3

    dest_vless_only = {
        "id": "dest1",
        "source_ids": ["src1"],
        "allowed_protocols": ["vless"],
    }
    selected, dup_cnt = select_configs_for_destination(extracted, dest_vless_only, [])
    # One duplicate vless in same batch, one trojan filtered out by allowed_protocols
    assert len(selected) == 1
    assert dup_cnt == 1

    # Second run with previous hash present skips the remaining vless
    selected2, dup_cnt2 = select_configs_for_destination(
        extracted, dest_vless_only, [selected[0].dedup_hash]
    )
    assert len(selected2) == 0
    assert dup_cnt2 == 2


def test_normalize_channel_ref():
    assert _normalize_channel_ref("@ApexConfigVpn") == "@ApexConfigVpn"
    assert _normalize_channel_ref("https://t.me/ApexConfigVpn") == "@ApexConfigVpn"
    assert _normalize_channel_ref("https://t.me/s/ApexConfigVpn/123") == "@ApexConfigVpn"
    assert _normalize_channel_ref("t.me/MyChannel") == "@MyChannel"
    assert _normalize_channel_ref("-1001234567890") == -1001234567890
    assert _normalize_channel_ref("https://t.me/+AbCdEf123") == "https://t.me/+AbCdEf123"


def test_skip_self_loop_and_match_prefix_hashes():
    payloads = [("vless://11111111-1111-1111-1111-111111111111@a.example.com:443#NL", None, None)]
    extracted, _ = process_extracted_payloads("pele_game", payloads, ["pele_game"], True)
    full_hash = extracted[0].config.dedup_hash

    same_dest = {"id": "pele_game", "username": "@pele_game"}
    selected_self, dup_self = select_configs_for_destination(extracted, same_dest, [])
    assert selected_self == []
    assert dup_self == 0

    other_dest = {"id": "other", "username": "@other"}
    # Matches both full legacy 64-char hash and compacted 16-char hash prefix.
    assert select_configs_for_destination(extracted, other_dest, [full_hash])[0] == []
    assert select_configs_for_destination(extracted, other_dest, [full_hash[:DEDUP_HASH_LEN]])[0] == []


def test_interleave_round_robin():
    result = interleave_round_robin([("A", [1, 2, 3]), ("B", [10]), ("C", [100, 200])])
    assert result == [("A", 1), ("B", 10), ("C", 100), ("A", 2), ("C", 200), ("A", 3)]
