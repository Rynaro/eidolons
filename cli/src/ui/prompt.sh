#!/usr/bin/env bash
# cli/src/ui/prompt.sh — interactive prompt primitives.
#
# Wraps `read -rp` with a consistent visual style and centralises the
# behaviour every subcommand wants:
#
#   - prompt + reply on stderr (so functions whose stdout is captured by
#     the caller — see lib.sh — stay clean)
#   - cozy palette (amber prompt char, primary-coloured prompt text)
#   - graceful fallback when `read` is interrupted (Ctrl-C / EOF)
#
# Public API:
#   ui_confirm    <question> [default-y|default-n]   → returns 0 (yes) / 1 (no)
#   ui_input      <prompt>   [default-value]          → echoes reply on stdout
#   ui_pick_hosts <default-csv>                       → echoes chosen host CSV
#
# Optional uplift: when `gum` is available on PATH, ui_confirm/ui_input
# defer to gum for richer interaction. The default path stays
# dependency-free and identical to the historical `read -rp` UX.
# ═══════════════════════════════════════════════════════════════════════════

[[ "${EIDOLONS_UI_PROMPT_LOADED:-0}" == "1" ]] && return 0
EIDOLONS_UI_PROMPT_LOADED=1

_ui_prompt_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
. "$_ui_prompt_dir/theme.sh"
# shellcheck disable=SC1091
. "$_ui_prompt_dir/glyphs.sh"
unset _ui_prompt_dir

# Build the visible prompt prefix once. Plain mode → no color, no glyph.
_ui_prompt_prefix() {
  if [[ "${EIDOLONS_FANCY:-0}" == "1" ]]; then
    printf '%s%s%s ' "${UI_ACCENT}" "${GLYPH_BULLET}" "${RESET}"
  fi
}

# ─── Confirm (yes/no) ────────────────────────────────────────────────────
# Returns exit 0 for yes, 1 for no. Default applies on empty reply, EOF,
# interrupt, or non-TTY stdin — so non-interactive callers should set
# EIDOLONS_NON_INTERACTIVE=1 (or check upstream); this helper does NOT honour
# that env itself, on purpose, to stay single-responsibility.
ui_confirm() {
  local question="$1"
  local default="${2:-default-n}"
  local hint reply

  case "$default" in
    default-y) hint="[Y/n]" ;;
    default-n) hint="[y/N]" ;;
    *)         hint="[y/n]" ;;
  esac

  # Non-TTY guard: a raw `read` on an open-but-silent non-TTY stdin (CI
  # runners, hook contexts) blocks forever — observed live as an
  # `eidolons sync` preview prompt hanging a test runner indefinitely.
  # Piped replies stay honored (scripts/tests feeding "n\n" keep working —
  # data present means read returns immediately); only a SILENT open stdin
  # times out (5 s, bash-3.2-safe integer -t) and resolves to the default,
  # same as EOF/empty reply, without the hang.
  if [[ ! -t 0 ]]; then
    local prefix; prefix="$(_ui_prompt_prefix)"
    printf '%s%s %s ' "$prefix" "$question" "$hint" >&2
    if ! read -r -t 5 reply; then
      reply=""
      printf '(non-interactive stdin, assuming %s)\n' \
        "$([[ "$default" == "default-y" ]] && echo yes || echo no)" >&2
    fi
    reply="$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"
    case "$reply" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *)     [[ "$default" == "default-y" ]] && return 0 || return 1 ;;
    esac
  fi

  if command -v gum >/dev/null 2>&1 && [[ "${EIDOLONS_FANCY:-0}" == "1" ]]; then
    if [[ "$default" == "default-y" ]]; then
      gum confirm --default=true  "$question" && return 0 || return 1
    else
      gum confirm --default=false "$question" && return 0 || return 1
    fi
  fi

  local prefix; prefix="$(_ui_prompt_prefix)"
  printf '%s%s %s ' "$prefix" "$question" "$hint" >&2
  read -r reply || reply=""
  reply="$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"

  case "$reply" in
    y|yes) return 0 ;;
    n|no)  return 1 ;;
    "")    [[ "$default" == "default-y" ]] && return 0 || return 1 ;;
    *)     [[ "$default" == "default-y" ]] && return 0 || return 1 ;;
  esac
}

# ─── Letter-shortcut host picker ────────────────────────────────────────
# ui_pick_hosts <default-csv> → echoes chosen CSV on stdout, menu on stderr.
#
# Mirrors ui_confirm's [Y/n] style for vendor selection. Each host has a
# unique mnemonic letter; pressing Enter accepts the (auto-detected)
# default. Multi-letter input picks multiple hosts at once.
#
#   c → claude-code   x → codex      o → copilot
#   u → cursor        p → opencode   a → all
#   grok, grok-build  → cursor (Grok Build; saved id stays cursor)
#
# Input parsing:
#   empty                     → default-csv (caller decides whether empty
#                               is fatal — matches today's "abort on blank")
#   contains ',' or '-'       → comma-separated full names
#   grok / grokbuild          → cursor
#   otherwise                 → letter sequence, deduped in order
#
# Unknown letter or unknown name → die with a one-line hint. Single-shot
# (no reprompt loop) — keeps the function pure and matches the rest of
# the CLI's "fail fast and re-run" style.
ui_pick_hosts() {
  local default_csv="${1:-}"
  local default_letters=""
  local hint reply

  default_letters="$(_ui_hosts_csv_to_letters "$default_csv")"
  if [[ -n "$default_letters" ]]; then
    hint="[$(printf '%s' "$default_letters" | tr '[:lower:]' '[:upper:]')]"
  else
    hint=""
  fi

  {
    printf '\n'
    printf '  %s   %s   %s   %s   %s   %s\n' \
      "$(_ui_host_label c claude-code "$default_csv")" \
      "$(_ui_host_label x codex       "$default_csv")" \
      "$(_ui_host_label o copilot     "$default_csv")" \
      "$(_ui_host_label u cursor      "$default_csv")" \
      "$(_ui_host_label p opencode    "$default_csv")" \
      "$(_ui_host_label a all         "")"
    printf '\n'
  } >&2

  local prefix; prefix="$(_ui_prompt_prefix)"
  if [[ -n "$hint" ]]; then
    printf '%sHosts %s: ' "$prefix" "$hint" >&2
  else
    printf '%sHosts: ' "$prefix" >&2
  fi
  read -r reply || reply=""
  reply="$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"

  if [[ -z "$reply" ]]; then
    printf '%s\n' "$default_csv"
    return 0
  fi

  case "$reply" in
    *,*|*-*)
      local token out=""
      local IFS=','
      # shellcheck disable=SC2086
      set -- $reply
      for token in "$@"; do
        token="$(printf '%s' "$token" | tr -d '[:space:]')"
        [[ -z "$token" ]] && continue
        case "$token" in
          grok|grok-build|grok_build|grokbuild) token="cursor" ;;
        esac
        case "$token" in
          claude-code|codex|copilot|cursor|opencode|all) ;;
          *) die "Unknown host '$token'. Valid: claude-code, codex, copilot, cursor (grok, grok-build), opencode, all (or letters c x o u p a)." ;;
        esac
        if [[ -z "$out" ]]; then out="$token"; else out="$out,$token"; fi
      done
      printf '%s\n' "$out"
      return 0
      ;;
  esac

  # Full names have no hyphen (cursor, codex, …) and would otherwise be read
  # as letter shortcuts. Grok Build's short name is the same kind of token.
  case "$reply" in
    claude-code|codex|copilot|cursor|opencode|all)
      printf '%s\n' "$reply"
      return 0
      ;;
    grok|grokbuild|grok_build)
      printf '%s\n' "cursor"
      return 0
      ;;
  esac

  local i ch host out=""
  for (( i=0; i<${#reply}; i++ )); do
    ch="${reply:$i:1}"
    case "$ch" in
      c) host="claude-code" ;;
      x) host="codex" ;;
      o) host="copilot" ;;
      u) host="cursor" ;;
      p) host="opencode" ;;
      a)
        printf '%s\n' "all"
        return 0
        ;;
      *) die "Unknown host letter '$ch'. Valid letters: c (claude-code), x (codex), o (copilot), u (Grok Build), p (opencode), a (all)." ;;
    esac
    case ",$out," in
      *",$host,"*) : ;;  # already picked
      *) if [[ -z "$out" ]]; then out="$host"; else out="$out,$host"; fi ;;
    esac
  done
  printf '%s\n' "$out"
}

# Render one host menu entry, e.g. "(C)laude Code". When the host is in
# the default set, the letter is uppercased; otherwise lowercased. Bash
# 3.2 safe (no ${var^^}).
_ui_host_label() {
  local letter="$1" host="$2" default_csv="${3:-}"
  local upper lower L
  upper="$(printf '%s' "$letter" | tr '[:lower:]' '[:upper:]')"
  lower="$(printf '%s' "$letter" | tr '[:upper:]' '[:lower:]')"
  L="$lower"
  case ",$default_csv," in
    *",$host,"*) L="$upper" ;;
  esac
  case "$host" in
    claude-code) printf '(%s)laude Code' "$L" ;;
    codex)       printf 'Code(%s)'       "$L" ;;
    copilot)     printf 'c(%s)pilot'     "$L" ;;
    cursor)      printf 'Grok Build (%s)' "$L" ;;
    opencode)    printf 'o(%s)encode'    "$L" ;;
    all)         printf '(%s)ll'         "$upper" ;;
  esac
}

# Map a CSV of host names to a string of letters, in a stable order
# (c x o u p). Unknown tokens are skipped silently — caller validates.
_ui_hosts_csv_to_letters() {
  local csv="${1:-}"
  [[ -z "$csv" ]] && { printf ''; return 0; }
  local letters=""
  case ",$csv," in *",claude-code,"*) letters="${letters}c" ;; esac
  case ",$csv," in *",codex,"*)       letters="${letters}x" ;; esac
  case ",$csv," in *",copilot,"*)     letters="${letters}o" ;; esac
  case ",$csv," in *",cursor,"*)      letters="${letters}u" ;; esac
  case ",$csv," in *",opencode,"*)    letters="${letters}p" ;; esac
  printf '%s' "$letters"
}

# ─── Letter-shortcut vendor picker ──────────────────────────────────────
# ui_pick_vendors <default_csv> [candidates_csv]
#   → echoes chosen vendor-path CSV on stdout; menu + prompt on stderr.
#
# Letter shortcuts (frozen in SPEC-2026-05-25-INIT-R3 §3.3):
#   c → CLAUDE.md
#   a → AGENTS.md
#   g → GEMINI.md
#   i → .github/copilot-instructions.md
#   A → all candidates
#
# Input parsing (mirrors ui_pick_hosts):
#   empty reply            → echo default_csv
#   contains ',' or '-'   → comma-separated full paths; validate each
#   otherwise             → letter sequence; A (uppercase) selects all
#
# Bash 3.2 safety: case-based mapping; A-as-all sentinel checked BEFORE
# tr-lowering so uppercase A is never lost.
ui_pick_vendors() {
  local default_csv="${1:-}"
  local candidates_csv="${2:-CLAUDE.md,AGENTS.md,GEMINI.md,.github/copilot-instructions.md}"
  local default_letters="" hint reply prefix

  default_letters="$(_ui_vendors_csv_to_letters "$default_csv")"
  if [[ -n "$default_letters" ]]; then
    hint="[$(printf '%s' "$default_letters" | tr '[:lower:]' '[:upper:]')]"
  else
    hint=""
  fi

  {
    printf '\n'
    printf '  %s   %s   %s   %s   %s\n' \
      "$(_ui_vendor_label c CLAUDE.md                          "$default_csv" "$candidates_csv")" \
      "$(_ui_vendor_label a AGENTS.md                          "$default_csv" "$candidates_csv")" \
      "$(_ui_vendor_label g GEMINI.md                          "$default_csv" "$candidates_csv")" \
      "$(_ui_vendor_label i .github/copilot-instructions.md    "$default_csv" "$candidates_csv")" \
      "$(_ui_vendor_label A all                                 ""            "")"
    printf '\n'
  } >&2

  prefix="$(_ui_prompt_prefix)"
  if [[ -n "$hint" ]]; then
    printf '%sPointer targets %s: ' "$prefix" "$hint" >&2
  else
    printf '%sPointer targets: ' "$prefix" >&2
  fi
  read -r reply || reply=""

  # Check for A-as-all BEFORE lowercasing (uppercase A is the sentinel).
  local had_all_sentinel=false
  case "$reply" in *A*) had_all_sentinel=true ;; esac

  if "$had_all_sentinel"; then
    printf '%s\n' "$candidates_csv"
    return 0
  fi

  reply="$(printf '%s' "$reply" | tr '[:upper:]' '[:lower:]' | tr -d '[:space:]')"

  if [[ -z "$reply" ]]; then
    printf '%s\n' "$default_csv"
    return 0
  fi

  case "$reply" in
    *,*|*-*)
      local token out=""
      local IFS=','
      # shellcheck disable=SC2086
      set -- $reply
      for token in "$@"; do
        token="$(printf '%s' "$token" | tr -d '[:space:]')"
        [[ -z "$token" ]] && continue
        case "$token" in
          CLAUDE.md|AGENTS.md|GEMINI.md|.github/copilot-instructions.md) ;;
          *) die "Unknown vendor path '$token'. Valid: CLAUDE.md, AGENTS.md, GEMINI.md, .github/copilot-instructions.md (or letters c a g i A)." ;;
        esac
        # Check candidates restriction
        case ",$candidates_csv," in
          *",$token,"*) ;;
          *) die "Vendor '$token' is not in the candidate set for this project." ;;
        esac
        if [[ -z "$out" ]]; then out="$token"; else out="$out,$token"; fi
      done
      printf '%s\n' "$out"
      return 0
      ;;
  esac

  # Letter-by-letter parsing.
  local i ch vendor out=""
  for (( i=0; i<${#reply}; i++ )); do
    ch="${reply:$i:1}"
    case "$ch" in
      c) vendor="CLAUDE.md" ;;
      a) vendor="AGENTS.md" ;;
      g) vendor="GEMINI.md" ;;
      i) vendor=".github/copilot-instructions.md" ;;
      *) die "Unknown vendor letter '$ch'. Valid: c (CLAUDE.md), a (AGENTS.md), g (GEMINI.md), i (.github/copilot-instructions.md), A (all)." ;;
    esac
    # Check candidates restriction
    case ",$candidates_csv," in
      *",$vendor,"*) ;;
      *) die "Vendor letter '$ch' ($vendor) is not in the candidate set for this project." ;;
    esac
    case ",$out," in
      *",$vendor,"*) : ;;  # already picked
      *) if [[ -z "$out" ]]; then out="$vendor"; else out="$out,$vendor"; fi ;;
    esac
  done
  printf '%s\n' "$out"
}

# Render one vendor menu entry, e.g. "(C)LAUDE.md". When the vendor is in
# the default set, the letter is uppercased; otherwise lowercased. When the
# vendor is not in candidates_csv, dim it (lowercase + parens). Bash 3.2 safe.
_ui_vendor_label() {
  local letter="$1" vendor="$2" default_csv="${3:-}" candidates_csv="${4:-}"
  local upper lower L
  upper="$(printf '%s' "$letter" | tr '[:lower:]' '[:upper:]')"
  lower="$(printf '%s' "$letter" | tr '[:upper:]' '[:lower:]')"
  L="$lower"
  case ",$default_csv," in
    *",$vendor,"*) L="$upper" ;;
  esac
  case "$vendor" in
    CLAUDE.md)                       printf '(%s)LAUDE.md'         "$L" ;;
    AGENTS.md)                       printf '(%s)GENTS.md'         "$L" ;;
    GEMINI.md)                       printf '(%s)EMINI.md'         "$L" ;;
    .github/copilot-instructions.md) printf 'cop(%s)lot'           "$L" ;;
    all)                             printf '(%s)ll'               "$upper" ;;
  esac
}

# Map a CSV of vendor paths to shortcut letters (stable order c a g i).
_ui_vendors_csv_to_letters() {
  local csv="${1:-}"
  [[ -z "$csv" ]] && { printf ''; return 0; }
  local letters=""
  case ",$csv," in *",CLAUDE.md,"*)                         letters="${letters}c" ;; esac
  case ",$csv," in *",AGENTS.md,"*)                         letters="${letters}a" ;; esac
  case ",$csv," in *",GEMINI.md,"*)                         letters="${letters}g" ;; esac
  case ",$csv," in *",.github/copilot-instructions.md,"*)   letters="${letters}i" ;; esac
  printf '%s' "$letters"
}

# ─── Free-text input ─────────────────────────────────────────────────────
# Echoes the reply on stdout. Empty reply → echoes the default (or empty
# string when no default given).
ui_input() {
  local question="$1"
  local default="${2:-}"
  local reply

  if command -v gum >/dev/null 2>&1 && [[ "${EIDOLONS_FANCY:-0}" == "1" ]]; then
    if [[ -n "$default" ]]; then
      gum input --placeholder "$question" --value "$default"
    else
      gum input --placeholder "$question"
    fi
    return $?
  fi

  local prefix; prefix="$(_ui_prompt_prefix)"
  if [[ -n "$default" ]]; then
    printf '%s%s [%s]: ' "$prefix" "$question" "$default" >&2
  else
    printf '%s%s: ' "$prefix" "$question" >&2
  fi
  read -r reply || reply=""
  if [[ -z "$reply" && -n "$default" ]]; then
    reply="$default"
  fi
  printf '%s\n' "$reply"
}
