# Markdown to PDF Quick Action

A macOS Finder Quick Action that converts Markdown files into clean, readable PDFs.

The document style is intentionally simple: sans-serif headings, serif body text, neutral colors, and print-friendly code blocks. No browser dependency, no Pandoc dependency, and no manual Automator setup.

## Install

Fastest install:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/cpinto/md-to-pdf-service/main/scripts/bootstrap.sh)"
```

That command downloads the latest project archive, installs the renderer, and registers the Finder Quick Action.

If you prefer cloning the repo:

```bash
git clone https://github.com/cpinto/md-to-pdf-service.git
cd md-to-pdf-service
./scripts/install.sh
```

The installer adds:

- `~/Library/Services/Convert Markdown to PDF.workflow`
- `~/Library/Application Support/MarkdownToPDFQuickAction`

It also restarts Finder so the Quick Action appears immediately.

## Requirements

- macOS
- Python 3
- Xcode Command Line Tools, for the native Swift/WebKit PDF renderer

If the Swift compiler is missing, run:

```bash
xcode-select --install
```

Then rerun the installer.

## Use

In Finder:

1. Right-click a `.md` file.
2. Choose `Quick Actions`.
3. Click `Convert Markdown to PDF`.

The PDF is written next to the source file as `filename.pdf`. When converting one file, the result opens in Preview automatically.

## What It Supports

- headings, paragraphs, lists, links, and blockquotes
- fenced code blocks with syntax highlighting
- tables
- task lists
- footnotes
- inline HTML supported by `markdown-it-py`
- relative image links

## How It Works

The Quick Action is an Automator workflow that receives selected Markdown files from Finder and calls a small local runner script.

The runner:

1. Converts Markdown to HTML with `markdown-it-py`.
2. Applies the bundled print stylesheet.
3. Renders the HTML to PDF using a native Swift/WebKit binary.

This avoids heavy dependencies like Chrome, Pandoc, and wkhtmltopdf.

## Update

Run the same install command again:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/cpinto/md-to-pdf-service/main/scripts/bootstrap.sh)"
```

## Uninstall

```bash
rm -rf "$HOME/Library/Services/Convert Markdown to PDF.workflow"
rm -rf "$HOME/Library/Application Support/MarkdownToPDFQuickAction"
killall Finder
```

## License

MIT
