# oss-audit

**A GO / NO-GO audit for any git repo, before you make it public.** One command reads the full history and working tree for leaked secrets, hardcoded paths and hosts, committed env files and OSS-readiness gaps, then exits `0` (GO) or `1` (NO-GO or INCOMPLETE) so CI can gate on it.

![oss-audit scanning a fictional repo called paperlane: three real secrets, three hardcoded findings, a committed .env, verdict NO-GO](docs/assets/screenshot-nogo.png)

<sub>Demo on `paperlane`, a fictional repo built by [`tests/demo-repo.sh`](tests/demo-repo.sh). Every key, path and host in it is made up.</sub>

**Site:** <https://mdostal.github.io/oss-audit/> · **More tools:** <https://tools.mdostal.com/> · **License:** MIT

## Quickstart

Needs `bash`, `git`, `jq`, `ripgrep` (`rg`) and [`gitleaks`](https://github.com/gitleaks/gitleaks). There is no build step.

```sh
git clone https://github.com/mdostal/oss-audit.git && cd oss-audit

# Try it on a throwaway repo first (made-up secrets, nothing real):
d="$(mktemp -d)/paperlane" && tests/demo-repo.sh dirty "$d"
bin/oss-audit "$d"                       # NO-GO, exit code 1

# Then audit your own repo:
bin/oss-audit ~/code/my-repo --json-out audit.json
```

## What it checks

Four dimensions give a single GO / NO-GO verdict:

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
`tool_available: false` and does not block the other three checks, and the verdict is `INCOMPLETE` (exit `1`). Scanner failures and invalid
gitleaks reports also produce `INCOMPLETE`, even when other checks find blockers.

No build step — `bin/oss-audit` sources the `lib/*.sh` scanners directly.

## GitHub Action and pre-commit hook

Use the [Docker Action and pre-commit examples](docs/integrations/README.md) to gate
publication from a full-history checkout. Both build the same dependency image
locally; neither needs a published package. The pre-commit hook audits committed
history for secrets, not newly staged secrets. The
[listing draft](docs/integrations/listing-draft.md) awaits owner approval.

## Usage

```sh
bin/oss-audit <repo-path> [--json-out <path>] [--quiet] [--baseline <path>]
```

- Prints a human-readable summary to stderr (suppress with `--quiet`).
- Prints the full JSON report to stdout, or writes it to `--json-out <path>`.
- Exits `0` when the verdict is `GO`, `1` when it's `NO-GO` or `INCOMPLETE`, and `2` on a usage error — safe to use as a CI gate.
- `<repo-path>` must be a git repository with a `.git` directory (a linked worktree has a `.git` file instead).
- In CI, fetch the full history (no shallow clone), or gitleaks cannot see old commits.

Example:

```sh
bin/oss-audit ~/code/some-repo --json-out audit.json
```

## Warnings and reviewed baselines

Local home paths in `doc/`, `docs/`, `documentation/`, or Markdown, reStructuredText
and AsciiDoc files are warnings. Text and HTML files outside those directories (for
example `CMakeLists.txt`, `requirements.txt` or HTML templates) still block. Placeholder usernames (`user`, `username`,
`name`, `yourname`, `your-user`, `example`) are also warnings; a real username on the
same line still blocks outside documentation. Private hosts/IPs and secrets retain
their existing checks. Findings stay visible with `warning_reason`; `hardcoded.count`
counts blockers and `hardcoded.warning_count` counts warnings.

For other reviewed hardcoded findings, add `.oss-audit-baseline.json` at the audited
repo root, or pass `--baseline path/to/baseline.json`. Start with an empty baseline:

```json
{"version": 1, "hardcoded": []}
```

Each accepted entry must contain `file` (repo-relative), `category`, `match` (the exact
full source line from the report), and a non-empty `reason`. Matches are literal,
without globs; moving the line preserves approval, changing its content does not.
Matching findings remain visible with `warning_reason: "baseline"` and
`baseline_reason`. Review baseline changes like code changes. Baselines apply only to
hardcoded findings, never secrets, env hygiene, readiness or missing scanners.
Invalid or missing explicitly requested baselines exit `2` without a GO report.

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

`go_no_go` is `"INCOMPLETE"` when the secrets scan could not finish. Otherwise it is
`"NO-GO"` if any dimension's `blocker` is `true`, or `"GO"` when none block.

Secret values are never emitted verbatim — `secret_masked` keeps only the first/last
4 characters. The raw gitleaks report is written to a temp file that's deleted before
the scan returns. Full field-by-field notes are in the
[report reference](https://mdostal.github.io/oss-audit/report.html).

Real, complete reports for the fictional demo repo are in
[`tests/fixtures/`](tests/fixtures): `sample-nogo.json` and `sample-go.json`.

## Testing

```sh
tests/run-tests.sh
tests/check-docs.sh
tests/regression-verdicts.sh /path/to/click /path/to/slugify
```

`run-tests.sh` builds a synthetic "dirty" repo (hardcoded paths, a committed `.env`, a real-looking
AWS key, a fixture-marked secret, proprietary references, no LICENSE/README) and a <!-- oss-audit:ignore -->
synthetic "clean" repo entirely in a temp directory — nothing is committed to this
repo's own history — runs the scanner against both, and asserts the expected verdict
and findings.

`check-docs.sh` checks the Pages site in `docs/`: local links and anchors resolve, the sample
reports are what the scanner prints for the demo repo today, and the CSS tokens match
`.pHive/brand/tokens.json`.

## Layout

```
bin/oss-audit          CLI entrypoint: parses args, orchestrates the four scanners
lib/secrets-scan.sh     gitleaks wrapper + test-fixture classification
lib/hardcoded-scan.sh   ripgrep pattern matching for local paths / internal hosts
lib/env-hygiene.sh      committed-secrets-file / .env.example check
lib/oss-readiness.sh    LICENSE / README / disallowed-reference check
lib/report-json.sh      aggregates the four dimensions into one JSON report + summary
tests/run-tests.sh      scanner test harness (synthetic fixtures, no committed secrets)
tests/demo-repo.sh      builds the fictional "paperlane" repo used by the demos and docs
tests/check-docs.sh     checks the Pages site against the scanner and the design tokens
docs/                   GitHub Pages site (static; no build step)
.pHive/brand/           brand system, design tokens and logo exploration
```

## Extending

Each `lib/*.sh` file exposes one `run_*` function that takes a repo path and returns
a JSON object with its own `blocker` boolean — add a new dimension by adding a new
`lib/*-scan.sh` with the same shape, sourcing it from `bin/oss-audit`, and folding its
`blocker` into `build_report` in `lib/report-json.sh`.

## License

[MIT](LICENSE). The Geist fonts bundled with the site are under the SIL Open Font License; see `docs/assets/fonts/`.
