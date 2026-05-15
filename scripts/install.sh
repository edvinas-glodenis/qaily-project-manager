#!/usr/bin/env bash
# install.sh — Install Qaily Project Manager into a target Cursor project.
#
# Usage:
#   ./scripts/install.sh <target-project-dir> [--symlink] [--force]
#
# Default mode is copy. Pass --symlink to link the skill + command to this
# repo (live updates) instead. --force overwrites an existing skill/command
# at the target path. The installer never touches an existing .linear/config.json
# or any existing working PRD. Seeded config.example.json and prds/_template.md
# are removed by the agent after first bootstrap (WORKFLOWS.md §1 step 10).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

mode="copy"
force="no"
target=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --symlink) mode="symlink"; shift ;;
    --force)   force="yes"; shift ;;
    -h|--help)
      sed -n '/^# install\.sh/,/^# or any existing PRD file\./p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    --) shift; break ;;
    -*)
      echo "Unknown flag: $1" >&2
      exit 2
      ;;
    *)
      if [[ -z "${target}" ]]; then
        target="$1"
      else
        echo "Unexpected positional arg: $1" >&2
        exit 2
      fi
      shift
      ;;
  esac
done

if [[ -z "${target}" ]]; then
  echo "Usage: $0 <target-project-dir> [--symlink] [--force]" >&2
  exit 2
fi

if [[ ! -d "${target}" ]]; then
  echo "Target directory does not exist: ${target}" >&2
  exit 1
fi

target="$(cd "${target}" && pwd)"

echo "Repo:   ${REPO_ROOT}"
echo "Target: ${target}"
echo "Mode:   ${mode}"
echo

install_path() {
  local src="$1"
  local dest="$2"
  local kind="$3"  # "dir" or "file"

  if [[ -e "${dest}" || -L "${dest}" ]]; then
    if [[ "${force}" != "yes" ]]; then
      echo "  skip (exists): ${dest}"
      return 0
    fi
    echo "  remove existing: ${dest}"
    rm -rf "${dest}"
  fi

  mkdir -p "$(dirname "${dest}")"

  if [[ "${mode}" == "symlink" ]]; then
    ln -s "${src}" "${dest}"
    echo "  symlink: ${dest} -> ${src}"
  else
    if [[ "${kind}" == "dir" ]]; then
      cp -R "${src}" "${dest}"
    else
      cp "${src}" "${dest}"
    fi
    echo "  copy:    ${dest}"
  fi
}

seed_if_missing() {
  local src="$1"
  local dest="$2"
  local kind="$3"

  if [[ -e "${dest}" ]]; then
    echo "  keep (already present): ${dest}"
    return 0
  fi

  mkdir -p "$(dirname "${dest}")"
  if [[ "${kind}" == "dir" ]]; then
    cp -R "${src}" "${dest}"
  else
    cp "${src}" "${dest}"
  fi
  echo "  seed:    ${dest}"
}

echo "[1/3] Skill"
install_path \
  "${REPO_ROOT}/.cursor/skills/linear-mcp-memory" \
  "${target}/.cursor/skills/linear-mcp-memory" \
  "dir"

echo "[2/3] Command"
install_path \
  "${REPO_ROOT}/.cursor/commands/continue.md" \
  "${target}/.cursor/commands/continue.md" \
  "file"

echo "[3/3] .linear/ scaffolding (seed-only; agent removes after first bootstrap)"
seed_if_missing \
  "${REPO_ROOT}/examples/.linear/config.example.json" \
  "${target}/.linear/config.example.json" \
  "file"

seed_if_missing \
  "${REPO_ROOT}/examples/.linear/prds/_template.md" \
  "${target}/.linear/prds/_template.md" \
  "file"

echo
echo "Done. Next:"
echo "  1. Open ${target} in Cursor."
echo "  2. Run /continue or ask the agent to bootstrap Linear memory."
echo "  3. The agent will create .linear/config.json on first bootstrap."
echo "  4. After first bootstrap, seeded config.example.json and prds/_template.md are deleted."
