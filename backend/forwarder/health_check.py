"""Optional lightweight TCP reachability check for extracted configs."""

from __future__ import annotations

import asyncio


async def check_tcp(host: str | None, port: int | None, timeout: float = 2.5) -> bool:
    """Return True if a TCP handshake succeeds within `timeout` seconds."""
    if not host or not port:
        return False
    try:
        conn = asyncio.open_connection(host, port)
        reader, writer = await asyncio.wait_for(conn, timeout=timeout)
        writer.close()
        try:
            await writer.wait_closed()
        except Exception:
            pass
        return True
    except Exception:
        return False
