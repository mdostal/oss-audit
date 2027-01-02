#!/usr/bin/env bash
set -euo pipefail

repo="${1:-.}"
if [[ $# -gt 0 ]]; then shift; fi
if [[ ! -d "$repo/.git" ]]; then
  echo 'error: integration requires a standalone Git checkout with a .git directory' >&2
  exit 2
fi
if [[ "$(git -C "$repo" rev-parse --is-shallow-repository)" != false ]]; then
  echo 'error: full history is required; use checkout fetch-depth: 0 or git fetch --unshallow' >&2
  exit 2
fi
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
exec "$root/bin/oss-audit" "$repo" "$@"
