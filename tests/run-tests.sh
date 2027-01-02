#!/usr/bin/env bash
# Test harness for oss-audit: builds a synthetic dirty repo and a clean repo
# on the fly (never committed to this repo's own history) and asserts the
# scanner's verdict on each.
set -uo pipefail

TESTS_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
BIN="$TESTS_ROOT/../bin/oss-audit"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT

fail_count=0
pass_count=0

assert_eq() {
  local desc="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    echo "  ok   - $desc"
    pass_count=$((pass_count + 1))
  else
    echo "  FAIL - $desc (expected '$expected', got '$actual')"
    fail_count=$((fail_count + 1))
  fi
}

# --- fixture: dirty repo -----------------------------------------------
dirty_repo="$WORKDIR/dirty-repo"
mkdir -p "$dirty_repo/src"
git -C "$dirty_repo" init -q
git -C "$dirty_repo" config user.name "Fixture Bot"
git -C "$dirty_repo" config user.email "fixture@example.com"

cat > "$dirty_repo/src/config.js" <<'EOF'
const homeDir = "/Users/alice/projects/secret-stuff";
const internalHost = "tail1a2b3c";
const internalIp = "100.64.12.34";
module.exports = { homeDir, internalHost, internalIp };
EOF

cat > "$dirty_repo/.env" <<'EOF'
API_KEY=sk_live_51H8xyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234
DB_PASSWORD=hunter2
EOF

cat > "$dirty_repo/src/secret.js" <<'EOF'
const awsKey = "AKIAABCDEFGHIJKLMNOP";
module.exports = { awsKey };
EOF

echo "internal notes, ACME client-secret rollout plan" > "$dirty_repo/NOTES.md"

# A fixture-marked secret that should be classified test-fixture, not real.
mkdir -p "$dirty_repo/tests"
cat > "$dirty_repo/tests/fixture.env" <<'EOF'
API_KEY=FAKE_sk_live_51H8xyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234
EOF

git -C "$dirty_repo" add -A
git -C "$dirty_repo" commit -q -m "seed dirty fixture"

# --- fixture: clean repo -------------------------------------------------
clean_repo="$WORKDIR/clean-repo"
mkdir -p "$clean_repo"
git -C "$clean_repo" init -q
git -C "$clean_repo" config user.name "Fixture Bot"
git -C "$clean_repo" config user.email "fixture@example.com"

cat > "$clean_repo/LICENSE" <<'EOF'
MIT License

Copyright (c) 2026 Example Author

Permission is hereby granted, free of charge, to any person obtaining a copy...
EOF

cat > "$clean_repo/README.md" <<'EOF'
# clean-repo

This is a fully documented example project used only to test oss-audit.
It has a license, a real README, and no committed secrets.
EOF

cat > "$clean_repo/.env.example" <<'EOF'
API_KEY=your-api-key-here
EOF

git -C "$clean_repo" add -A
git -C "$clean_repo" commit -q -m "seed clean fixture"

echo "=== running oss-audit against dirty fixture ==="
dirty_report="$("$BIN" "$dirty_repo" --quiet)"
echo "$dirty_report" | jq .

echo
echo "=== running oss-audit against clean fixture ==="
clean_report="$("$BIN" "$clean_repo" --quiet)"
echo "$clean_report" | jq .

echo
echo "=== assertions ==="
expected_dirty="NO-GO"; expected_clean="GO"
if ! command -v gitleaks >/dev/null 2>&1; then
  expected_dirty="INCOMPLETE"; expected_clean="INCOMPLETE"
fi
assert_eq "dirty repo go_no_go" "$expected_dirty" "$(echo "$dirty_report" | jq -r '.go_no_go')"
assert_eq "dirty repo hardcoded findings >= 3" "true" "$(echo "$dirty_report" | jq '.hardcoded.count >= 3')"
assert_eq "dirty repo has committed .env" "true" "$(echo "$dirty_report" | jq '.env_hygiene.has_committed_env')"
assert_eq "dirty repo readiness blocker (no LICENSE/README)" "true" "$(echo "$dirty_report" | jq '.readiness.blocker')"
assert_eq "dirty repo proprietary ref found" "true" "$(echo "$dirty_report" | jq '.readiness.proprietary_refs | length > 0')"

if echo "$dirty_report" | jq -e '.secrets.tool_available' >/dev/null; then
  assert_eq "dirty repo real secret found" "true" "$(echo "$dirty_report" | jq '.secrets.real_count >= 1')"
  assert_eq "dirty repo fixture-marked secret filtered, not counted as real" "true" \
    "$(echo "$dirty_report" | jq '[.secrets.findings[] | select(.file == "tests/fixture.env")] | all(.category == "test-fixture")')"
else
  echo "  skip - secrets assertions (gitleaks not available in this environment)"
fi

assert_eq "clean repo go_no_go" "$expected_clean" "$(echo "$clean_report" | jq -r '.go_no_go')"
assert_eq "clean repo hardcoded findings" "0" "$(echo "$clean_report" | jq '.hardcoded.count')"
assert_eq "clean repo has env.example" "true" "$(echo "$clean_report" | jq '.env_hygiene.has_env_example')"
assert_eq "clean repo readiness ok" "false" "$(echo "$clean_report" | jq '.readiness.blocker')"

echo
echo "$pass_count passed, $fail_count failed"
[[ "$fail_count" -eq 0 ]]
