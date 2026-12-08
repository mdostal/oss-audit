#!/usr/bin/env bash
# Hardcoded local paths / internal hostnames / internal IPs.
set -uo pipefail

OSS_AUDIT_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./common.sh
source "$OSS_AUDIT_LIB_DIR/common.sh"

# One ripgrep (PCRE2) pattern per finding category, checked in order.
# Defaults are generic: user home paths, private/CGNAT IPv4 ranges, and
# Tailscale tailnet hostnames. Add environment-specific entries (one
# `category:pattern` per line) via OSS_AUDIT_EXTRA_HARDCODED_PATTERNS.
OSS_AUDIT_HARDCODED_PATTERNS=(
  'local-path:(?<![\w.])/(Users|home)/(?!<)[A-Za-z0-9._-]+(/|\b)'
  'internal-ip:\b(10\.\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}|100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.\d{1,3}\.\d{1,3})\b'
  'internal-host:\b(tail[0-9a-f]{6}|[A-Za-z0-9-]+\.[A-Za-z0-9-]+\.ts\.net)\b'
)
if [[ -n "${OSS_AUDIT_EXTRA_HARDCODED_PATTERNS:-}" ]]; then
  while IFS= read -r _oss_audit_extra; do
    [[ -n "$_oss_audit_extra" ]] && OSS_AUDIT_HARDCODED_PATTERNS+=("$_oss_audit_extra")
  done <<< "$OSS_AUDIT_EXTRA_HARDCODED_PATTERNS"
  unset _oss_audit_extra
fi

# run_hardcoded_scan <repo_path>
# Emits: {findings: [{file, line, category, match, is_fixture_path}], count, blocker}
# `count`/`blocker` only reflect non-fixture-path, non-ignore-marked findings;
# fixture-path findings still appear in `findings` for transparency.
run_hardcoded_scan() {
  local repo_path="$1"
  local tmp_dir findings_file rg_out_file new_findings_file merged_file filtered_file

  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "$tmp_dir"' RETURN

  findings_file="$tmp_dir/findings.json"
  rg_out_file="$tmp_dir/rg.out"
  new_findings_file="$tmp_dir/new-findings.json"
  merged_file="$tmp_dir/merged.json"
  filtered_file="$tmp_dir/filtered.json"
  printf '[]\n' > "$findings_file"

  local entry pattern category
  for entry in "${OSS_AUDIT_HARDCODED_PATTERNS[@]}"; do
    category="${entry%%:*}"
    pattern="${entry#*:}"

    rg -n --no-heading -g '!.git' -g '!*.lock' -g '!node_modules' \
      --pcre2 "$pattern" "$repo_path" > "$rg_out_file" 2>/dev/null || true

    [[ ! -s "$rg_out_file" ]] && continue

    jq -Rn --arg category "$category" --arg repo_path "$repo_path" '
        [ inputs | select(length > 0) |
          split(":") as $parts
          | {
              file: ($parts[0] | ltrimstr($repo_path) | ltrimstr("/")),
              line: ($parts[1] | tonumber),
              category: $category,
              match: ($parts[2:] | join(":") | .[0:200])
            }
        ]
      ' "$rg_out_file" > "$new_findings_file"

    jq -s '.[0] + .[1]' "$findings_file" "$new_findings_file" > "$merged_file"
    mv "$merged_file" "$findings_file"
  done

  oss_audit_drop_ignored < "$findings_file" | oss_audit_tag_fixture_paths > "$filtered_file"

  jq -n --slurpfile findings "$filtered_file" '
    ($findings[0] | map(select(.is_fixture_path | not)) | length) as $blocking_count |
    {
      findings: $findings[0],
      count: $blocking_count,
      blocker: ($blocking_count > 0)
    }
  '
}
