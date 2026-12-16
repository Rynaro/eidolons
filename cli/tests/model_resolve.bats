#!/usr/bin/env bats
#
# cli/tests/model_resolve.bats — model resolution algorithm tests.
#
# Stories:
#   DEFAULTS   default install resolves FORGE defaults per Eidolon.
#   PRECEDENCE pin > calibration > profile-base.
#   RESOLVE-UP missing tier resolves UP (light→standard→deep).
#   CLASS-DEF  unknown/absent Eidolon falls back to class default (standard).
#   HOST-INAPPLICABLE profile with wrong applies_to_hosts: resolve OK, wiring skip.
#
# Tests source lib_model_resolve.sh directly; no exec delegation needed.
# Bash 3.2 compatible; no associative arrays, no ${var,,}, no readarray.

load helpers

RESOLVE_LIB="$EIDOLONS_ROOT/cli/src/lib_model_resolve.sh"
PROFILES_FILE="$EIDOLONS_ROOT/roster/model-profiles.yaml"
ROUTING_FILE="$EIDOLONS_ROOT/roster/routing.yaml"

_json_from_yaml() {
  local file="$1"
  if command -v yq >/dev/null 2>&1; then
    yq eval -o json "$file"
  else
    python3 -c "import sys,json,yaml; print(json.dumps(yaml.safe_load(open('$file').read())))"
  fi
}

_init_resolve() {
  # Source lib.sh first (provides yaml_to_json etc).
  # shellcheck source=/dev/null
  . "$EIDOLONS_ROOT/cli/src/lib.sh"
  # shellcheck source=/dev/null
  . "$RESOLVE_LIB"
  export PROFILES_JSON="$(_json_from_yaml "$PROFILES_FILE")"
  export ROUTING_JSON="$(_json_from_yaml "$ROUTING_FILE")"
  export CONSUMER_JSON='{}'
  model_resolve_init
}

# ─── DEFAULTS ─────────────────────────────────────────────────────────────────

@test "resolve: ramza resolves to deep tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for ramza)"
  [ "$tier" = "deep" ]
}

@test "resolve: ignis and forge resolve to deep tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for ignis)"
  [ "$(model_tier_for forge)" = "$tier" ]
  [ "$tier" = "deep" ]
}

@test "resolve: nashu and vigil resolve to deep tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for nashu)"
  [ "$(model_tier_for vigil)" = "$tier" ]
  [ "$tier" = "deep" ]
}

@test "resolve: locke and atlas resolve to standard tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for locke)"
  [ "$(model_tier_for atlas)" = "$tier" ]
  [ "$tier" = "standard" ]
}

@test "resolve: vivi resolves to standard tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for vivi)"
  [ "$tier" = "standard" ]
}

@test "resolve: orran and idg resolve to light tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for orran)"
  [ "$(model_tier_for idg)" = "$tier" ]
  [ "$tier" = "light" ]
}

@test "resolve: kupo resolves to light tier" {
  _init_resolve
  local tier
  tier="$(model_tier_for kupo)"
  [ "$tier" = "light" ]
}

@test "resolve: all current Eidolons map to Luna, Sol, or Astra under openai" {
  _init_resolve
  CONSUMER_JSON='{"models":{"profile":"openai"}}'
  export CONSUMER_JSON
  local pair id expected actual
  for pair in \
    ramza:gpt-6.3-astra ignis:gpt-6.3-astra nashu:gpt-6.3-astra \
    locke:gpt-6.2-sol vivi:gpt-6.2-sol gilgamesh:gpt-6.2-sol \
    orran:gpt-6-luna kupo:gpt-6-luna; do
    id="${pair%%:*}"
    expected="${pair#*:}"
    actual="$(model_resolve_for "$id" | cut -f1)"
    [ "$actual" = "$expected" ]
  done
}

@test "resolve: ramza default anthropic profile resolves model" {
  _init_resolve
  local line em
  line="$(model_resolve_for ramza)"
  em="$(printf '%s' "$line" | cut -f1)"
  # Should be non-empty (vendor string from anthropic profile deep tier).
  [ -n "$em" ]
}

@test "resolve: atlas default anthropic profile resolves model" {
  _init_resolve
  local line em
  line="$(model_resolve_for atlas)"
  em="$(printf '%s' "$line" | cut -f1)"
  [ -n "$em" ]
}

@test "resolve: idg default anthropic profile resolves model" {
  _init_resolve
  local line em
  line="$(model_resolve_for idg)"
  em="$(printf '%s' "$line" | cut -f1)"
  [ -n "$em" ]
}

@test "resolve: source is roster-tier for ramza (has per-id entry)" {
  _init_resolve
  local line src
  line="$(model_resolve_for ramza)"
  src="$(printf '%s' "$line" | cut -f4)"
  [ "$src" = "roster-tier" ]
}

# ─── PRECEDENCE ───────────────────────────────────────────────────────────────

@test "resolve: per-member PIN wins over profile (source=pin)" {
  _init_resolve
  CONSUMER_JSON='{"models":{"members":{"ramza":{"model":"my-custom-model"}}}}'
  export CONSUMER_JSON
  local line em src
  line="$(model_resolve_for ramza)"
  em="$(printf '%s' "$line" | cut -f1)"
  src="$(printf '%s' "$line" | cut -f4)"
  [ "$em" = "my-custom-model" ]
  [ "$src" = "pin" ]
}

@test "resolve: calibration wins over profile base (source=calibration)" {
  _init_resolve
  # Set calibration for deep tier.
  CONSUMER_JSON='{"models":{"calibration":{"deep":"calibrated-deep-model"}}}'
  export CONSUMER_JSON
  # ramza is deep → should use calibration.
  local line em src
  line="$(model_resolve_for ramza)"
  em="$(printf '%s' "$line" | cut -f1)"
  src="$(printf '%s' "$line" | cut -f4)"
  [ "$em" = "calibrated-deep-model" ]
  [ "$src" = "calibration" ]
}

@test "resolve: PIN wins over calibration" {
  _init_resolve
  CONSUMER_JSON='{"models":{"calibration":{"deep":"calibrated-model"},"members":{"ramza":{"model":"pinned-model"}}}}'
  export CONSUMER_JSON
  local line em src
  line="$(model_resolve_for ramza)"
  em="$(printf '%s' "$line" | cut -f1)"
  src="$(printf '%s' "$line" | cut -f4)"
  [ "$em" = "pinned-model" ]
  [ "$src" = "pin" ]
}

@test "resolve: consumer per-member tier override changes resolved tier" {
  _init_resolve
  # Force ramza (normally deep) down to standard.
  CONSUMER_JSON='{"models":{"members":{"ramza":{"tier":"standard"}}}}'
  export CONSUMER_JSON
  local tier
  tier="$(model_tier_for ramza)"
  [ "$tier" = "standard" ]
}

@test "resolve: consumer profile selection propagates to resolved profile" {
  _init_resolve
  CONSUMER_JSON='{"models":{"profile":"openai"}}'
  export CONSUMER_JSON
  local line profile
  line="$(model_resolve_for ramza)"
  profile="$(printf '%s' "$line" | cut -f3)"
  [ "$profile" = "openai" ]
}

# ─── RESOLVE-UP ───────────────────────────────────────────────────────────────

@test "resolve: light tier resolves UP when only standard+deep present in profile" {
  _init_resolve
  # Build a custom profile with no light tier.
  PROFILES_JSON='{"schema_version":1,"default_profile":"nolite","profiles":{"nolite":{"tiers":{"standard":"std-model","deep":"deep-model"}}}}'
  export PROFILES_JSON
  local model
  model="$(model_profile_lookup nolite light)"
  # Should resolve UP to standard.
  [ "$model" = "std-model" ]
}

@test "resolve: deep-only profile: all tiers resolve to deep model" {
  _init_resolve
  PROFILES_JSON='{"schema_version":1,"default_profile":"deeponly","profiles":{"deeponly":{"tiers":{"deep":"the-deep-model"}}}}'
  export PROFILES_JSON
  local lm sm dm
  lm="$(model_profile_lookup deeponly light)"
  sm="$(model_profile_lookup deeponly standard)"
  dm="$(model_profile_lookup deeponly deep)"
  [ "$lm" = "the-deep-model" ]
  [ "$sm" = "the-deep-model" ]
  [ "$dm" = "the-deep-model" ]
}

@test "resolve: missing deep tier returns non-zero (hard miss)" {
  _init_resolve
  PROFILES_JSON='{"schema_version":1,"default_profile":"incomplete","profiles":{"incomplete":{"tiers":{}}}}'
  export PROFILES_JSON
  run model_profile_lookup incomplete deep
  [ "$status" -ne 0 ]
}

# ─── CLASS-DEFAULT ────────────────────────────────────────────────────────────

@test "resolve: unknown Eidolon falls back to class default (standard)" {
  _init_resolve
  local tier
  tier="$(model_tier_for nonexistent-eidolon-xyz)"
  [ "$tier" = "standard" ]
}

@test "resolve: class default source is class-default" {
  _init_resolve
  local src
  src="$(model_tier_source nonexistent-eidolon-xyz)"
  [ "$src" = "class-default" ]
}

# ─── HOST-INAPPLICABLE ────────────────────────────────────────────────────────

@test "resolve: profile lookup succeeds for inapplicable host (resolution still works)" {
  _init_resolve
  # anthropic applies_to_hosts=[claude-code]; codex is not in the list.
  # But resolution itself (model string) should still return a value.
  local line em
  line="$(model_resolve_for atlas)"
  em="$(printf '%s' "$line" | cut -f1)"
  [ -n "$em" ]
}

@test "resolve: model_profile_applies_to_host returns false for wrong host" {
  _init_resolve
  # anthropic applies_to_hosts should NOT include codex.
  run model_profile_applies_to_host anthropic codex
  [ "$status" -ne 0 ]
}

@test "resolve: model_profile_applies_to_host returns true for correct host" {
  _init_resolve
  # anthropic applies_to_hosts should include claude-code.
  run model_profile_applies_to_host anthropic claude-code
  [ "$status" -eq 0 ]
}

@test "resolve: openai applies to codex" {
  _init_resolve
  run model_profile_applies_to_host openai codex
  [ "$status" -eq 0 ]
}

@test "resolve: openai does not apply to claude-code" {
  _init_resolve
  run model_profile_applies_to_host openai claude-code
  [ "$status" -ne 0 ]
}

# Profile member effort defaults are weaker than every consumer effort override.
@test "resolve: OpenAI RAMZA uses high effort while other members keep tier effort" {
  _init_resolve
  local pair id expected
  for pair in ramza:high ignis:medium nashu:medium locke:medium vivi:medium gilgamesh:medium orran:low kupo:low; do
    id="${pair%%:*}"
    expected="${pair#*:}"
    run model_resolve_for_host "$id" codex
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | cut -f5)" = "$expected" ]
  done
}

@test "resolve: consumer efforts override profile member defaults in specificity order" {
  _init_resolve
  CONSUMER_JSON='{"models":{"hosts":{"codex":{"reasoning_effort":"low","members":{"ramza":{"reasoning_effort":"max"}}}},"members":{"ramza":{"reasoning_effort":"xhigh"}}}}'
  run model_resolve_for_host ramza codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f5)" = "max" ]
  CONSUMER_JSON="$(printf '%s' "$CONSUMER_JSON" | jq 'del(.models.hosts.codex.members.ramza.reasoning_effort)')"
  run model_resolve_for_host ramza codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f5)" = "xhigh" ]
  CONSUMER_JSON="$(printf '%s' "$CONSUMER_JSON" | jq 'del(.models.members.ramza.reasoning_effort)')"
  run model_resolve_for_host ramza codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f5)" = "low" ]
}

@test "resolve: profile member efforts follow the selected profile and support any member" {
  _init_resolve
  PROFILES_JSON="$(printf '%s' "$PROFILES_JSON" | jq '.profiles.alternative = {applies_to_hosts:["codex"],tiers:{standard:"standard-model",deep:"deep-model"},reasoning_effort:{standard:"low",deep:"medium"},members:{vivi:{reasoning_effort:"high"}}}')"
  CONSUMER_JSON='{"models":{"hosts":{"codex":{"profile":"alternative"}}}}'
  run model_resolve_for_host ramza codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f5)" = "medium" ]
  run model_resolve_for_host vivi codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f5)" = "high" ]
  run model_resolve_for_host ramza claude-code
  [ "$status" -eq 0 ]
  [ -z "$(printf '%s' "$output" | cut -f5)" ]
}

@test "resolve: profile member effort remains default with a model pin or tier override" {
  _init_resolve
  CONSUMER_JSON='{"models":{"members":{"ramza":{"model":"pinned-model","tier":"standard"}}}}'
  run model_resolve_for_host ramza codex
  [ "$status" -eq 0 ]
  [ "$(printf '%s' "$output" | cut -f1)" = "pinned-model" ]
  [ "$(printf '%s' "$output" | cut -f2)" = "standard" ]
  [ "$(printf '%s' "$output" | cut -f5)" = "high" ]
}

@test "resolve: Claude auto-selection stays anthropic and never opts into Fable" {
  _init_resolve
  local id
  for id in $(model_list_ids); do
    run model_resolve_for_host "$id" claude-code
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | cut -f3)" = "anthropic" ]
    [ "$(printf '%s' "$output" | cut -f1)" != "fable" ]
  done
}

@test "resolve: Claude Pro and Max only differ for deep members" {
  _init_resolve
  local profile id expected
  for profile in anthropic-pro anthropic-max; do
    CONSUMER_JSON="$(jq -nc --arg p "$profile" '{models:{hosts:{"claude-code":{profile:$p}}}}')"
    for id in $(model_list_ids); do
      case "$(model_tier_for "$id")" in
        light) expected=haiku ;;
        standard) expected=sonnet ;;
        deep)
          expected=opus
          [ "$profile" != "anthropic-max" ] || expected=fable
          ;;
      esac
      run model_resolve_for_host "$id" claude-code
      [ "$status" -eq 0 ]
      [ "$(printf '%s' "$output" | cut -f1)" = "$expected" ]
      [ "$(printf '%s' "$output" | cut -f3)" = "$profile" ]
    done
  done
}
