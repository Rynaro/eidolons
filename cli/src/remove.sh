#!/usr/bin/env bash
# eidolons remove — safely remove one managed Eidolon from this project.
set -euo pipefail
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$SELF_DIR/lib.sh"
. "$SELF_DIR/lib_cortex.sh"

usage() {
  cat <<'EOF'
Usage: eidolons remove <name> [--non-interactive]

Removes only Eidolons-managed project state for the named member, then
regenerates eidolons.lock and host wiring with `eidolons sync`.

For retired members, archives their project state under .eidolons/ and
removes their active records. Add successors separately after retiring
every reported member.
EOF
}

archive_managed_adapters() {
  local name="$1" archive="$2" project package package_root custom custom_root="" receipt path parent link destination managed
  project="$(pwd -P)"
  package=".eidolons/$name"
  package_root="$(realpath "$package" 2>/dev/null || true)"
  custom=""
  if [[ -f "$PROJECT_LOCK" ]]; then
    custom="$(yaml_to_json "$PROJECT_LOCK" | jq -r --arg n "$name" '.members[]? | select(.name == $n) | .target // empty')"
  fi
  if [[ -z "$custom" && -f "$PROJECT_MANIFEST" ]]; then
    custom="$(yaml_to_json "$PROJECT_MANIFEST" | jq -r --arg n "$name" '.members[]? | select(.name == $n) | .target // empty')"
  fi
  custom="${custom#./}"
  if [[ -n "$custom" && "$custom" != "$package" ]]; then
    warn "Review the custom '$name' target at $custom. It stays in place."
  else
    custom=""
  fi

  # Receipts identify adapters belonging to this package, but never supply
  # paths to move. Inspect only known host discovery locations below.
  local receipts=()
  for receipt in "$package/install.receipt.json" "$package/install.manifest.json" \
    "${custom:+$custom/install.receipt.json}" "${custom:+$custom/install.manifest.json}"; do
    [[ -n "$receipt" && -f "$receipt" ]] || continue
    jq -e --arg n "$name" '(.package.name // .name) == $n' "$receipt" >/dev/null 2>&1 || continue
    receipts+=("$receipt")
    if [[ -n "$custom" && "$receipt" == "$custom/"* ]]; then
      custom_root="$(realpath "$custom" 2>/dev/null || true)"
    fi
  done

  for path in ".claude/agents/$name.md" ".codex/agents/$name.toml" ".codex/agents/$name.md" \
    ".cursor/agents/$name.md" ".cursor/rules/$name.mdc" \
    ".opencode/agents/$name.md" ".opencode/agent/$name.md" \
    ".github/agents/$name.agent.md" ".github/instructions/$name.instructions.md" \
    .cursor/rules/"$name"-*.mdc .github/instructions/"$name"-*.instructions.md \
    .claude/skills/"$name"-*/SKILL.md .cursor/skills/"$name"-*/SKILL.md; do
    [[ -f "$path" || -L "$path" ]] || continue
    parent="${path%/*}"
    if [[ "$(realpath "$parent" 2>/dev/null || true)" != "$project/$parent" ]]; then
      warn "Review '$path'. Its containing directory is a symlink."
      continue
    fi

    if [[ -L "$path" ]]; then
      link="$(readlink "$path")"
      destination="$(realpath "$path" 2>/dev/null || true)"
      # A relative EIIS v3 skill link may already be broken. Keep its
      # original relative path in the archive for later restoration.
      if ! [[ ( -n "$package_root" && "$destination" == "$package_root/"* ) ||
              ( -n "$custom_root" && "$destination" == "$custom_root/"* ) ||
              ( -z "$destination" && "$link" == "../../../$package/"* && "$path" == */skills/*/SKILL.md ) ]]; then
        continue
      fi
    else
      managed=false
      for receipt in "${receipts[@]+"${receipts[@]}"}"; do
        if jq -e --arg p "$path" '
          any((.adapters[]?.path, .files[]?.path, .skills[]?.vendor_path) | strings; ltrimstr("./") == $p)
        ' "$receipt" >/dev/null 2>&1; then
          managed=true
          break
        fi
      done
      if ! "$managed" &&
         ! grep -qiE "(^|[[:space:]\"])(load|read|see)[[:space:]].*[.]eidolons/$name/" "$path" &&
         ! { grep -Fxq "<!-- eidolon:$name start -->" "$path" &&
             grep -Fxq "<!-- eidolon:$name end -->" "$path"; }; then
        warn "Review '$path' and disable it manually if it still invokes '$name'. The adapter has no installer ownership evidence."
        continue
      fi
    fi
    mkdir -p "$archive/$parent"
    mv "$path" "$archive/$path"
  done
}

prune_managed_opencode_gates() {
  local name="$1" archive="$2" config="opencode.json" before after
  [[ -f "$config" ]] || return 0
  if [[ -L "$config" ]]; then
    warn "Review '$config'. It is a symlink."
    return 0
  fi
  # A generated gate denies '*' and allows Kupo. Leave custom OpenCode
  # agents and permission rules for the operator to review.
  before="$(jq -c '.' "$config" 2>/dev/null)" || return 0
  after="$(jq -c --arg n "$name" '
    def generated_gate:
      .permission.task | type == "object" and .["*"] == "deny" and .kupo == "allow";
    if (.agent | type) == "object" then
      .agent |= with_entries(
        if (.value | generated_gate) then
          if .key == $n then
            .value |= (del(.permission.task) | if .permission == {} then del(.permission) else . end) |
            select(.value != {})
          else .value.permission.task |= del(.[$n])
          end
        else . end)
    else . end
  ' <<<"$before" 2>/dev/null)" || return 0
  if [[ "$before" != "$after" ]]; then
    cp -p "$config" "$archive/$config"
    cp -p "$config" "$archive/$config.next"
    jq '.' <<<"$after" > "$archive/$config.next"
    cmp -s "$archive/$config" "$config" || die "$config changed during removal; see $archive/."
    mv -f "$archive/$config.next" "$config"
  fi
  if jq -e --arg n "$name" '.agent[$n] != null' <<<"$after" >/dev/null 2>&1; then
    warn "Review the custom '$name' agent entry in $config. It stays in place."
  fi
}

prune_managed_mcp_receipts() {
  local name="$1" archive="$2" lock="eidolons.mcp.lock" path prior candidate
  [[ -f "$lock" ]] || return 0
  if [[ -L "$lock" ]]; then
    warn "Review '$lock'. It is a symlink."
    return 0
  fi
  candidate="$archive/$lock.next"
  for path in ".claude/agents/$name.md" ".codex/agents/$name.md" ".codex/agents/$name.toml"; do
    [[ ! -e "$path" && ! -L "$path" ]] || continue
    # A retry may find an adapter already moved by a prior archive.
    for prior in "$archive" .eidolons/retired-"$name".*; do
      [[ -e "$prior/$path" || -L "$prior/$path" ]] || continue
      if [[ ! -f "$candidate" ]]; then
        cp -p "$lock" "$archive/$lock"
        cp -p "$lock" "$candidate"
      fi
      if ! EIDOLONS_ARCHIVED_ADAPTER="$path" yq eval -i '
        del(.mcps[].hosts_wired[] | select(. == strenv(EIDOLONS_ARCHIVED_ADAPTER)))
      ' "$candidate"; then
        warn "Review stale '$name' receipts in $lock. The lock was preserved."
        return 0
      fi
      break
    done
  done
  [[ -f "$candidate" ]] || return 0
  cmp -s "$archive/$lock" "$lock" || die "$lock changed during removal; see $archive/."
  if cmp -s "$candidate" "$lock"; then
    rm -f "$candidate"
  else
    mv -f "$candidate" "$lock"
  fi
}

archive_retired_member() {
  local name="$1" replacement="$2" names archive state_file candidate path marker
  names="$(project_retired_eidolons)" || die "Cannot read $PROJECT_MANIFEST or $PROJECT_LOCK."
  grep -Fxq "$name" <<<"$names" || die "'$name' has no retired entries in $PROJECT_MANIFEST or $PROJECT_LOCK."

  # Keep exact originals for audit/recovery. Stage and validate both edits
  # before moving adapters or changing the project configuration.
  mkdir -p .eidolons
  mkdir .eidolons/.retire-lock 2>/dev/null ||
    die "Could not lock retired project state. Check whether another 'eidolons remove' is running."
  trap 'rmdir .eidolons/.retire-lock' EXIT
  names="$(project_retired_eidolons)" || die "Cannot read $PROJECT_MANIFEST or $PROJECT_LOCK."
  grep -Fxq "$name" <<<"$names" || die "'$name' has already been removed."
  archive="$(mktemp -d ".eidolons/retired-$name.XXXXXX")"
  info "Archiving '$name' project state in $archive/"
  for state_file in "$PROJECT_MANIFEST" "$PROJECT_LOCK"; do
    [[ -f "$state_file" ]] || continue
    cp -p "$state_file" "$archive/$state_file"
    cp -p "$state_file" "$archive/$state_file.next"
  done
  if [[ -f "$PROJECT_MANIFEST" ]]; then
    EIDOLONS_REMOVE_NAME="$name" yq eval -i '
      del(.members[] | select(.name == strenv(EIDOLONS_REMOVE_NAME))) |
      del(.composition.pipeline[] | select(. == strenv(EIDOLONS_REMOVE_NAME))) |
      del(.models.members[strenv(EIDOLONS_REMOVE_NAME)]) |
      del(.models.hosts[].members[strenv(EIDOLONS_REMOVE_NAME)])
    ' "$archive/$PROJECT_MANIFEST.next" || die "Could not stage $PROJECT_MANIFEST; see $archive/."
  fi
  if [[ -f "$PROJECT_LOCK" ]]; then
    EIDOLONS_REMOVE_NAME="$name" yq eval -i '
      del(.members[] | select(.name == strenv(EIDOLONS_REMOVE_NAME)))
    ' "$archive/$PROJECT_LOCK.next" || die "Could not stage $PROJECT_LOCK; see $archive/."
  fi

  archive_managed_adapters "$name" "$archive"
  prune_managed_opencode_gates "$name" "$archive"
  prune_managed_mcp_receipts "$name" "$archive"
  if [[ -e ".eidolons/$name" || -L ".eidolons/$name" ]]; then
    mkdir -p "$archive/.eidolons"
    mv ".eidolons/$name" "$archive/.eidolons/$name"
  fi

  for path in EIDOLONS.md AGENTS.md CLAUDE.md GEMINI.md .github/copilot-instructions.md; do
    [[ -f "$path" ]] || continue
    if [[ -L "$path" ]]; then
      warn "Review '$path'. It is a symlink."
      continue
    fi
    candidate="$archive/$path.next"
    for marker in "$name" "$name-pointer"; do
      # A malformed marker can span user content. Leave it for manual review.
      if ! awk -v start="<!-- eidolon:$marker start -->" -v end="<!-- eidolon:$marker end -->" '
        $0 == start { if (active || count) invalid=1; active=1; count++ }
        $0 == end { if (!active) invalid=1; active=0 }
        END { exit(!count || active || invalid) }
      ' "$path"; then
        continue
      fi
      [[ -f "$candidate" ]] || {
        mkdir -p "$archive/$(dirname "$path")"
        cp -p "$path" "$archive/$path"
        cp -p "$path" "$candidate"
      }
      remove_marker_block "$candidate" "$marker"
    done
    [[ -f "$candidate" ]] || continue
    cmp -s "$archive/$path" "$path" || die "$path changed during removal; see $archive/."
    chmod --reference="$path" "$candidate" 2>/dev/null ||
      chmod "$(stat -f '%Lp' "$path")" "$candidate"
    mv -f "$candidate" "$path"
  done

  for state_file in "$PROJECT_LOCK" "$PROJECT_MANIFEST"; do
    candidate="$archive/$state_file.next"
    [[ -f "$candidate" ]] || continue
    # Abort on an intervening edit and retain both the original and staged
    # file for recovery. Install the lock first so retry still sees a member
    # while its manifest edit is pending.
    cmp -s "$archive/$state_file" "$state_file" || die "$state_file changed during removal; see $archive/."
    if cmp -s "$candidate" "$state_file"; then
      rm -f "$candidate"
    else
      mv -f "$candidate" "$state_file"
    fi
  done
  ok "Archived '$name' project state in $archive/"
  info "After removing all retired entries, run 'eidolons add $replacement --version stable' (or 'eidolons sync' if already declared)."
}

NAME=""
NON_INTERACTIVE=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --non-interactive) NON_INTERACTIVE=true; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) die "Unknown option: $1 (see 'eidolons remove --help')" ;;
    *) [[ -z "$NAME" ]] || die "Remove accepts one Eidolon name at a time."; NAME="$1"; shift ;;
  esac
done
[[ -n "$NAME" ]] || { usage >&2; exit 2; }
if replacement="$(retired_eidolon_replacement "$NAME")"; then
  case "$replacement" in
    ramza) archive_retired_member spectra "$replacement" ;;
    vivi)  archive_retired_member apivr "$replacement" ;;
  esac
  exit 0
fi
manifest_exists || die "No eidolons.yaml found. Run 'eidolons init' first."
require_no_retired_eidolons || exit 1
entry="$(roster_get "$NAME")"
NAME="$(installed_member_name "$NAME")" || die "Conflicting installed member names"
if [[ "$(yaml_to_json "$PROJECT_MANIFEST" | jq --argjson e "$entry" '
  [.members[]? | .name as $id | select($id == $e.name or (($e.aliases // []) | index($id) != null))] | length')" -gt 1 ]]; then
  die "Resolve duplicate declarations for $NAME before removing it."
fi
manifest_members | grep -Fxq "$NAME" || die "$NAME is not a member of $PROJECT_MANIFEST."

# Validate the transformed document before replacing the original.
_manifest_tmp="$(mktemp "${PROJECT_MANIFEST}.XXXXXX")"
if ! EIDOLONS_REMOVE_NAME="$NAME" yq eval 'del(.members[] | select(.name == strenv(EIDOLONS_REMOVE_NAME)))' \
      "$PROJECT_MANIFEST" > "$_manifest_tmp" \
    || ! yq eval '.members | type == "!!seq"' "$_manifest_tmp" >/dev/null 2>&1; then
  rm -f "$_manifest_tmp"
  die "Could not remove $NAME from $PROJECT_MANIFEST structurally; it was left unchanged."
fi
# One logical member has one package. Archive only its managed pointers,
# so removal via an old name cannot strand a second callable host adapter.
if jq -e '(.aliases // []) | length > 0' <<<"$entry" >/dev/null; then
  [[ ! -L .eidolons && ! -L ".eidolons/$NAME" ]] || die "Unsafe package path for $NAME"
  mkdir -p .eidolons
  archive="$(mktemp -d ".eidolons/removed-$NAME.XXXXXX")"
  cp -p "$PROJECT_MANIFEST" "$archive/$PROJECT_MANIFEST"
  if [[ -f "$PROJECT_LOCK" ]]; then cp -p "$PROJECT_LOCK" "$archive/$PROJECT_LOCK"; fi
  archive_managed_adapters "$NAME" "$archive"
  # Historical skill names can only point into this installed package.
  # Inspect known host paths and require both a receipt and a pointer marker.
  while IFS= read -r alias; do
    [[ "$alias" =~ ^[a-z][a-z0-9-]*$ ]] || continue
    for path in .claude/skills/"$alias"-*/SKILL.md .cursor/skills/"$alias"-*/SKILL.md; do
      [[ -f "$path" && ! -L "$path" && "$(realpath "${path%/*}")" == "$(pwd -P)/${path%/*}" ]] || continue
      grep -Fxq 'generated_by: eidolons' "$path" && grep -Fq ".eidolons/$NAME/" "$path" || continue
      jq -e --arg p "$path" 'any(.adapters[]?; .path == $p)' \
        ".eidolons/$NAME/install.receipt.json" >/dev/null 2>&1 || continue
      mkdir -p "$archive/${path%/*}"
      mv "$path" "$archive/$path"
    done
  done < <(jq -r '.aliases[]?' <<<"$entry")
  prune_managed_opencode_gates "$NAME" "$archive"
  prune_managed_mcp_receipts "$NAME" "$archive"
  if [[ -d ".eidolons/$NAME" ]]; then
    mkdir -p "$archive/.eidolons"
    mv ".eidolons/$NAME" "$archive/.eidolons/$NAME"
  fi
  info "Saved $NAME originals in $archive/"
fi
mv -f "$_manifest_tmp" "$PROJECT_MANIFEST"

# Only remove the package root that Eidolons owns. Host documents may contain
# user-authored material; sync regenerates managed adapter surfaces instead of
# attempting broad text deletion here.
if [[ -d ".eidolons/$NAME" ]]; then
  rm -rf ".eidolons/$NAME"
  ok "Removed .eidolons/$NAME/"
fi

_remaining="$(manifest_members | sed '/^$/d' | wc -l | tr -d ' ')"
if [[ "$_remaining" -eq 0 ]]; then
  for _host_doc in "AGENTS.md" "CLAUDE.md" ".github/copilot-instructions.md" "GEMINI.md"; do
    remove_marker_block "$_host_doc" "cortex"
    remove_marker_block "$_host_doc" "dispatch-pointer"
  done
  cortex_prune_tables "$CORTEX_TABLES" .eidolons/cortex
  if [[ ! -L .eidolons && ! -L .eidolons/cortex ]]; then
    rm -f .eidolons/cortex/EIDOLONS.md
    if [[ "$(readlink .eidolons/cortex/agent-naming.md 2>/dev/null || true)" == ../methodologies/cortex/agent-naming.md ]]; then
      rm -f .eidolons/cortex/agent-naming.md
    fi
    rmdir .eidolons/cortex 2>/dev/null || true
  fi
  remove_marker_block ".gitignore" "gitignore" "# "
  # Running sync with an empty roster would re-inject the pointers just
  # removed. Preserve installer-owned lock sections without reinstalling.
  if [[ -f "$PROJECT_LOCK" ]]; then
    yq eval -i '.members = []' "$PROJECT_LOCK" || die "Could not clear the last lock member."
  fi
  ok "Removed $NAME. No project members remain."
  exit 0
fi

say "Regenerating lockfile and managed host wiring"
sync_args=()
[[ "$NON_INTERACTIVE" == true ]] && sync_args=(--non-interactive)
exec bash "$SELF_DIR/sync.sh" "${sync_args[@]}"
