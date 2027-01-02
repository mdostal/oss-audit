#!/usr/bin/env bash
# Secrets detection: gitleaks over full git history, with test-fixture filtering.
set -uo pipefail

OSS_AUDIT_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./common.sh
source "$OSS_AUDIT_LIB_DIR/common.sh"

# Markers that mark a matched secret as a test fixture rather than a real credential.
# Checked against the secret value, the matched line, and the file path
# (OSS_AUDIT_FIXTURE_PATH_MARKERS, shared with the other scanners, comes from common.sh).
OSS_AUDIT_FIXTURE_MARKERS='FAKE_|TEST_|EXAMPLE|DUMMY|PLACEHOLDER|CHANGEME|REDACTED|xxxxxxxx|example\.com'

# run_secrets_scan <repo_path>
# Emits a JSON object on stdout: {findings: [...], real_count, filtered_count, blocker, tool_available}
run_secrets_scan() {
  local repo_path="$1"

  if ! command -v gitleaks >/dev/null 2>&1; then
    jq -n '{
      tool_available: false,
      findings: [],
      real_count: 0,
      filtered_count: 0,
      blocker: false,
      error: "gitleaks not found on PATH; install from https://github.com/gitleaks/gitleaks and re-run"
    }'
    return 0
  fi

  local raw_report
  raw_report="$(mktemp)"
  trap 'rm -f "$raw_report"' RETURN

  # gitleaks detect walks full git log history by default (not just HEAD).
  # No --redact here: classification needs the real value; we mask it ourselves below
  # before it leaves this function, and the temp file is removed on return.
  # Exit code 1 means "leaks found" - not a script failure - so don't let set -e (if enabled by caller) kill us.
  gitleaks detect --source "$repo_path" --report-format json --report-path "$raw_report" --no-banner >/dev/null 2>&1
  local rc=$?
  if [[ $rc -gt 1 ]]; then
    jq -n --arg err "gitleaks exited with code $rc" '{
      tool_available: true, findings: [], real_count: 0, filtered_count: 0, blocker: false, error: $err
    }'
    return 0
  fi

  if ! jq -e 'type == "array" and all(.[];
      (.File | type == "string") and (.StartLine | type == "number") and
      (.RuleID | type == "string") and (.Secret | type == "string"))' "$raw_report" >/dev/null 2>&1; then
    jq -n '{tool_available: true, findings: [], real_count: 0, filtered_count: 0,
      blocker: false, error: "gitleaks did not produce a valid report"}'
    return 0
  fi

  jq --arg fixture_markers "$OSS_AUDIT_FIXTURE_MARKERS" \
     --arg fixture_path_markers "$OSS_AUDIT_FIXTURE_PATH_MARKERS" '
    [ .[] | {
        file: .File,
        line: .StartLine,
        rule: .RuleID,
        commit: .Commit,
        secret_masked: (
          .Secret as $s
          | ($s | length) as $len
          | if $len <= 8 then "****"
            else ($s[0:4] + ("*" * ($len - 8)) + $s[-4:])
            end
        ),
        category: (
          if ((.Secret // "" | test($fixture_markers; "i"))
              or (.Match // "" | test($fixture_markers; "i"))
              or (.File // "" | test($fixture_path_markers; "i")))
          then "test-fixture"
          else "real"
          end
        )
      }
    ]
  ' "$raw_report" | jq --slurp '
    .[0] as $findings |
    ($findings | map(select(.category == "real"))) as $real |
    ($findings | map(select(.category == "test-fixture"))) as $filtered |
    {
      tool_available: true,
      findings: $findings,
      real_count: ($real | length),
      filtered_count: ($filtered | length),
      blocker: (($real | length) > 0)
    }
  '
}
