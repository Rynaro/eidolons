#!/usr/bin/env bash
# Esuna owns filtering, history, backups and the host hook formats. Keep
# setup separate from both agent sync and the routing harness.
set -euo pipefail

usage() {
  cat <<'EOF'
eidolons esuna — optional shell output filtering

Usage:
  eidolons esuna install [--dry-run]
  eidolons esuna run [--] <tool or Esuna command> [args...]
  eidolons esuna enable  --host HOST [--dry-run]
  eidolons esuna enable  --host codex --workspace-storage [--dry-run]
  eidolons esuna disable --host HOST [--dry-run]
  eidolons esuna check   --host HOST [--json]

Install builds a pinned Rynaro/esuna revision in Cargo's install root.
Include Cargo's bin directory (usually ~/.cargo/bin) on the host's PATH.
If esuna is already on PATH, you can use it directly.

  eidolons esuna run git status
  eidolons esuna run recall "$raw_path" --lines 10:30
  eidolons esuna run gain --since 7d

Run hook commands from the project root. Select one of claude-code,
codex, cursor (also grok or grok-build), or opencode.
Preview settings changes with --dry-run. Check inspects local configuration
only. Codex rewrites can emit an allow decision. ESUNA_CODEX_AUTO_ALLOW=0
disables those rewrites. ESUNA_DISABLED=1 bypasses filtering and storage.

If Codex cannot write to your home directory, --workspace-storage sets
project-local archive and history paths in .codex/config.toml (Python 3.11+).
Disable removes managed settings and retains the private .eidolons/.esuna data.
EOF
}

fail() { printf 'eidolons esuna: %s\n' "$*" >&2; exit 1; }

require_esuna() {
  command -v esuna >/dev/null 2>&1 ||
    fail "esuna missing from PATH. Run 'eidolons esuna install' or add its bin directory to PATH."
}

sub="${1:-}"
[[ $# -eq 0 ]] || shift
case "$sub" in
  ""|help|-h|--help) usage; exit 0 ;;
  run)
    [[ "${1:-}" != -- ]] || shift
    [[ -n "${1:-}" ]] || fail "run requires a command"
    [[ "$1" != init ]] || fail "use enable or disable with an explicit --host"
    require_esuna
    exec esuna "$@"
    ;;
  install|enable|disable|check) ;;
  *) fail "unknown command '$sub'. See 'eidolons esuna --help'." ;;
esac

host=""
preview=false
json=false
workspace=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --host)
      [[ -z "$host" && -n "${2:-}" && "$sub" != install ]] || fail "expected one --host HOST for hook management"
      host="$2"; shift 2 ;;
    --dry-run)
      [[ "$sub" != check ]] || fail "check is already read-only"
      preview=true; shift ;;
    --json)
      [[ "$sub" == check ]] || fail "--json applies to check only"
      json=true; shift ;;
    --workspace-storage) workspace=true; shift ;;
    *) fail "unknown $sub option '$1'" ;;
  esac
done

if [[ "$workspace" == true && ( "$sub" != enable || "$host" != codex ) ]]; then
  fail "--workspace-storage requires enable --host codex"
fi

if [[ "$sub" == install ]]; then
  # Upstream has multiple 0.15.0 builds. Pin the merge that preserves
  # unrelated JSON values during hook installation and removal (#29).
  rev=8b449679a35d18005e16f57c9d67351923ed977c
  set -- cargo install --locked --git https://github.com/Rynaro/esuna.git --rev "$rev" esuna
  if [[ "$preview" == true ]]; then printf '%s\n' "$*"; exit 0; fi
  command -v cargo >/dev/null 2>&1 || fail "Cargo is required to build Esuna from source"
  exec "$@"
fi

[[ -n "$host" ]] || fail "$sub requires --host HOST. Choose claude-code, codex, cursor or opencode."
_EIDOLONS_SKIP_CACHE_INIT=1
# shellcheck disable=SC1091
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
host="$(canonical_host "$host")"
case "$host" in
  claude-code) agent=claude ;;
  codex|cursor|opencode) agent="$host" ;;
  *) fail "unsupported hook host '$host'. Choose claude-code, codex, cursor or opencode." ;;
esac
require_esuna

# Upstream rejects symlinked files. A symlinked parent could still direct
# --project into another checkout or into the user's global hook settings.
[[ ! -L ".$agent" ]] || fail "refusing symlinked project directory .$agent"
case "$agent" in
  opencode)
    [[ ! -L .opencode/plugins ]] || fail "refusing symlinked .opencode/plugins"
    ;;
  *)
    global_dir="$HOME/.$agent"
    if [[ "$agent" == claude ]]; then global_dir="${CLAUDE_CONFIG_DIR:-$global_dir}"; fi
    if [[ "$agent" == codex ]]; then global_dir="${CODEX_HOME:-$global_dir}"; fi
    if [[ . -ef "$HOME" || ".$agent" -ef "$global_dir" ||
          "${global_dir%/}" == "$PWD/.$agent" || "${global_dir%/}" == ".$agent" ]]; then
      fail "run from a project root separate from your global $host settings"
    fi
    ;;
esac

if [[ "$sub" != check ]]; then
  set -- init --project --agent "$agent"
  if [[ "$sub" == disable ]]; then
    set -- "$@" --uninstall
  elif [[ "$agent" == codex ]]; then
    warn "Esuna can return an allow decision for Codex rewrites. ESUNA_CODEX_AUTO_ALLOW=0 disables these rewrites."
    info "Review the project hook in Codex /hooks. Keep .codex/hooks.json.esuna.bak private."
    if [[ "$workspace" == true ]]; then
      info "Store history and raw output under .eidolons/.esuna. Keep absolute paths in .codex/config.toml local."
    else
      info "If Codex cannot write to home storage, use --workspace-storage."
    fi
  fi
  [[ "$preview" == false ]] || set -- "$@" --dry-run
  if [[ "$workspace" == true ]] || {
    [[ "$agent" == codex && "$sub" == disable && -f .codex/config.toml && ! -L .codex/config.toml ]] &&
      grep -q '^# eidolons:esuna workspace ' .codex/config.toml
  }; then
    command -v python3 >/dev/null 2>&1 || fail "Codex workspace storage requires Python 3.11+"
    exec python3 "$(dirname "${BASH_SOURCE[0]}")/esuna_codex.py" "$@"
  fi
  exec esuna "$@"
fi

# Upstream doctor accepts a global-only hook. Check the requested project
# scope and omit local paths from the report. Never launch a host or a tool.
doctor="$(esuna doctor --agent "$agent" --json)"
disabled=""
if [[ "${ESUNA_DISABLED:-}" == 1 || "${ESUNA_DISABLED:-}" == true ]]; then
  disabled=ESUNA_DISABLED
elif [[ "$agent" == codex && "${ESUNA_CODEX_AUTO_ALLOW:-}" == 0 ]]; then
  disabled=ESUNA_CODEX_AUTO_ALLOW
elif [[ "$agent" == claude ]]; then
  # Esuna 0.15.0 detects registration even with disableAllHooks (upstream #22).
  for settings in .claude/settings.json .claude/settings.local.json "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"; do
    if [[ -f "$settings" ]] && jq -e '.disableAllHooks == true' "$settings" >/dev/null 2>&1; then
      disabled=disableAllHooks
      break
    fi
  done
fi
report="$(printf '%s\n' "$doctor" | jq -sec \
  --arg host "$host" --arg agent "$agent" --arg disabled "$disabled" '
    select(length == 1) | .[0] |
    select(.schema == "esuna.doctor.v1" and (.hosts | length) == 1 and .hosts[0].agent == $agent) |
    .hosts[0] as $h |
    {host: $host, version, project: $h.project.status, global: $h.global.status,
     disabled_by: (if $disabled == "" then null else $disabled end),
     ok: (.ready == true and $h.project.status == "installed" and $disabled == "")}
  ')" || fail "unexpected Esuna doctor report for $host (expected esuna.doctor.v1)"
if [[ "$json" == true ]]; then
  printf '%s\n' "$report"
else
  printf '%s\n' "$report" | jq -r '
    (if .ok then "PASS" else "FAIL" end) +
    " Esuna \(.version) for \(.host) — project: \(.project), global: \(.global)" +
    (if .disabled_by then ", disabled by \(.disabled_by)" else "" end)'
fi
printf '%s\n' "$report" | jq -e '.ok' >/dev/null
