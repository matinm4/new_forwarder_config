import asyncio
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path
from types import SimpleNamespace

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "backend"))

from forwarder.telegram_worker import (
    DEDUP_HASH_LEN,
    _fetch_source_messages,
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
            1000.0,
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
    payloads = [("vless://11111111-1111-1111-1111-111111111111@a.example.com:443#NL", None, None, 100.0)]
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

    # Fallback resend ignores sent history while still deduplicating within the batch itself.
    fallback_selected, fb_dups = select_configs_for_destination(
        extracted + extracted, other_dest, [full_hash], dedup_against_history=False
    )
    assert len(fallback_selected) == 1
    assert fb_dups == 1


def test_select_prioritizes_newest_timestamp_across_sources():
    old_items, _ = process_extracted_payloads(
        "src_old",
        [("vless://11111111-1111-1111-1111-111111111111@old.example.com:443#OLD", None, None, 1000.0)],
        [],
        True,
    )
    new_items, _ = process_extracted_payloads(
        "src_new",
        [("vless://22222222-2222-2222-2222-222222222222@new.example.com:443#NEW", None, None, 5000.0)],
        [],
        True,
    )
    selected, _ = select_configs_for_destination(old_items + new_items, {"id": "dest1"}, [])
    assert [c.host for c in selected] == ["new.example.com", "old.example.com"]


def test_fetch_respects_max_age_hours_and_advances_cursor():
    now = datetime.now(timezone.utc)
    fake_msgs = [
        SimpleNamespace(id=10, date=now - timedelta(hours=72), raw_text="old", message="old", document=None),
        SimpleNamespace(id=12, date=now - timedelta(hours=2), raw_text="fresh", message="fresh", document=None),
        SimpleNamespace(id=11, date=now - timedelta(hours=50), raw_text="stale", message="stale", document=None),
    ]

    class FakeClient:
        async def get_entity(self, ref):
            return SimpleNamespace(id=1)

        async def iter_messages(self, entity, **kwargs):
            for m in fake_msgs:
                yield m

    payloads, highest_id = asyncio.run(
        _fetch_source_messages(FakeClient(), {"id": "s1", "username": "@s1"}, None, {}, max_age_hours=48)
    )
    assert highest_id == 12
    assert [p[0] for p in payloads] == ["fresh"]


def test_interleave_round_robin():
    result = interleave_round_robin([("A", [1, 2, 3]), ("B", [10]), ("C", [100, 200])])
    assert result == [("A", 1), ("B", 10), ("C", 100), ("A", 2), ("C", 200), ("A", 3)]
