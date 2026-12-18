#!/usr/bin/env bash
# Project paths are independent of the nexus checkout and its roster channel.
CORTEX_TABLES=".eidolons/methodologies/cortex"

# Check before member installers or standalone adapters write into the project.
cortex_check_paths() {
  local path
  for path in .eidolons .eidolons/cortex .eidolons/methodologies "$CORTEX_TABLES" EIDOLONS.md; do
    if [[ -L "$path" ]]; then
      printf 'Refusing to install through symlink: %s\n' "$path" >&2
      return 1
    fi
  done
}

# Render project-relative references in the entrypoint and between tables.
# Older roster channels also carry the original agent-naming pointer.
_cortex_render() {
  sed -e 's|(`methodology/cortex/agent-naming[.]md` in the nexus checkout)|(shared by all hosts)|' \
      -e "s|methodology/cortex/|$CORTEX_TABLES/|g" \
      -e "s|[.]eidolons/cortex/agent-naming[.]md|$CORTEX_TABLES/agent-naming.md|g" "$1"
}

_cortex_write() {
  local src="$1" dst="$2" tmp
  [[ ! -L "$dst" && ! -d "$dst" ]] || die "Unsafe cortex destination: $dst"
  [[ ! "$src" -ef "$dst" ]] || return 0
  if [[ -f "$dst" ]] && _cortex_render "$src" | cmp -s - "$dst"; then
    return 0
  fi
  tmp="$(mktemp "$dst.XXXXXX")"
  if ! _cortex_render "$src" > "$tmp"; then
    rm -f "$tmp"
    die "Could not render $src"
  fi
  chmod 0644 "$tmp"
  mv -f "$tmp" "$dst"
  ok "Installed cortex file → $dst"
}

cortex_install() {
  local nexus="$1" src link=.eidolons/cortex/EIDOLONS.md
  cortex_check_paths
  if [[ -d "$nexus/methodology/cortex" ]]; then
    mkdir -p "$CORTEX_TABLES"
    for src in "$nexus"/methodology/cortex/*.md; do
      [[ -f "$src" ]] || continue
      _cortex_write "$src" "$CORTEX_TABLES/${src##*/}"
    done
  fi
  _cortex_write "$nexus/EIDOLONS.md" EIDOLONS.md

  # EIIS v3 keeps the old entrypoint as a relative link only.
  mkdir -p .eidolons/cortex
  if [[ ! -L "$link" || "$(readlink "$link")" != "../../EIDOLONS.md" ]]; then
    rm -f "$link"
    ln -s ../../EIDOLONS.md "$link"
    ok "Linked cortex compatibility path → $link"
  fi
}

# A targeted upgrade can leave a pinned member's old adapter in use.
_cortex_needs_naming_link() {
  local adapter
  for adapter in .claude/agents/*.md .codex/agents/*.toml .cursor/agents/*.md \
      .cursor/rules/*.mdc .github/agents/*.agent.md .opencode/agents/*.md; do
    [[ -f "$adapter" && ! -L "$adapter" ]] || continue
    if grep -Fq '.eidolons/cortex/agent-naming.md' "$adapter"; then
      return 0
    fi
  done
  return 1
}

# Retire only known tables with the exact shipped contents. Never follow a
# project symlink, remove edited files, or prune the nexus source directory.
cortex_prune_tables() {
  local dir src file removed
  for dir in "$@"; do
    [[ -d "$dir" && ! -L "$dir" && ! -L "${dir%/*}" && ! -L .eidolons ]] || continue
    [[ ! "$dir" -ef "$NEXUS/methodology/cortex" ]] || continue
    removed=false
    for src in "$NEXUS"/methodology/cortex/*.md; do
      file="$dir/${src##*/}"
      [[ -f "$src" && ! -L "$file" && -f "$file" ]] || continue
      if cmp -s "$src" "$file" || _cortex_render "$src" | cmp -s - "$file"; then
        rm -f "$file"
        removed=true
      else
        warn "Preserved modified cortex table: $file"
      fi
    done
    if [[ "$removed" == true ]]; then
      rmdir "$dir" 2>/dev/null || true
      [[ "$dir" == .eidolons/cortex ]] || rmdir "${dir%/*}" 2>/dev/null || true
    fi
  done
}

cortex_finish_sync() {
  # A nexus checkout has its own source tree, even with a different cache.
  if [[ ! -f cli/src/sync.sh || ! -f roster/index.yaml ]]; then
    cortex_prune_tables methodology/cortex methodologies/cortex
  fi
  local old=.eidolons/cortex/agent-naming.md target=../methodologies/cortex/agent-naming.md
  if [[ -L "$old" && "$(readlink "$old")" == "$target" ]] && ! _cortex_needs_naming_link; then
    rm -f "$old"
  elif [[ -f "$old" && ! -L "$old" && -f "$CORTEX_TABLES/agent-naming.md" ]] &&
      cmp -s "$old" "$CORTEX_TABLES/agent-naming.md" && _cortex_needs_naming_link; then
    ln -sf "$target" "$old"
  fi
  cortex_prune_tables .eidolons/cortex
  # Refresh only the managed block on projects initialized by an older CLI.
  if [[ -f .gitignore && ! -L .gitignore ]] &&
      grep -Fxq '# <!-- eidolon:gitignore start -->' .gitignore &&
      grep -Fxq '# <!-- eidolon:gitignore end -->' .gitignore &&
      ! grep -Fxq '!/.eidolons/methodologies/' .gitignore; then
    apply_eidolons_gitignore
  fi
}
