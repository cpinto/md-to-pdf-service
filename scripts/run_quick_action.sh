#!/usr/bin/env bash

set -euo pipefail

APP_SUPPORT_DIR="${HOME}/Library/Application Support/MarkdownToPDFQuickAction"
PYTHON_BIN="${APP_SUPPORT_DIR}/venv/bin/python"
CONVERTER_SCRIPT="${APP_SUPPORT_DIR}/lib/md_to_pdf.py"
RENDERER_BIN="${APP_SUPPORT_DIR}/bin/render-webkit-pdf"
STYLESHEET_PATH="${APP_SUPPORT_DIR}/assets/print.css"

if [[ $# -eq 0 ]]; then
  exit 0
fi

if [[ ! -x "${PYTHON_BIN}" || ! -x "${RENDERER_BIN}" ]]; then
  osascript -e 'display alert "Markdown to PDF is not installed correctly." message "Re-run install.sh from the project folder." as critical'
  exit 1
fi

TMP_STDOUT="$(mktemp)"
TMP_STDERR="$(mktemp)"

cleanup() {
  rm -f "${TMP_STDOUT}" "${TMP_STDERR}"
}

trap cleanup EXIT

if ! "${PYTHON_BIN}" "${CONVERTER_SCRIPT}" \
  --renderer "${RENDERER_BIN}" \
  --css "${STYLESHEET_PATH}" \
  "$@" >"${TMP_STDOUT}" 2>"${TMP_STDERR}"; then
  ERROR_MESSAGE="$(tr '\n' ' ' <"${TMP_STDERR}" | sed 's/"/\\"/g')"
  osascript -e "display alert \"Markdown to PDF failed.\" message \"${ERROR_MESSAGE}\" as critical"
  exit 1
fi

OUTPUTS=()
while IFS= read -r line; do
  [[ -n "${line}" ]] && OUTPUTS+=("${line}")
done < "${TMP_STDOUT}"

if [[ ${#OUTPUTS[@]} -eq 0 ]]; then
  osascript -e 'display alert "Markdown to PDF did not produce an output file." as critical'
  exit 1
fi

if [[ ${#OUTPUTS[@]} -eq 1 ]]; then
  open -a Preview "${OUTPUTS[0]}"
  osascript -e 'display notification "PDF ready in Preview." with title "Markdown to PDF"'
else
  osascript -e "display notification \"Created ${#OUTPUTS[@]} PDFs.\" with title \"Markdown to PDF\""
fi
