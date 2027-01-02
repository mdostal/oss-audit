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
# Emits findings, blocking count, warning_count and blocker.
# Fixtures, documentation paths, placeholder users and reviewed baseline entries
# remain visible as warnings; ignored lines are dropped entirely.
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

    rg --json -g '!.git' -g '!*.lock' -g '!node_modules' \
      --pcre2 "$pattern" "$repo_path" > "$rg_out_file" 2>/dev/null || true

    [[ ! -s "$rg_out_file" ]] && continue

    jq -s --arg category "$category" --arg repo_path "$repo_path" '
        [ .[] | select(.type == "match") | .data |
          {
            file: (.path.text | ltrimstr($repo_path + "/")),
            line: .line_number,
            category: $category,
            match: (.lines.text | rtrimstr("\n")),
            placeholder: ($category == "local-path" and
              all(.submatches[]; .match.text |
                test("^/(Users|home)/(user|username|name|yourname|your-user|example)(/|$)"; "i")))
          }
        ]
      ' "$rg_out_file" > "$new_findings_file"

    jq -s '.[0] + .[1]' "$findings_file" "$new_findings_file" > "$merged_file"
    mv "$merged_file" "$findings_file"
  done

  oss_audit_drop_ignored < "$findings_file" | oss_audit_tag_fixture_paths > "$filtered_file"

  jq -n --slurpfile findings "$filtered_file" --argjson baseline "${OSS_AUDIT_BASELINE:-null}" '
    ($findings[0] | map(
      . as $finding |
      ([$baseline.hardcoded[]? | select(.file == $finding.file and
        .category == $finding.category and .match == $finding.match)] | first) as $accepted |
      if .is_fixture_path then . + {warning_reason: "test-fixture"}
      elif .category == "local-path" and (.file | test("(^|/)(docs?|documentation)/|\\.(md|rst|txt|adoc|html)$"; "i"))
        then . + {warning_reason: "documentation-path"}
      elif .placeholder then . + {warning_reason: "placeholder-user"}
      elif $accepted != null then . + {warning_reason: "baseline", baseline_reason: $accepted.reason}
      else . end | del(.placeholder)
    )) as $classified |
    ($classified | map(select(has("warning_reason") | not)) | length) as $blocking_count |
    {
      findings: $classified,
      warning_count: (($classified | length) - $blocking_count),
      count: $blocking_count,
      blocker: ($blocking_count > 0)
    }
  '
}
