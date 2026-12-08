#!/usr/bin/env bash
# Environment hygiene: no committed secrets files, examples present instead.
set -uo pipefail

# Patterns (basename regex) for files that must never be tracked in git.
OSS_AUDIT_ENV_BLOCKLIST='(^|/)(\.env(\.[a-zA-Z0-9_-]+)?|\.credentials|.*\.pem|.*\.p12|.*_rsa|.*_dsa|.*_ed25519)$'
# Exceptions: these ARE meant to be committed.
OSS_AUDIT_ENV_ALLOWLIST='(^|/)\.env\.(example|sample|template)$'

# run_env_hygiene <repo_path>
# Emits: {committed_secret_files: [...], has_env_example: bool, blocker: bool}
run_env_hygiene() {
  local repo_path="$1"

  local tracked
  tracked="$(git -C "$repo_path" ls-files 2>/dev/null || true)"

  local committed_secret_files
  committed_secret_files="$(
    printf '%s\n' "$tracked" \
      | grep -Ei "$OSS_AUDIT_ENV_BLOCKLIST" 2>/dev/null \
      | grep -Eiv "$OSS_AUDIT_ENV_ALLOWLIST" 2>/dev/null \
      | jq -R -s 'rtrimstr("\n") | split("\n") | map(select(length > 0))'
  )"
  [[ -z "$committed_secret_files" ]] && committed_secret_files="[]"

  local has_example="false"
  if printf '%s\n' "$tracked" | grep -Eiq "$OSS_AUDIT_ENV_ALLOWLIST"; then
    has_example="true"
  fi

  local has_committed_env="false"
  if printf '%s\n' "$tracked" | grep -Eiq '(^|/)\.env$'; then
    has_committed_env="true"
  fi

  jq -n \
    --argjson committed_secret_files "$committed_secret_files" \
    --argjson has_env_example "$has_example" \
    --argjson has_committed_env "$has_committed_env" '
    {
      committed_secret_files: $committed_secret_files,
      has_env_example: $has_env_example,
      has_committed_env: $has_committed_env,
      blocker: (($committed_secret_files | length) > 0 or $has_committed_env)
    }
  '
}
