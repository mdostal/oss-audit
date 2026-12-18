#!/usr/bin/env bash
# Checks the GitHub Pages site in docs/ against the scanner and the brand tokens.
#   1. every local href/src resolves, and every #fragment exists in its target page
#   2. tests/fixtures/sample-*.json are what the scanner prints for the demo repos today
#   3. the sample numbers shown on the home page match those reports
#   4. docs/assets/tokens.css carries every colour in .pHive/brand/tokens.json
#   5. no machine-specific paths leaked into docs/
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DOCS="$ROOT/docs"
WORKDIR="$(mktemp -d)"
trap 'rm -rf "$WORKDIR"' EXIT
fail=0; pass=0
ok()   { echo "  ok   - $1"; pass=$((pass + 1)); }
bad()  { echo "  FAIL - $1"; fail=$((fail + 1)); }

echo "=== links and anchors ==="
for page in "$DOCS"/*.html; do
  name="$(basename "$page")"; before=$fail
  while IFS= read -r ref; do
    ref="${ref#*=\"}"; ref="${ref%\"}"
    case "$ref" in http://*|https://*|mailto:*|data:*|"") continue ;; esac
    file="${ref%%#*}"; frag=""; [[ "$ref" == *"#"* ]] && frag="${ref#*#}"
    [[ "$file" == "./" ]] && file="index.html"
    target="$DOCS/${file:-$name}"
    if [[ ! -e "$target" ]]; then bad "$name: '$ref' points at a missing file"; continue; fi
    if [[ -n "$frag" ]] && ! grep -q "id=\"$frag\"" "$target"; then bad "$name: '$ref' has no matching id"; continue; fi
  done < <(rg -o '(href|src)="[^"]*"' "$page")
  [[ $fail -eq $before ]] && ok "$name: local links resolve"
done

echo "=== sample reports match the scanner ==="
if command -v gitleaks >/dev/null 2>&1; then
  normalise='del(.repo, .scanned_at) | .secrets.findings |= map(del(.commit)) | .secrets.findings |= sort_by(.file, .line, .rule)'
  for mode in dirty clean; do
    "$ROOT/tests/demo-repo.sh" "$mode" "$WORKDIR/$mode" >/dev/null
    fresh="$("$ROOT/bin/oss-audit" "$WORKDIR/$mode" --quiet | jq -S "$normalise")"
    fixture_name="sample-$([[ $mode == dirty ]] && echo nogo || echo go).json"
    saved="$(jq -S "$normalise" "$ROOT/tests/fixtures/$fixture_name")"
    if [[ "$fresh" == "$saved" ]]; then ok "$fixture_name is current"; else bad "$fixture_name differs from a fresh scan of the $mode demo repo"; fi
  done
else
  echo "  skip - gitleaks not available; sample reports not compared"
fi

echo "=== home page shows the sample numbers ==="
nogo="$ROOT/tests/fixtures/sample-nogo.json"; index="$DOCS/index.html"
real="$(jq '.secrets.real_count' "$nogo")"; filt="$(jq '.secrets.filtered_count' "$nogo")"; hc="$(jq '.hardcoded.count' "$nogo")"
grep -q ">$real real</span>, $filt filtered" "$index" && ok "secrets line: $real real, $filt filtered" || bad "index.html secrets line does not say $real real, $filt filtered"
grep -q ">$hc finding(s)</span>" "$index" && ok "hardcoded line: $hc finding(s)" || bad "index.html hardcoded line does not say $hc finding(s)"
grep -q 'Verdict: <span class="bad">NO-GO' "$index" && grep -q 'Verdict: <span class="ok">GO' "$index" && ok "both verdicts shown" || bad "index.html is missing a verdict line"

echo "=== design tokens ==="
tokens="$ROOT/.pHive/brand/tokens.json"; css="$DOCS/assets/tokens.css"
missing=0
while IFS= read -r line; do
  grep -qiF -- "$line" "$css" || { bad "tokens.css lacks '$line'"; missing=1; }
done < <(jq -r '.color | to_entries[] | select(.key=="dark" or .key=="light") | .value | to_entries[] | "--\(.key): \(.value.value);"' "$tokens")
[[ $missing -eq 0 ]] && ok "tokens.css carries every dark and light colour token"

echo "=== no machine paths in docs ==="
if rg -n --no-heading '/pantheon|/home/[a-z0-9]|/root/|\.t3/' "$DOCS" >/dev/null 2>&1; then bad "docs/ mentions a machine-specific path"; else ok "docs/ has no machine-specific paths"; fi

echo "=== no template placeholders left in pages ==="
if rg -n --no-heading '(^|[^A-Za-z_])__[A-Z][A-Z_]+__([^A-Za-z_]|$)' "$DOCS" --glob '*.html' >/dev/null 2>&1; then bad "a __PLACEHOLDER__ token is left in a page"; else ok "no __PLACEHOLDER__ tokens in pages"; fi

echo
echo "$pass passed, $fail failed"
[[ "$fail" -eq 0 ]]
