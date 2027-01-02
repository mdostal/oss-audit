#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
docker build -t oss-audit-test .
# Production .dockerignore deliberately excludes tests; a separate context
# lets the test image exercise the complete source without shipping it.
context="$(mktemp -d)"
trap 'rm -rf "$context"' EXIT
git ls-files -co --exclude-standard -z | tar --null -T - -cf - | tar -xf - -C "$context"
rm "$context/.dockerignore"
docker build -f "$context/tests/container/Dockerfile" -t oss-audit-integration-test "$context"
docker run --rm --network none oss-audit-integration-test
