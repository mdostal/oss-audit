# PANT-5063 integration plan

Prerequisite: PANT-5062, merged as PR #8 into dev.

Deliver a Docker Action and Docker-language pre-commit hook over one entrypoint
and dependency definition. Preserve the scanner verdict contract. Reject shallow
history, preserve spaces in paths, and document the staged-secret limitation.
Keep examples outside `.github/workflows`; prepare listing copy only.

Review points: pre-commit supplies no filenames; its Docker entry override must
call the same wrapper as the Action. Working directories differ between runners,
so use relative repository paths and an absolute tool path. Both need a standalone
checkout. No source repository commands are evaluated by the wrapper. The source
image requires no package name or new registry publication.

Acceptance: container clean fixture GO/0 and dirty demo NO-GO/1 for both invocation
forms; shallow history rejected; YAML contract, syntax and integration lint pass.
Run existing scanner, documentation and regression suites inside the test image.
Independent acceptance and merge remain with the review lane.
