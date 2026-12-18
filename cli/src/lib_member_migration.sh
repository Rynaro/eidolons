#!/usr/bin/env bash
# A member alias can refer to two different package layouts. Only stage a
# migration when identities disagree or a peer upgrade must retain v3 pins.
member_migration_plan() {
  local mode="$1" work="${2:-}" aliases manifest lock='{}' candidates name spec version native
  MEMBER_RENAME_PLAN=""
  [[ -z "${_EIDOLONS_STAGED_MEMBERS:-}" ]] || return 0
  aliases="$(member_aliases_json)" || return 1
  manifest="$(yaml_to_json "$PROJECT_MANIFEST")" || return 1
  if [[ -f "$PROJECT_LOCK" ]]; then lock="$(yaml_to_json "$PROJECT_LOCK")" || return 1; fi

  # Only consider rows with a registered alias, keeping older catalogues
  # and ordinary installations on the existing sync/upgrade path.
  candidates="$(jq -r --argjson a "$aliases" '
    .members[]? | . as $m |
    select([$a[] | select(. == $a[$m.name])] | length > 1) |
    [.name, .version] | @tsv' <<<"$manifest")" || return 1
  [[ -n "$candidates" ]] || return 0
  local rows="" changed=false
  if jq -e --argjson a "$aliases" '
    [.members[]? | select($a[.name] != null)] | group_by($a[.name]) |
    any(.[]; length > 1 and (map(.version) | unique | length > 1))' <<<"$manifest" >/dev/null; then
    warn "Conflicting version constraints for aliases of the same member"
    return 1
  fi
  while IFS=$'\t' read -r name spec; do
    if [[ "$mode" == upgrade ]]; then
      version="$(awk -v n="$name" '$1 == n {print $2; exit}' <<<"$work")"
      [[ -n "$version" ]] || continue
    else
      version="$(resolve_version_constraint "$name" "$spec")" || return 1
    fi
    native="$(release_member_name "$name" "$version")" || return 1
    rows+="$name"$'\t'"$native"$'\t'"$version"$'\n'
    if [[ "$native" != "$name" ]] || jq -e --argjson a "$aliases" --arg n "$name" '
      any(.members[]?; .name != $n and $a[.name] == $a[$n])' <<<"$lock" >/dev/null; then
      changed=true
      printf '  Member rename: %s → %s@%s (.eidolons/%s)\n' "$name" "$native" "$version" "$native" >&2
    fi
  done <<<"$candidates"
  if [[ "$changed" == true ]]; then
    MEMBER_RENAME_PLAN="$rows"
  elif [[ "$mode" == upgrade && -n "$work" && -z "$rows" ]] &&
       jq -e 'any(.members[]?; .install_receipt_sha256 != null)' <<<"$lock" >/dev/null; then
    # Only peers are upgrading. The legacy upgrade writer drops v3 receipt
    # fields from pinned members. Use the same targeted sync and lock merge.
    while IFS=$'\t' read -r name version; do
      MEMBER_RENAME_PLAN+="$name"$'\t'"$name"$'\t'"$version"$'\n'
    done <<<"$work"
  fi
}

member_migration_apply() {
  [[ -n "$MEMBER_RENAME_PLAN" ]] || return 0
  command -v python3 >/dev/null || die "python3 is needed to stage a member rename."
  # Re-use the real sync generators in isolation. The staging program owns
  # rollback and handles dry-run without touching either manifest or lock.
  # Match the resolver's aliases, including those for pre-transition rosters.
  local catalogue
  catalogue="$(member_catalogue_json)" || die "Could not load the member catalogue"
  python3 "$SELF_DIR/member_migration.py" "$MEMBER_RENAME_PLAN" \
    "${1:-}" "$DRY_RUN" "${STRICT_HOSTS_CLI:-}" <<<"$catalogue" || exit $?
  # The staged sync cannot see the real project's old mirrors. Retire them
  # only once the staged files have been committed successfully.
  if [[ "$DRY_RUN" != true && -f "$NEXUS/EIDOLONS.md" ]]; then
    . "$SELF_DIR/lib_cortex.sh"
    cortex_finish_sync
  fi
  exit 0
}
