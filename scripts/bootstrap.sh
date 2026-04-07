#!/usr/bin/env bash

set -euo pipefail

REPO="${MD_TO_PDF_REPO:-cpinto/md-to-pdf-service}"
REF="${MD_TO_PDF_REF:-main}"
ARCHIVE_URL="https://github.com/${REPO}/archive/refs/heads/${REF}.tar.gz"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "${TMP_DIR}"
}

trap cleanup EXIT

if command -v curl >/dev/null 2>&1; then
  curl -fsSL "${ARCHIVE_URL}" -o "${TMP_DIR}/source.tar.gz"
elif command -v wget >/dev/null 2>&1; then
  wget -qO "${TMP_DIR}/source.tar.gz" "${ARCHIVE_URL}"
else
  printf 'Install failed: curl or wget is required.\n' >&2
  exit 1
fi

tar -xzf "${TMP_DIR}/source.tar.gz" -C "${TMP_DIR}"
SOURCE_DIR="$(find "${TMP_DIR}" -mindepth 1 -maxdepth 1 -type d | head -n 1)"

if [[ -z "${SOURCE_DIR}" || ! -x "${SOURCE_DIR}/scripts/install.sh" ]]; then
  printf 'Install failed: could not find installer in downloaded archive.\n' >&2
  exit 1
fi

exec "${SOURCE_DIR}/scripts/install.sh"
