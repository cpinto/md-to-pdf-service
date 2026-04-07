#!/usr/bin/env python3

from __future__ import annotations

import argparse
import html
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from markdown_it import MarkdownIt
from mdit_py_plugins.footnote import footnote_plugin
from mdit_py_plugins.front_matter import front_matter_plugin
from mdit_py_plugins.tasklists import tasklists_plugin
from pygments import highlight
from pygments.formatters import HtmlFormatter
from pygments.lexers import TextLexer, get_lexer_by_name
from pygments.util import ClassNotFound

PYGMENTS_STYLE = "xcode"


def build_markdown_engine() -> MarkdownIt:
    engine = MarkdownIt(
        "gfm-like",
        {
            "breaks": False,
            "html": True,
            "linkify": True,
            "typographer": True,
        },
    )
    engine.use(front_matter_plugin)
    engine.use(footnote_plugin)
    engine.use(tasklists_plugin, enabled=True)

    default_fence = engine.renderer.rules.get("fence")

    def render_fence(tokens, idx, options, env):
        token = tokens[idx]
        info = token.info.strip().split(maxsplit=1)
        language = info[0] if info else ""

        try:
            lexer = get_lexer_by_name(language, stripall=False) if language else TextLexer()
        except ClassNotFound:
            lexer = TextLexer()

        formatter = HtmlFormatter(style=PYGMENTS_STYLE, cssclass="codehilite")
        highlighted = highlight(token.content, lexer, formatter)
        if highlighted:
            return highlighted

        if default_fence is None:
            escaped = html.escape(token.content)
            return f"<pre><code>{escaped}</code></pre>\n"
        return default_fence(tokens, idx, options, env)

    engine.renderer.rules["fence"] = render_fence
    return engine


def parse_front_matter(raw_markdown: str) -> tuple[dict[str, str], str]:
    if not raw_markdown.startswith("---\n"):
        return {}, raw_markdown

    match = re.match(r"^---\n(.*?)\n---\n?", raw_markdown, flags=re.DOTALL)
    if not match:
        return {}, raw_markdown

    metadata: dict[str, str] = {}
    for line in match.group(1).splitlines():
        if ":" not in line:
            continue
        key, value = line.split(":", 1)
        metadata[key.strip().lower()] = value.strip().strip("\"'")

    return metadata, raw_markdown[match.end() :]


def extract_title(body_markdown: str, source_path: Path, metadata: dict[str, str]) -> str:
    if metadata.get("title"):
        return metadata["title"]

    engine = MarkdownIt("commonmark")
    tokens = engine.parse(body_markdown)

    for index, token in enumerate(tokens):
        if token.type != "heading_open" or token.tag != "h1":
            continue
        if index + 1 >= len(tokens):
            continue
        inline = tokens[index + 1]
        if inline.type == "inline" and inline.content.strip():
            return inline.content.strip()

    return source_path.stem.replace("-", " ").replace("_", " ").strip() or source_path.name


def ensure_trailing_slash(uri: str) -> str:
    return uri if uri.endswith("/") else f"{uri}/"


def build_html_document(markdown_path: Path, body_html: str, title: str, stylesheet: str) -> str:
    pygments_css = HtmlFormatter(style=PYGMENTS_STYLE, cssclass="codehilite").get_style_defs(".codehilite")
    base_uri = ensure_trailing_slash(markdown_path.parent.resolve().as_uri())
    safe_title = html.escape(title)

    return f"""<!DOCTYPE html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>{safe_title}</title>
    <base href="{base_uri}" />
    <style>
{pygments_css}
    </style>
    <style>
{stylesheet}
    </style>
  </head>
  <body>
    <main>
{body_html}
    </main>
  </body>
</html>
"""


def render_pdf(markdown_path: Path, renderer: Path, stylesheet_path: Path) -> Path:
    raw_markdown = markdown_path.read_text(encoding="utf-8")
    metadata, body_markdown = parse_front_matter(raw_markdown)
    title = extract_title(body_markdown, markdown_path, metadata)
    engine = build_markdown_engine()
    body_html = engine.render(body_markdown)
    stylesheet = stylesheet_path.read_text(encoding="utf-8")
    html_document = build_html_document(markdown_path, body_html, title, stylesheet)
    output_path = markdown_path.with_suffix(".pdf")

    with tempfile.TemporaryDirectory(prefix="md-to-pdf-") as temp_dir:
        html_path = Path(temp_dir) / f"{markdown_path.stem}.html"
        html_path.write_text(html_document, encoding="utf-8")
        completed = subprocess.run(
            [str(renderer), str(html_path), str(output_path)],
            text=True,
            capture_output=True,
        )

    if completed.returncode != 0:
        raise RuntimeError(completed.stderr.strip() or "The WebKit PDF renderer failed.")

    return output_path


def validate_markdown_paths(paths: list[str]) -> list[Path]:
    markdown_paths: list[Path] = []

    for candidate in paths:
        path = Path(candidate).expanduser().resolve()
        if not path.is_file():
            raise FileNotFoundError(f"Missing file: {path}")
        if path.suffix.lower() not in {".md", ".markdown", ".mdown", ".mkd"}:
            raise ValueError(f"Not a Markdown file: {path}")
        markdown_paths.append(path)

    return markdown_paths


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Render Markdown files to styled PDFs.")
    parser.add_argument("markdown_files", nargs="+", help="Markdown files to render.")
    parser.add_argument("--renderer", required=True, help="Path to the native PDF renderer binary.")
    parser.add_argument("--css", required=True, help="Path to the print stylesheet.")
    return parser.parse_args()


def main() -> int:
    args = parse_args()

    try:
        markdown_paths = validate_markdown_paths(args.markdown_files)
        renderer_path = Path(args.renderer).expanduser().resolve()
        stylesheet_path = Path(args.css).expanduser().resolve()

        if not renderer_path.is_file():
            raise FileNotFoundError(f"Missing renderer binary: {renderer_path}")
        if not stylesheet_path.is_file():
            raise FileNotFoundError(f"Missing stylesheet: {stylesheet_path}")

        rendered_files: list[Path] = []
        for markdown_path in markdown_paths:
            rendered_files.append(render_pdf(markdown_path, renderer_path, stylesheet_path))

        for pdf_path in rendered_files:
            print(pdf_path)
        return 0
    except Exception as exc:  # noqa: BLE001
        print(f"md-to-pdf: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
