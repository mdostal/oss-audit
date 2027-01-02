#!/usr/bin/env bash
# Aggregate per-dimension findings into one structured report + human summary.
set -uo pipefail

# build_report <repo_path> <secrets_json> <hardcoded_json> <env_json> <readiness_json> <scanned_at>
# Emits the final per-repo JSON report on stdout.
build_report() {
  local repo_path="$1" secrets_json="$2" hardcoded_json="$3" env_json="$4" readiness_json="$5" scanned_at="$6"
  local tmp_dir secrets_file hardcoded_file env_file readiness_file

  tmp_dir="$(mktemp -d)"
  trap 'rm -rf "$tmp_dir"' RETURN

  secrets_file="$tmp_dir/secrets.json"
  hardcoded_file="$tmp_dir/hardcoded.json"
  env_file="$tmp_dir/env.json"
  readiness_file="$tmp_dir/readiness.json"
  printf '%s\n' "$secrets_json" > "$secrets_file"
  printf '%s\n' "$hardcoded_json" > "$hardcoded_file"
  printf '%s\n' "$env_json" > "$env_file"
  printf '%s\n' "$readiness_json" > "$readiness_file"

  jq -n \
    --arg repo "$repo_path" \
    --arg scanned_at "$scanned_at" \
    --slurpfile secrets "$secrets_file" \
    --slurpfile hardcoded "$hardcoded_file" \
    --slurpfile env "$env_file" \
    --slurpfile readiness "$readiness_file" '
    {
      repo: $repo,
      scanned_at: $scanned_at,
      secrets: $secrets[0],
      hardcoded: $hardcoded[0],
      env_hygiene: $env[0],
      readiness: $readiness[0],
      go_no_go: (
        if (any([$secrets[0], $hardcoded[0], $env[0], $readiness[0]][];
          type != "object" or (.blocker | type) != "boolean" or .error != null)
          or $secrets[0].tool_available != true)
        then "INCOMPLETE"
        elif ($secrets[0].blocker or $hardcoded[0].blocker or $env[0].blocker or $readiness[0].blocker)
        then "NO-GO"
        else "GO"
        end
      )
    }
  '
}

# print_summary <report_json>
# Emits a human-readable summary to stdout.
print_summary() {
  local report_json="$1"

  echo "$report_json" | jq -r '
    "=== OSS Audit: \(.repo) ===",
    "Scanned: \(.scanned_at)",
    "",
    "Secrets:     \(if .secrets.tool_available and (.secrets.error == null) then "\(.secrets.real_count) real, \(.secrets.filtered_count) filtered" else "SKIPPED (\(.secrets.error // "gitleaks unavailable"))" end)",
    "Hardcoded:   \(if .hardcoded.error == null then "\(.hardcoded.count) finding(s), \(.hardcoded.warning_count) warning(s)" else "FAILED (\(.hardcoded.error))" end)",
    "Env hygiene: \(.env_hygiene.committed_secret_files | length) committed secret file(s), .env.example present=\(.env_hygiene.has_env_example)",
    "Readiness:   LICENSE=\(.readiness.license_present) README=\(.readiness.readme_present) (non-empty=\(.readiness.readme_non_empty)) proprietary_refs=\(.readiness.proprietary_refs | length)",
    "",
    "Verdict: \(.go_no_go)"
  '
}
