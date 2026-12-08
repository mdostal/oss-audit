# oss-audit

Unified scanner for auditing a repo's readiness to go open source. Checks four
dimensions and gives a single GO / NO-GO verdict:

1. **Secrets** — [gitleaks](https://github.com/gitleaks/gitleaks) over the full git
   history (not just the working tree), with test-fixture findings (`FAKE_`, `TEST_`,
   `example.com`, files under `test(s)/`, `fixtures/`, `spec(s)/`, `mocks/`, etc.)
   distinguished from real secrets.
2. **Hardcoded paths/hosts** — local user home paths (`/Users/<name>/...`) and known
   internal hostnames/IPs (private RFC 1918 and CGNAT addresses, Tailscale tailnet names).
   The default patterns are in `OSS_AUDIT_HARDCODED_PATTERNS` in `lib/hardcoded-scan.sh`;
   add your own `category:pattern` lines via `OSS_AUDIT_EXTRA_HARDCODED_PATTERNS`.
3. **Env hygiene** — flags committed `.env`, `.credentials`, `.pem`/`.p12`/private-key
   files; checks that a `.env.example`/`.env.sample`/`.env.template` exists instead.
4. **OSS readiness** — `LICENSE` present, `README` present and non-trivial, no
   proprietary references (`client-secret`, `confidential`, etc.) <!-- oss-audit:ignore -->
   Add your own client or company names via `OSS_AUDIT_EXTRA_PROPRIETARY_MARKERS`.

## Install

Requires `bash`, `jq`, `ripgrep` (`rg`), and `git`. Secrets scanning additionally
requires [`gitleaks`](https://github.com/gitleaks/gitleaks) on `PATH` — install it
however you prefer (e.g. `mise use -g gitleaks`, `brew install gitleaks`, or download
a release binary). If `gitleaks` isn't found, the secrets dimension is skipped with
`tool_available: false` and does not block the other three checks.

No build step — `bin/oss-audit` sources the `lib/*.sh` scanners directly.

## Usage

```sh
bin/oss-audit <repo-path> [--json-out <path>] [--quiet]
```

- Prints a human-readable summary to stderr (suppress with `--quiet`).
- Prints the full JSON report to stdout, or writes it to `--json-out <path>`.
- Exits `0` when the verdict is `GO`, non-zero when it's `NO-GO` — safe to use as a CI gate.

Example:

```sh
bin/oss-audit ~/code/some-repo --json-out /tmp/some-repo-audit.json
```

## Report shape

```jsonc
{
  "repo": "/abs/path/to/repo",
  "scanned_at": "2026-08-05T17:35:16Z",
  "secrets": {
    "tool_available": true,
    "findings": [
      { "file": "src/secret.js", "line": 1, "rule": "aws-access-token",
        "commit": "...", "secret_masked": "AKIA************MNOP", "category": "real" }
    ],
    "real_count": 1, "filtered_count": 0, "blocker": true
  },
  "hardcoded": {
    "findings": [
      { "file": "src/config.js", "line": 1, "category": "local-path", "match": "..." }
    ],
    "count": 1, "blocker": true
  },
  "env_hygiene": {
    "committed_secret_files": [".env"],
    "has_env_example": false, "has_committed_env": true, "blocker": true
  },
  "readiness": {
    "license_present": false, "readme_present": false, "readme_non_empty": false,
    "proprietary_refs": [], "blocker": true
  },
  "go_no_go": "NO-GO"
}
```

`go_no_go` is `"NO-GO"` if any dimension's `blocker` is `true`, otherwise `"GO"`.

Secret values are never emitted verbatim — `secret_masked` keeps only the first/last
4 characters. The raw gitleaks report is written to a temp file that's deleted before
the scan returns.

## Testing

```sh
tests/run-tests.sh
```

Builds a synthetic "dirty" repo (hardcoded paths, a committed `.env`, a real-looking
AWS key, a fixture-marked secret, proprietary references, no LICENSE/README) and a <!-- oss-audit:ignore -->
synthetic "clean" repo entirely in a temp directory — nothing is committed to this
repo's own history — runs the scanner against both, and asserts the expected verdict
and findings.

## Layout

```
bin/oss-audit          CLI entrypoint: parses args, orchestrates the four scanners
lib/secrets-scan.sh     gitleaks wrapper + test-fixture classification
lib/hardcoded-scan.sh   ripgrep pattern matching for local paths / internal hosts
lib/env-hygiene.sh      committed-secrets-file / .env.example check
lib/oss-readiness.sh    LICENSE / README / disallowed-reference check
lib/report-json.sh      aggregates the four dimensions into one JSON report + summary
tests/run-tests.sh      scanner test harness (synthetic fixtures, no committed secrets)
```

## Extending

Each `lib/*.sh` file exposes one `run_*` function that takes a repo path and returns
a JSON object with its own `blocker` boolean — add a new dimension by adding a new
`lib/*-scan.sh` with the same shape, sourcing it from `bin/oss-audit`, and folding its
`blocker` into `build_report` in `lib/report-json.sh`.
