#!/usr/bin/env bash
# Shared constants/helpers used by more than one scanner.
set -uo pipefail

# Paths that hold intentional test/fixture content (including this tool's own
# tests, which embed known-bad strings on purpose to prove detection works).
# Findings under these paths are reported but excluded from blocking.
OSS_AUDIT_FIXTURE_PATH_MARKERS='(^|/)(test|tests|__tests__|testdata|fixtures?|spec|specs|mocks?)(/|$)'

# A line containing this marker is a documented, deliberate example (e.g. in a
# README explaining what the scanner looks for) and is dropped from findings
# entirely - not just excluded from blocking. Convention mirrors `gitleaks:allow`.
OSS_AUDIT_IGNORE_MARKER='oss-audit:ignore'

# oss_audit_drop_ignored <findings_json_array>
# Removes any finding whose .match line contains the ignore marker.
oss_audit_drop_ignored() {
  jq --arg marker "$OSS_AUDIT_IGNORE_MARKER" '
    map(select((.match // "") | contains($marker) | not))
  '
}

# oss_audit_tag_fixture_paths <findings_json_array>
# Adds .is_fixture_path: bool to each finding based on OSS_AUDIT_FIXTURE_PATH_MARKERS.
oss_audit_tag_fixture_paths() {
  jq --arg pattern "$OSS_AUDIT_FIXTURE_PATH_MARKERS" '
    map(. + {is_fixture_path: ((.file // "") | test($pattern; "i"))})
  '
}
