# Listing draft — owner approval required

Status: prepared text only. Do not publish a Marketplace listing, release, registry
image, directory entry or package without owner approval. No names were registered.

**Name:** oss-audit

**Short description:** Audit Git history and repository readiness before making a
project public.

**Suggested category:** Security

**Description:**

oss-audit gives a Git repository a GO, NO-GO or INCOMPLETE publication-readiness
verdict. It checks full committed history with gitleaks, finds hardcoded local paths
and private hosts, checks committed environment files, and looks for a license and
README. Reviewed hardcoded findings can use an exact-match baseline; documentation
home paths and placeholder usernames appear as warnings.

Use it as a Linux Docker-based GitHub Action or a pre-commit hook. Dependencies are
installed when the local image builds; no account, API key or hosted scanning
service is required. Findings remain in the runner's logs. Full history is required.
GO exits successfully; blockers or an incomplete scan fail the gate. The hook's
secret scan covers committed history, not newly staged secrets.

**License:** MIT

**Support:** Repository issues at https://github.com/mdostal/oss-audit/issues

**Usage:** Use the examples in `docs/integrations/README.md` after replacing the
revision placeholder with an owner-approved immutable commit.

Before approving publication, the owner should review the exact listing above,
the dependency version in `Dockerfile`, the integration test evidence, and the
release revision. Package scope selection is not needed for these source-based
integrations; any future package scope should have one authoritative setting.
