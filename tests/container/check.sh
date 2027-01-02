#!/usr/bin/env bash
set -euo pipefail

# Run only in the dedicated test image. No GitHub workflow or registry push.
python3 - <<'PY'
import yaml
from pathlib import Path
action = yaml.safe_load(Path('action.yml').read_text())
hooks = yaml.safe_load(Path('.pre-commit-hooks.yaml').read_text())
assert action['runs'] == {'using': 'docker', 'image': 'Dockerfile', 'args': ['${{ inputs.path }}']}
assert action['inputs']['path']['default'] == '.'
assert hooks[0]['language'] == 'docker'
assert hooks[0]['entry'] == '/opt/oss-audit/integrations/entrypoint.sh .'
assert hooks[0]['pass_filenames'] is False
assert hooks[0]['always_run'] is True
PY
tests/run-tests.sh
tests/check-docs.sh
tests/regression-verdicts.sh

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
tests/demo-repo.sh clean "$work/clean repo"
tests/demo-repo.sh dirty "$work/demo repo"
entry=/opt/oss-audit/integrations/entrypoint.sh
check() {
  local repo="$1" expected_status="$2" expected_verdict="$3" status=0
  # Action supplies the path as one argument, including spaces.
  "$entry" "$repo" --quiet > "$work/report.json" || status=$?
  [[ "$status" == "$expected_status" ]]
  jq -e --arg verdict "$expected_verdict" '.go_no_go == $verdict' "$work/report.json" >/dev/null
  # pre-commit overrides ENTRYPOINT with the same executable and '.' argument.
  status=0
  (cd "$repo" && "$entry" . --quiet) > "$work/hook.json" || status=$?
  [[ "$status" == "$expected_status" ]]
  jq -e --arg verdict "$expected_verdict" '.go_no_go == $verdict' "$work/hook.json" >/dev/null
  echo "PASS: Action and hook commands: $expected_verdict (exit $status)"
}
check "$work/clean repo" 0 GO
check "$work/demo repo" 1 NO-GO
git clone -q --depth 1 "file://$work/clean repo" "$work/shallow"
status=0
"$entry" "$work/shallow" --quiet > "$work/shallow.json" || status=$?
[[ "$status" == 2 && ! -s "$work/shallow.json" ]]
echo 'PASS: shallow checkout rejected'
for file in bin/oss-audit lib/*.sh integrations/*.sh tests/*.sh tests/container/*.sh; do
  bash -n "$file"
done
shellcheck integrations/entrypoint.sh tests/container/check.sh tests/check-integrations.sh
