#!/usr/bin/env bash
# nix-agency deploy CLI.
#
# Store paths for each harness's rendered tree are injected as env vars by the
# Nix wrapper: CLAUDE_TREE, CODEX_TREE, GROK_TREE. Each tree mirrors the layout
# that should appear under $HOME (e.g. .claude/skills/<n>/SKILL.md).

set -euo pipefail

HARNESSES=(claude codex grok)
DEST="${AGENCY_DEST:-$HOME}"

tree_for() {
  case "$1" in
    claude) printf '%s' "${CLAUDE_TREE:-}" ;;
    codex)  printf '%s' "${CODEX_TREE:-}" ;;
    grok)   printf '%s' "${GROK_TREE:-}" ;;
    *) echo "agency: unknown harness '$1'" >&2; return 1 ;;
  esac
}

# Emit the relative paths of every file in a harness tree.
files_in() {
  local t="$1"
  [ -d "$t" ] || return 0
  ( cd "$t" && find . -type f -printf '%P\n' | sort )
}

usage() {
  cat <<'EOF'
agency — deploy skills across coding harnesses

Usage:
  agency list                       List rendered files per harness
  agency status                     Show what is currently installed in $HOME
  agency deploy [opts] [targets]    Install skills into $HOME

Targets:  claude | codex | grok | all   (default: all)

Deploy options:
  --link       Symlink into $HOME (default; edits require a rebuild)
  --copy       Copy files (writable, good for local hacking)
  --dry-run    Print actions without touching the filesystem

Env:
  AGENCY_DEST  Override install root (default: $HOME)
EOF
}

cmd_list() {
  for h in "${HARNESSES[@]}"; do
    echo "# $h"
    files_in "$(tree_for "$h")" | sed 's/^/  /'
  done
}

cmd_status() {
  for h in "${HARNESSES[@]}"; do
    echo "# $h"
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      local dst="$DEST/$rel"
      if [ -L "$dst" ]; then
        echo "  linked  $rel -> $(readlink "$dst")"
      elif [ -e "$dst" ]; then
        echo "  file    $rel"
      else
        echo "  missing $rel"
      fi
    done < <(files_in "$(tree_for "$h")")
  done
}

cmd_deploy() {
  local mode=link dry=0
  local targets=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --link) mode=link ;;
      --copy) mode=copy ;;
      --dry-run) dry=1 ;;
      all) targets=("${HARNESSES[@]}") ;;
      claude|codex|grok) targets+=("$1") ;;
      -h|--help) usage; return 0 ;;
      *) echo "agency: unknown deploy arg '$1'" >&2; return 1 ;;
    esac
    shift
  done
  [ ${#targets[@]} -eq 0 ] && targets=("${HARNESSES[@]}")

  local h t rel src dst
  for h in "${targets[@]}"; do
    t="$(tree_for "$h")"
    [ -d "$t" ] || { echo "agency: no tree for '$h' (nothing rendered)"; continue; }
    while IFS= read -r rel; do
      [ -n "$rel" ] || continue
      src="$t/$rel"
      dst="$DEST/$rel"
      if [ "$dry" = 1 ]; then
        echo "[$h] $mode  $dst"
        continue
      fi
      mkdir -p "$(dirname "$dst")"
      if [ "$mode" = copy ]; then
        install -m 0644 "$src" "$dst"
      else
        ln -sfn "$src" "$dst"
      fi
      echo "[$h] $dst"
    done < <(files_in "$t")
  done
}

main() {
  local cmd="${1:-list}"
  shift || true
  case "$cmd" in
    list) cmd_list "$@" ;;
    status) cmd_status "$@" ;;
    deploy) cmd_deploy "$@" ;;
    -h|--help|help) usage ;;
    *) echo "agency: unknown command '$cmd'" >&2; usage; return 1 ;;
  esac
}

main "$@"
