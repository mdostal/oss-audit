# GitHub Action and pre-commit

Both integrations build the same Dockerfile locally. They require a Linux Docker
runtime, network access to pull the base image and install dependencies during the
build, and a full-history standalone Git checkout. Scanning needs no network.
No npm/PyPI package, scope, registry image or Marketplace listing is required.

## GitHub Action

For consumers who use GitHub Actions, copy this into a workflow in their repository.
Replace `REVIEWED_COMMIT_SHA` with a reviewed oss-audit commit containing `action.yml`.
This repository does not install or run the example workflow itself.

```yaml
name: Publication audit
on: [push, pull_request]
permissions:
  contents: read
jobs:
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
          persist-credentials: false
      - uses: mdostal/oss-audit@REVIEWED_COMMIT_SHA
        with:
          path: .
```

The `path` input defaults to `.` and is passed as a single argument, including when
it contains spaces. A shallow clone is rejected with exit 2 rather than producing
an incomplete-history GO. For a second repository, check it out with full history
under a workspace subdirectory and pass that directory as `path`.

## pre-commit

Install [pre-commit](https://pre-commit.com/) and Docker, then add this to
`.pre-commit-config.yaml`, replacing the revision with the same reviewed commit:

```yaml
repos:
  - repo: https://github.com/mdostal/oss-audit
    rev: REVIEWED_COMMIT_SHA
    hooks:
      - id: oss-audit
```

```sh
pre-commit install
pre-commit run oss-audit --all-files
```

The hook runs once for the whole repository, even when no filenames match. It
scans committed history for secrets and the working tree for the other readiness
checks. It is **not a staged-secret scanner**: a new secret not yet committed is
outside the history scan. Use a dedicated staged-secret hook alongside it if you
want to prevent introducing secrets. History scanning can be slow on large repos;
to run this gate only on demand, add `stages: [manual]` under the hook and use
`pre-commit run oss-audit --all-files --hook-stage manual`.

Both integrations use `.oss-audit-baseline.json` at the audited repository root.
Review baseline changes; they accept only exact hardcoded findings, not secrets.
The hook also accepts CLI options via `args`, such as `args: [--quiet]`.
Linked worktrees with a `.git` file are not supported by the underlying scanner.

## Results and local verification

Exit 0 means GO; exit 1 means NO-GO or INCOMPLETE; exit 2 means invalid input or an
unsupported checkout. JSON goes to stdout and the readable summary to stderr.
Reports include repository paths and source-line context, so review logs before
sharing them. This is a publication-readiness aid, not a guarantee of no secrets.

```sh
tests/check-integrations.sh
```

This builds the production image and a separate test image, then runs the existing
scanner, docs and verdict regression suites, YAML contract checks, shell syntax
checks, and ShellCheck for the integration scripts. The Action and hook commands
must each return GO/0 on the clean demo and NO-GO/1 on the dirty demo; shallow
history must be rejected. Tests run in the foreground without network access.
No compiler, typecheck, or separate application build exists for this Bash project;
the Docker build is the integration build. The harness does not emulate GitHub's
runner orchestration or the pre-commit framework itself.

Metadata references: [GitHub Docker action metadata](https://docs.github.com/en/actions/reference/workflows-and-actions/metadata-syntax)
and [pre-commit hook configuration](https://pre-commit.com/#creating-new-hooks).
