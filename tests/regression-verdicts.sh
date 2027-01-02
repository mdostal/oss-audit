#!/usr/bin/env bash
# Focused verdict regressions. Optional arguments: full-history click and slugify clones.
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
BIN="$ROOT/bin/oss-audit"
"$ROOT/tests/demo-repo.sh" clean "$WORK/clean"
"$ROOT/tests/demo-repo.sh" dirty "$WORK/dirty"
mkdir -p "$WORK/tools" "$WORK/clean/src" "$WORK/clean/docs"
# An isolated PATH proves actual command absence, even on hosts with gitleaks.
for tool in bash dirname mkdir mktemp rm date git jq rg grep find head tr wc mv cat; do
  ln -s "$(command -v "$tool")" "$WORK/tools/$tool"
done
check() {
  local expected="$1" repo="$2" status=0
  shift 2
  "$BIN" "$repo" --quiet "$@" > "$WORK/report.json" || status=$?
  jq -e --arg expected "$expected" '.go_no_go == $expected' "$WORK/report.json" >/dev/null
  if [[ "$expected" == GO ]]; then [[ $status == 0 ]]; else [[ $status == 1 ]]; fi
  echo "ok: $expected ($repo)"
}
PATH="$WORK/tools" check INCOMPLETE "$WORK/clean"
PATH="$WORK/tools" check INCOMPLETE "$WORK/dirty"
# Deterministic successful scanner for path/baseline checks.
cat > "$WORK/tools/gitleaks" <<'STUB'
#!/usr/bin/env bash
while [[ $# -gt 0 ]]; do
  if [[ "$1" == --report-path ]]; then printf '[]\n' > "$2"; exit 0; fi
  shift
done
exit 2
STUB
chmod +x "$WORK/tools/gitleaks"
printf '%s\n' '/home/user/project' '/Users/name/project' > "$WORK/clean/src/example.sh"
printf '%s\n' '/Users/alice/project' > "$WORK/clean/docs/guide.md"
PATH="$WORK/tools" check GO "$WORK/clean"
jq -e '.hardcoded.warning_count == 3 and (.hardcoded.findings | length == 3)' "$WORK/report.json" >/dev/null
# A real username sharing a line with a placeholder must still block.
printf '%s\n' '/home/user/project /Users/alice/private' > "$WORK/clean/src/config.sh"
PATH="$WORK/tools" check NO-GO "$WORK/clean"
jq '{version:1, hardcoded:[.hardcoded.findings[] | select(.warning_reason == null) |
  {file,category,match,reason:"Reviewed synthetic regression example"}]}' "$WORK/report.json" > "$WORK/clean/.oss-audit-baseline.json"
PATH="$WORK/tools" check GO "$WORK/clean"
jq -e 'any(.hardcoded.findings[]; .warning_reason == "baseline" and .baseline_reason != null)' "$WORK/report.json" >/dev/null
printf '%s\n' '/Users/bob/new' >> "$WORK/clean/src/config.sh"
PATH="$WORK/tools" check NO-GO "$WORK/clean"
printf '{"version":1,"hardcoded":[]}' > "$WORK/empty-baseline.json"
PATH="$WORK/tools" check NO-GO "$WORK/clean" --baseline "$WORK/empty-baseline.json"
printf '%s\n' 'not JSON' > "$WORK/invalid.json"
status=0
PATH="$WORK/tools" "$BIN" "$WORK/clean" --baseline "$WORK/invalid.json" --quiet > "$WORK/invalid-output" 2>/dev/null || status=$?
[[ $status == 2 && ! -s "$WORK/invalid-output" ]]
# Runtime failure and malformed/absent scanner output are incomplete too.
# shellcheck disable=SC2016 # These are scripts executed by the stub, not this shell.
for body in 'exit 2' 'exit 0' 'while [[ $# -gt 0 ]]; do if [[ "$1" == --report-path ]]; then echo invalid > "$2"; exit 0; fi; shift; done'; do
  printf '#!/usr/bin/env bash\n%s\n' "$body" > "$WORK/tools/gitleaks"
  PATH="$WORK/tools" check INCOMPLETE "$WORK/clean"
done
# Real gitleaks and full-history repositories, when supplied.
if command -v gitleaks >/dev/null 2>&1; then
  check NO-GO "$WORK/dirty"
  jq -e '.secrets.real_count > 0 and .hardcoded.count == 3' "$WORK/report.json" >/dev/null
  for repo in "$@"; do check GO "$repo"; done
fi
echo 'Focused verdict regressions passed.'
