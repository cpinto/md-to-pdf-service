#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SUPPORT_DIR="${HOME}/Library/Application Support/MarkdownToPDFQuickAction"
WORKFLOW_DIR="${HOME}/Library/Services/Convert Markdown to PDF.workflow"

require_command() {
  local command_name="$1"
  local install_hint="$2"

  if ! command -v "${command_name}" >/dev/null 2>&1; then
    printf 'Install failed: %s is required.\n%s\n' "${command_name}" "${install_hint}" >&2
    exit 1
  fi
}

if [[ "$(uname -s)" != "Darwin" ]]; then
  printf 'Install failed: this Quick Action only works on macOS.\n' >&2
  exit 1
fi

require_command python3 'Install Python 3, for example from https://www.python.org/downloads/macos/ or Homebrew.'
require_command swiftc 'Install Xcode Command Line Tools by running: xcode-select --install'
require_command tar 'tar should be available on macOS by default.'

mkdir -p "${APP_SUPPORT_DIR}/bin" "${APP_SUPPORT_DIR}/lib" "${APP_SUPPORT_DIR}/assets" "${HOME}/Library/Services"

python3 -m venv "${APP_SUPPORT_DIR}/venv"
"${APP_SUPPORT_DIR}/venv/bin/pip" install --upgrade pip >/dev/null
"${APP_SUPPORT_DIR}/venv/bin/pip" install -r "${ROOT_DIR}/requirements.txt" >/dev/null

install -m 755 "${ROOT_DIR}/scripts/run_quick_action.sh" "${APP_SUPPORT_DIR}/bin/quick-action-runner"
install -m 644 "${ROOT_DIR}/src/md_to_pdf.py" "${APP_SUPPORT_DIR}/lib/md_to_pdf.py"
install -m 644 "${ROOT_DIR}/assets/print.css" "${APP_SUPPORT_DIR}/assets/print.css"

swiftc \
  -O \
  -framework AppKit \
  -framework WebKit \
  "${ROOT_DIR}/src/render_pdf.swift" \
  -o "${APP_SUPPORT_DIR}/bin/render-webkit-pdf"

rm -rf "${WORKFLOW_DIR}"
mkdir -p "${WORKFLOW_DIR}/Contents"

RUNNER_PATH="${APP_SUPPORT_DIR}/bin/quick-action-runner" \
WORKFLOW_DIR="${WORKFLOW_DIR}" \
python3 <<'PY'
import os
import plistlib
from pathlib import Path

workflow_dir = Path(os.environ["WORKFLOW_DIR"])
runner_path = os.environ["RUNNER_PATH"]

command = f'''set -euo pipefail

exec "{runner_path}" "$@"
'''

document = {
    "actions": [
        {
            "action": {
                "ActionBundlePath": "/System/Library/Automator/Run Shell Script.action",
                "ActionName": "Run Shell Script",
                "ActionParameters": {
                    "CheckedForUserDefaultShell": True,
                    "COMMAND_STRING": command,
                    "inputMethod": 1,
                    "shell": "/bin/bash",
                    "source": "",
                },
                "AMAccepts": {
                    "Container": "List",
                    "Optional": True,
                    "Types": ["com.apple.cocoa.string"],
                },
                "AMActionVersion": "2.0.3",
                "AMApplication": ["Automator"],
                "AMParameterProperties": {
                    "CheckedForUserDefaultShell": {},
                    "COMMAND_STRING": {},
                    "inputMethod": {},
                    "shell": {},
                    "source": {},
                },
                "AMProvides": {
                    "Container": "List",
                    "Types": ["com.apple.cocoa.string"],
                },
                "arguments": {
                    "0": {
                        "default value": 0,
                        "name": "inputMethod",
                        "required": "0",
                        "type": "0",
                        "uuid": "0",
                    },
                    "1": {
                        "default value": False,
                        "name": "CheckedForUserDefaultShell",
                        "required": "0",
                        "type": "0",
                        "uuid": "1",
                    },
                    "2": {
                        "default value": "",
                        "name": "source",
                        "required": "0",
                        "type": "0",
                        "uuid": "2",
                    },
                    "3": {
                        "default value": "",
                        "name": "COMMAND_STRING",
                        "required": "0",
                        "type": "0",
                        "uuid": "3",
                    },
                    "4": {
                        "default value": "/bin/sh",
                        "name": "shell",
                        "required": "0",
                        "type": "0",
                        "uuid": "4",
                    },
                },
                "BundleIdentifier": "com.apple.RunShellScript",
                "CanShowSelectedItemsWhenRun": False,
                "CanShowWhenRun": True,
                "Category": ["AMCategoryUtilities"],
                "CFBundleVersion": "2.0.3",
                "Class Name": "RunShellScriptAction",
                "InputUUID": "4C476FD0-B95D-49B2-910B-DC71F0B94E56",
                "Keywords": ["Shell", "Script", "Command", "Run", "Unix"],
                "OutputUUID": "603DD4EA-BFA1-47A3-B5B4-BE790E0D78B4",
                "UUID": "A6B37D6E-B346-48C9-8358-83A721995D36",
                "UnlocalizedApplications": ["Automator"],
                "location": "309.000000:305.000000",
                "nibPath": "/System/Library/Automator/Run Shell Script.action/Contents/Resources/Base.lproj/main.nib",
                "isViewVisible": 1,
            },
            "isViewVisible": 1,
        }
    ],
    "AMApplicationBuild": "509.1",
    "AMApplicationVersion": "2.10",
    "AMDocumentVersion": "2",
    "connectors": {},
    "workflowMetaData": {
        "applicationBundleID": "com.apple.finder",
        "applicationBundleIDsByPath": {
            "/System/Library/CoreServices/Finder.app": "com.apple.finder",
        },
        "applicationPath": "/System/Library/CoreServices/Finder.app",
        "applicationPaths": ["/System/Library/CoreServices/Finder.app"],
        "inputTypeIdentifier": "com.apple.Automator.fileSystemObject",
        "outputTypeIdentifier": "com.apple.Automator.nothing",
        "presentationMode": 15,
        "processesInput": 0,
        "serviceApplicationBundleID": "com.apple.finder",
        "serviceApplicationPath": "/System/Library/CoreServices/Finder.app",
        "serviceInputTypeIdentifier": "com.apple.Automator.fileSystemObject",
        "serviceOutputTypeIdentifier": "com.apple.Automator.nothing",
        "serviceProcessesInput": 0,
        "systemImageName": "NSTouchBarComposeTemplate",
        "useAutomaticInputType": 0,
        "workflowTypeIdentifier": "com.apple.Automator.servicesMenu",
    },
}

info_plist = {
    "NSServices": [
        {
            "NSBackgroundColorName": "background",
            "NSIconName": "NSTouchBarComposeTemplate",
            "NSMenuItem": {
                "default": "Convert Markdown to PDF",
            },
            "NSMessage": "runWorkflowAsService",
            "NSRequiredContext": {
                "NSApplicationIdentifier": "com.apple.finder",
            },
            "NSSendFileTypes": [
                "net.daringfireball.markdown",
                "net.multimarkdown.text",
            ],
        }
    ]
}

with (workflow_dir / "Contents" / "document.wflow").open("wb") as handle:
    plistlib.dump(document, handle, sort_keys=False)

with (workflow_dir / "Contents" / "Info.plist").open("wb") as handle:
    plistlib.dump(info_plist, handle, sort_keys=False)
PY

touch "${WORKFLOW_DIR}"
killall Finder >/dev/null 2>&1 || true

printf 'Installed Quick Action at %s\n' "${WORKFLOW_DIR}"
printf 'Support files live at %s\n' "${APP_SUPPORT_DIR}"
