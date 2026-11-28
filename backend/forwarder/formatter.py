"""Format cleaned configs into Telegram-safe messages with destination footers."""

from __future__ import annotations

from dataclasses import dataclass

from .cleaner import CleanedConfig, apply_destination_remark

TELEGRAM_MAX_MESSAGE_LEN = 4096


@dataclass(frozen=True)
class FormattedPost:
    """A single Telegram post (either text message or document attachment)."""

    text: str
    parse_mode: str | None
    configs: list[CleanedConfig]
    as_document: bool = False
    document_name: str | None = None
    document_content: str | None = None


def _escape_html(value: str) -> str:
    return (
        value.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
    )


def _render_uri_block(uris: list[str], wrap_in_code_block: bool, footer: str) -> str:
    if wrap_in_code_block:
        body = "\n\n".join(f"<code>{_escape_html(u)}</code>" for u in uris)
    else:
        body = "\n".join(_escape_html(u) for u in uris)

    if footer:
        return f"{body}\n\n{_escape_html(footer)}"
    return body


def format_destination_posts(
    configs: list[CleanedConfig],
    destination: dict,
    replace_empty_remark_with_dest: bool = False,
) -> list[FormattedPost]:
    """Batch URI and Sing-box configs into messages respecting Telegram's 4096-char limit."""
    footer = str(destination.get("footer_text", "")).strip()
    wrap_code = bool(destination.get("wrap_in_code_block", True))
    per_message = max(1, int(destination.get("configs_per_message", 5)))
    remark_suffix = str(destination.get("remark_suffix", "")).strip()

    uri_configs = [c for c in configs if c.kind == "uri"]
    json_configs = [c for c in configs if c.kind == "singbox_json"]

    posts: list[FormattedPost] = []

    # Batch URI configs respecting both configs_per_message and TELEGRAM_MAX_MESSAGE_LEN
    current_uris: list[str] = []
    current_objs: list[CleanedConfig] = []

    for cfg in uri_configs:
        final_uri = (
            apply_destination_remark(
                cfg,
                remark_suffix,
                replace_empty_only=replace_empty_remark_with_dest,
            )
            if remark_suffix
            else cfg.cleaned
        )
        candidate_uris = current_uris + [final_uri]
        candidate_text = _render_uri_block(candidate_uris, wrap_code, footer)

        if current_uris and (
            len(candidate_uris) > per_message
            or len(candidate_text) > TELEGRAM_MAX_MESSAGE_LEN
        ):
            posts.append(
                FormattedPost(
                    text=_render_uri_block(current_uris, wrap_code, footer),
                    parse_mode="HTML",
                    configs=list(current_objs),
                )
            )
            current_uris = [final_uri]
            current_objs = [cfg]
        else:
            current_uris.append(final_uri)
            current_objs.append(cfg)

    if current_uris:
        posts.append(
            FormattedPost(
                text=_render_uri_block(current_uris, wrap_code, footer),
                parse_mode="HTML",
                configs=list(current_objs),
            )
        )

    # Sing-box JSON configs: send inline as code block if <= 4096, else as .json file
    for idx, cfg in enumerate(json_configs, start=1):
        escaped_json = _escape_html(cfg.cleaned)
        body = f"<pre><code class=\"language-json\">{escaped_json}</code></pre>"
        text = f"{body}\n\n{_escape_html(footer)}" if footer else body
        if len(text) <= TELEGRAM_MAX_MESSAGE_LEN:
            posts.append(
                FormattedPost(
                    text=text,
                    parse_mode="HTML",
                    configs=[cfg],
                )
            )
        else:
            posts.append(
                FormattedPost(
                    text=footer or "Sing-box configuration",
                    parse_mode=None,
                    configs=[cfg],
                    as_document=True,
                    document_name=f"singbox_{cfg.dedup_hash[:8]}_{idx}.json",
                    document_content=cfg.cleaned,
                )
            )

    return posts
