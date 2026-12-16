#!/usr/bin/env bash
# Nexus-owned EIIS v3 host adapter rendering.

EIIS_V3_POINTER_MAX_BYTES=2048

# Shared policy is installed even for standalone agent adapter rendering.
_eiis_v3_naming_install() {
  local source="${EIDOLONS_NEXUS:-${NEXUS:-}}/methodology/cortex/agent-naming.md"
  [[ -f "$source" ]] || source="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/methodology/cortex/agent-naming.md"
  mkdir -p .eidolons/cortex
  cmp -s "$source" .eidolons/cortex/agent-naming.md || cp "$source" .eidolons/cortex/agent-naming.md
}

_eiis_v3_display_name() {
  local name="$1" fallback="$2" roster="${EIDOLONS_NEXUS:-${NEXUS:-}}/roster/index.yaml" display=""
  if command -v canonical_member >/dev/null; then name="$(canonical_member "$name")" || return 1; fi
  if [[ -f "$roster" ]]; then
    display="$(awk -v wanted="$name" '
      $0 == "  - name: " wanted { found=1; next }
      found && /^  - name:/ { exit }
      found && /^    display_name:/ {
        sub(/^    display_name:[[:space:]]*/, ""); gsub(/^"|"$/, ""); print; exit
      }
    ' "$roster")"
  fi
  printf '%s' "${display:-$fallback}"
}

_eiis_v3_naming_instruction() {
  printf 'Eidolon display identity: %s. Before work, load `.eidolons/cortex/agent-naming.md` and apply its task naming policy to supported display/title controls.' "$1"
}

_eiis_v3_pointer_write() {
  local path="$1" name="$2" description="$3" persona="$4" spec="$5" tools_csv="${6:-}" display="${7:-}"
  mkdir -p "$(dirname "$path")"
  {
    printf '%s\n' '---'
    printf 'name: %s\n' "$name"
    printf 'description: %s\n' "$description"
    # Omission inherits the parent's tools. Only Claude agent descriptors
    # use this allowlist, including classes with zero built-in capabilities.
    if [[ "$path" == .claude/agents/*.md ]]; then
      printf 'tools: [%s]\n' "$tools_csv"
    fi
    printf '%s\n' 'generated_by: eidolons' '---' ''
    printf 'Load `%s` and `%s`. This file is a disposable discovery adapter.\n' "$persona" "$spec"
    [[ -z "$display" ]] || { _eiis_v3_naming_instruction "$display"; printf '\n'; }
  } > "$path"
}

# _eiis_v3_capability_class NAME
# Resolve the roster-owned capability class without importing package prose.
_eiis_v3_capability_class() {
  local name="$1" roster="${EIDOLONS_NEXUS:-${NEXUS:-}}/roster/index.yaml"
  if command -v canonical_member >/dev/null; then name="$(canonical_member "$name")" || return 1; fi
  [[ -f "$roster" ]] || return 1
  awk -v wanted="$name" '
    $0 ~ "^  - name: " wanted "$" { found=1; next }
    found && /^  - name:/ { exit }
    found && /^    capability_class:/ { sub(/^    capability_class:[[:space:]]*/, ""); print; exit }
  ' "$roster"
}

# _eiis_v3_claude_tools NAME
# The policy is versioned separately from package manifests. Unknown classes
# fail closed to an explicit empty allowance rather than inheriting every tool.
_eiis_v3_claude_tools() {
  local name="$1" klass map tools
  klass="$(_eiis_v3_capability_class "$name" 2>/dev/null || true)"
  map="${EIDOLONS_NEXUS:-${NEXUS:-}}/roster/host-capabilities.json"
  [[ -n "$klass" && -f "$map" ]] || { printf '%s' ''; return 0; }
  tools="$(jq -r --arg c "$klass" '.hosts["claude-code"].classes[$c] // [] | join(", ")' "$map" 2>/dev/null || true)"
  printf '%s' "$tools"
}

_eiis_v3_skill_adapter() {
  local name="$1" skill="$2" entry="$3"
  local dir=".claude/skills/${name}-${skill}" path link_target
  path="$dir/SKILL.md"
  mkdir -p "$dir"
  link_target="../../../.eidolons/${name}/${entry}"
  if [[ "${EIDOLONS_NO_SYMLINKS:-0}" != "1" ]]; then
    rm -f "$path"
    if ln -s "$link_target" "$path" 2>/dev/null && [[ -e "$path" ]]; then
      printf 'symlink\t%s\t.eidolons/%s/%s\n' "$path" "$name" "$entry"
      return 0
    fi
    rm -f "$path"
  fi
  _eiis_v3_pointer_write "$path" "${name}-${skill}" \
    "Load the canonical ${name}/${skill} skill." \
    ".eidolons/${name}/${entry}" ".eidolons/${name}/SPEC.md"
  printf 'pointer\t%s\t.eidolons/%s/%s\n' "$path" "$name" "$entry"
}

# _eiis_v3_cursor_agent_write NAME DESCRIPTION ROOT
# Cursor project subagent under .cursor/agents/<name>.md (Task-tool discovery).
# Disposable discovery adapter — canonical prose stays under .eidolons/<name>/.
_eiis_v3_cursor_agent_write() {
  local name="$1" description="$2" root="$3" display="$4"
  local path=".cursor/agents/${name}.md" klass readonly_line=""
  mkdir -p "$(dirname "$path")"
  klass="$(_eiis_v3_capability_class "$name" 2>/dev/null || true)"
  if [[ "$klass" == "scout" ]]; then
    readonly_line=$'readonly: true\n'
  fi
  {
    printf '%s\n' '---'
    printf 'name: %s\n' "$name"
    printf 'description: %s\n' "$description"
    printf '%s' "$readonly_line"
    printf '%s\n' 'generated_by: eidolons' '---' ''
    printf 'You are the %s Eidolon. Load `%s/PERSONA.md` and `%s/SPEC.md`.\n' \
      "$display" "$root" "$root"
    printf 'This file is a disposable discovery adapter; do not treat it as the source of truth.\n'
    _eiis_v3_naming_instruction "$display"; printf '\n'
  } > "$path"
}

# _eiis_v3_cursor_skill_adapter NAME SKILL ENTRY
# Cursor project skill at .cursor/skills/<name>-<skill>/SKILL.md.
# Frontmatter name MUST match the folder name (Cursor skills contract).
# Prefer symlink to the canonical skill; fall back to a constrained pointer.
_eiis_v3_cursor_skill_adapter() {
  local name="$1" skill="$2" entry="$3"
  local folder="${name}-${skill}"
  local dir=".cursor/skills/${folder}" path link_target
  path="$dir/SKILL.md"
  mkdir -p "$dir"
  link_target="../../../.eidolons/${name}/${entry}"
  if [[ "${EIDOLONS_NO_SYMLINKS:-0}" != "1" ]]; then
    rm -f "$path"
    if ln -s "$link_target" "$path" 2>/dev/null && [[ -e "$path" ]]; then
      # Ensure Cursor-required name/description survive even when the
      # canonical skill uses a different frontmatter convention: if the
      # linked target lacks a matching name:, rewrite as pointer instead.
      if grep -qE "^name:[[:space:]]*${folder}\$" "$path" 2>/dev/null \
        && grep -qE '^description:[[:space:]]*.+' "$path" 2>/dev/null; then
        printf 'symlink\t%s\t.eidolons/%s/%s\n' "$path" "$name" "$entry"
        return 0
      fi
      rm -f "$path"
    fi
    rm -f "$path"
  fi
  {
    printf '%s\n' '---'
    printf 'name: %s\n' "$folder"
    printf 'description: Load the canonical %s/%s skill from the installed Eidolon package.\n' "$name" "$skill"
    printf '%s\n' 'generated_by: eidolons' '---' ''
    printf 'Load `%s` (canonical). Companion spec: `%s`.\n' \
      ".eidolons/${name}/${entry}" ".eidolons/${name}/SPEC.md"
  } > "$path"
  printf 'pointer\t%s\t.eidolons/%s/%s\n' "$path" "$name" "$entry"
}

# Only former published package names get skill forwarding pointers.
# CLI-only synonyms and pre-cutover aliases are not host registrations.
_eiis_v3_skill_aliases() {
  command -v roster_get >/dev/null || return 0
  roster_get "$1" | jq -r --arg n "$1" '
    select(.name == $n) | (.aliases // []) as $aliases |
    [.versions.releases[]?.provenance.source_repo | strings | split("/") | last |
      ascii_downcase | select(. as $old | $aliases | index($old) != null)] | unique[]'
}

eiis_v3_render_adapters() {
  local name="$1" hosts_csv="$2" root=".eidolons/$1"
  local manifest="$root/manifest.json" receipt="$root/install.receipt.json"
  [[ -f "$manifest" && -f "$root/PERSONA.md" && -f "$root/SPEC.md" ]] || return 1

  local display methodology description host skill entry adapter_lines="" line type path canonical
  methodology="$(jq -r '.methodology // .name' "$manifest")"
  display="$(_eiis_v3_display_name "$name" "$methodology")"
  _eiis_v3_naming_install || return 1
  description="$display methodology agent; canonical content is installed under $root."

  if [[ "$(printf '%s' "$display" | tr '[:lower:]' '[:upper:]')" != "$methodology" ]]; then
    description="$display follows the $methodology methodology; canonical content is installed under $root."
  fi

  # Migrate v1 installer-owned surfaces. These paths are scoped by the
  # member slug; canonical package content is never touched.
  rm -f ".codex/agents/$name.md" ".github/instructions/$name.instructions.md"
  if [[ -d .claude/skills ]]; then
    local old_adapter old_skill declared
    for old_adapter in .claude/skills/${name}-*/SKILL.md; do
      [[ -e "$old_adapter" || -L "$old_adapter" ]] || continue
      old_skill="$(basename "$(dirname "$old_adapter")")"
      old_skill="${old_skill#${name}-}"
      declared="$(jq -r --arg s "$old_skill" '.skills | has($s)' "$manifest")"
      if [[ "$declared" != "true" ]]; then
        rm -f "$old_adapter"
        rmdir "$(dirname "$old_adapter")" 2>/dev/null || true
      fi
    done
  fi
  if [[ -d .cursor/skills ]]; then
    local old_cskill old_cskill_name declared_c
    for old_cskill in .cursor/skills/${name}-*/SKILL.md; do
      [[ -e "$old_cskill" || -L "$old_cskill" ]] || continue
      old_cskill_name="$(basename "$(dirname "$old_cskill")")"
      old_cskill_name="${old_cskill_name#${name}-}"
      declared_c="$(jq -r --arg s "$old_cskill_name" '.skills | has($s)' "$manifest")"
      if [[ "$declared_c" != "true" ]]; then
        rm -f "$old_cskill"
        rmdir "$(dirname "$old_cskill")" 2>/dev/null || true
      fi
    done
  fi

  for host in $(printf '%s' "$hosts_csv" | tr ',' ' '); do
    case "$host" in
      claude-code)
        local claude_tools
        claude_tools="$(_eiis_v3_claude_tools "$name")"
        _eiis_v3_pointer_write ".claude/agents/$name.md" "$name" "$description" \
          "$root/PERSONA.md" "$root/SPEC.md" "$claude_tools" "$display"
        adapter_lines="${adapter_lines}pointer\t.claude/agents/$name.md\t$root/PERSONA.md\n"
        while IFS=$'\t' read -r skill entry; do
          [[ -n "$skill" ]] || continue
          line="$(_eiis_v3_skill_adapter "$name" "$skill" "$entry")"
          adapter_lines="${adapter_lines}${line}\n"
        done < <(jq -r '.skills | to_entries[]? | [.key,.value.entrypoint] | @tsv' "$manifest")
        ;;
      codex)
        mkdir -p .codex/agents
        {
          printf 'name = "%s"\n' "$name"
          printf 'description = "%s"\n' "$description"
          # JSON strings are valid TOML basic strings and escape display metadata.
          printf 'developer_instructions = %s\n' "$(jq -Rn --arg text "Load $root/PERSONA.md and $root/SPEC.md. $(_eiis_v3_naming_instruction "$display")" '$text')"
          printf '# generated_by: eidolons\n'
        } > ".codex/agents/$name.toml"
        adapter_lines="${adapter_lines}pointer\t.codex/agents/$name.toml\t$root/PERSONA.md\n"
        ;;
      copilot)
        _eiis_v3_pointer_write ".github/agents/$name.agent.md" "$name" "$description" \
          "$root/PERSONA.md" "$root/SPEC.md" "" "$display"
        adapter_lines="${adapter_lines}pointer\t.github/agents/$name.agent.md\t$root/PERSONA.md\n"
        ;;
      opencode)
        _eiis_v3_pointer_write ".opencode/agents/$name.md" "$name" "$description" \
          "$root/PERSONA.md" "$root/SPEC.md" "" "$display"
        adapter_lines="${adapter_lines}pointer\t.opencode/agents/$name.md\t$root/PERSONA.md\n"
        ;;
      cursor)
        # Rules (always-available Agent context) + Agents (Task subagents) + Skills.
        _eiis_v3_pointer_write ".cursor/rules/${name}.mdc" "$name" "$description" \
          "$root/PERSONA.md" "$root/SPEC.md" "" "$display"
        adapter_lines="${adapter_lines}pointer\t.cursor/rules/${name}.mdc\t$root/PERSONA.md\n"
        _eiis_v3_cursor_agent_write "$name" "$description" "$root" "$display"
        adapter_lines="${adapter_lines}pointer\t.cursor/agents/${name}.md\t$root/PERSONA.md\n"
        while IFS=$'\t' read -r skill entry; do
          [[ -n "$skill" ]] || continue
          line="$(_eiis_v3_cursor_skill_adapter "$name" "$skill" "$entry")"
          adapter_lines="${adapter_lines}${line}\n"
        done < <(jq -r '.skills | to_entries[]? | [.key,.value.entrypoint] | @tsv' "$manifest")
        ;;
    esac
  done

  local alias aliases="" dir
  if [[ ",$hosts_csv," == *,cursor,* || ",$hosts_csv," == *,claude-code,* ]]; then
    aliases="$(_eiis_v3_skill_aliases "$name" 2>/dev/null || true)"
  fi
  while IFS= read -r alias; do
    [[ "$alias" =~ ^[a-z][a-z0-9-]*$ ]] || continue
    for host in claude-code cursor; do
      [[ ",$hosts_csv," == *",$host,"* ]] || continue
      dir=".cursor/skills"
      [[ "$host" != claude-code ]] || dir=".claude/skills"
      while IFS=$'\t' read -r skill entry; do
        [[ -n "$skill" ]] || continue
        path="$dir/$alias-$skill/SKILL.md"
        if [[ -L "$path" || -L "$dir" || -L "${path%/*}" || -L "${dir%/*}" ]]; then
          warn "Unsafe alias path $path"
          return 1
        fi
        if [[ -e "$path" ]] && ! { grep -Fxq 'generated_by: eidolons' "$path" &&
          grep -Fq "$root/$entry" "$path"; }; then
          warn "Unmanaged alias path $path"
          return 1
        fi
        _eiis_v3_pointer_write "$path" "$alias-$skill" "Load the canonical $name/$skill skill." \
          "$root/$entry" "$root/SPEC.md"
        adapter_lines="${adapter_lines}pointer\t$path\t$root/$entry\n"
      done < <(jq -r '.skills | to_entries[]? | [.key,.value.entrypoint] | @tsv' "$manifest")
    done
  done <<<"$aliases"

  if [[ -f "$receipt" ]]; then
    local adapters='[]' tmp
    while IFS=$'\t' read -r type path canonical; do
      [[ -n "$type" ]] || continue
      case "$path" in
        .claude/*) host="claude-code" ;; .codex/*) host="codex" ;;
        .github/*) host="copilot" ;; .opencode/*) host="opencode" ;;
        .cursor/*) host="cursor" ;; *) host="raw" ;;
      esac
      adapters="$(printf '%s' "$adapters" | jq -c --arg h "$host" --arg p "$path" --arg t "$type" --arg c "$canonical" '. + [{host:$h,path:$p,type:$t,canonical:$c}]')"
    done <<EOF
$(printf '%b' "$adapter_lines")
EOF
    tmp="$(mktemp)"
    jq --argjson adapters "$adapters" '.adapters = $adapters' "$receipt" > "$tmp" && mv "$tmp" "$receipt"
  fi
}

eiis_v3_check_pointer() {
  local path="$1" canonical="$2"
  [[ -f "$path" ]] || return 1
  [[ "$(wc -c < "$path" | tr -d ' ')" -le "$EIIS_V3_POINTER_MAX_BYTES" ]] || return 1
  grep -qF 'generated_by: eidolons' "$path" || return 1
  grep -qF "$canonical" "$path" || return 1
  ! grep -qF '<!-- eidolon:' "$path"
}
