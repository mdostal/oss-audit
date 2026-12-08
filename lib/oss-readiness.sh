#!/usr/bin/env bash
# OSS readiness: LICENSE, README, no leaked non-public references.
set -uo pipefail

OSS_AUDIT_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./common.sh
source "$OSS_AUDIT_LIB_DIR/common.sh"

# Case-insensitive substrings that typically indicate leaked non-public company or customer content.
# Add your own client/company names via OSS_AUDIT_EXTRA_PROPRIETARY_MARKERS
# (a ripgrep alternation, e.g. '\bACME\b|\bGlobex\b').
OSS_AUDIT_PROPRIETARY_MARKERS='client[_-]?secret|\bconfidential\b|\bproprietary\b|internal[- ]only'
if [[ -n "${OSS_AUDIT_EXTRA_PROPRIETARY_MARKERS:-}" ]]; then
  OSS_AUDIT_PROPRIETARY_MARKERS="$OSS_AUDIT_PROPRIETARY_MARKERS|$OSS_AUDIT_EXTRA_PROPRIETARY_MARKERS"
fi

# run_oss_readiness <repo_path>
# Emits: {license_present, readme_present, readme_non_empty, proprietary_refs: [...], blocker}
run_oss_readiness() {
  local repo_path="$1"

  local license_present="false"
  if find "$repo_path" -maxdepth 1 -iname 'LICENSE*' -not -path '*/.git/*' 2>/dev/null | grep -q .; then
    license_present="true"
  fi

  local readme_file
  readme_file="$(find "$repo_path" -maxdepth 1 -iname 'README*' -not -path '*/.git/*' 2>/dev/null | head -n1)"

  local readme_present="false"
  local readme_non_empty="false"
  if [[ -n "$readme_file" ]]; then
    readme_present="true"
    # Non-empty means more than just a title line / whitespace.
    local content_chars
    content_chars="$(tr -d '[:space:]#=-' < "$readme_file" | wc -c | tr -d ' ')"
    if [[ "${content_chars:-0}" -gt 40 ]]; then
      readme_non_empty="true"
    fi
  fi

  local proprietary_refs
  proprietary_refs="$(
    rg -n --no-heading -i -g '!.git' -g '!node_modules' -g '!*.lock' \
      "$OSS_AUDIT_PROPRIETARY_MARKERS" "$repo_path" 2>/dev/null \
      | jq -R -s --arg repo_path "$repo_path" '
          rtrimstr("\n") | split("\n") | map(select(length > 0)) | map(
            split(":") as $parts
            | {
                file: ($parts[0] | ltrimstr($repo_path) | ltrimstr("/")),
                line: ($parts[1] | tonumber),
                match: ($parts[2:] | join(":") | .[0:200])
              }
          )
        ' 2>/dev/null
  )"
  [[ -z "$proprietary_refs" ]] && proprietary_refs="[]"
  proprietary_refs="$(echo "$proprietary_refs" | oss_audit_drop_ignored | oss_audit_tag_fixture_paths)"

  jq -n \
    --argjson license_present "$license_present" \
    --argjson readme_present "$readme_present" \
    --argjson readme_non_empty "$readme_non_empty" \
    --argjson proprietary_refs "$proprietary_refs" '
    ($proprietary_refs | map(select(.is_fixture_path | not)) | length > 0) as $has_blocking_refs |
    {
      license_present: $license_present,
      readme_present: $readme_present,
      readme_non_empty: $readme_non_empty,
      proprietary_refs: $proprietary_refs,
      blocker: (
        ($license_present | not)
        or ($readme_present | not)
        or ($readme_non_empty | not)
        or $has_blocking_refs
      )
    }
  '
}
