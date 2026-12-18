#!/usr/bin/env bash
# Builds a fictional throwaway repo ("paperlane", an invoicing API that does not exist) to try oss-audit on.
# Every secret, path and host below is made up. Nothing here touches your real repos.
#
#   tests/demo-repo.sh dirty <dir>   a repo that should get NO-GO (secrets, hardcoded paths, .env, no LICENSE)
#   tests/demo-repo.sh clean <dir>   a fresh-history copy that should get GO
#
# Identity and dates are fixed, so the commit hashes in the report are the same on every run.
set -euo pipefail

mode="${1:-}"; dir="${2:-}"
if [[ "$mode" != "dirty" && "$mode" != "clean" ]] || [[ -z "$dir" ]]; then
  echo "usage: demo-repo.sh dirty|clean <empty-dir>" >&2
  exit 2
fi
if [[ -e "$dir" && -n "$(ls -A "$dir" 2>/dev/null)" ]]; then
  echo "error: '$dir' exists and is not empty" >&2
  exit 2
fi
mkdir -p "$dir"
cd "$dir"

export GIT_AUTHOR_NAME="Demo Dev" GIT_AUTHOR_EMAIL="demo@example.com"
export GIT_COMMITTER_NAME="Demo Dev" GIT_COMMITTER_EMAIL="demo@example.com"
git init -q -b main
commit() { # commit <iso-date> <message>
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git add -A
  GIT_AUTHOR_DATE="$1" GIT_COMMITTER_DATE="$1" git commit -q -m "$2"
}

# Secret-shaped strings are assembled from fragments so this script never holds a contiguous one.
aws_key="AKIA""J4Q7ZPLM2VXN9TRB"
stripe_key="sk_live_""51Nq4VhLw8ZtYb2KdR7mXcA9"
fixture_key="AKIA""QX3WLM7N2PD8VKTC"

mkdir -p src

if [[ "$mode" == "clean" ]]; then
  cat > LICENSE <<'EOF'
MIT License

Copyright (c) 2026 Paperlane Demo

Permission is hereby granted, free of charge, to any person obtaining a copy of this
software and associated documentation files (the "Software"), to deal in the Software
without restriction. This is a fictional license for a fictional demo repo.
EOF
  cat > README.md <<'EOF'
# paperlane

A tiny invoicing API used to demo oss-audit. It is fictional: no real product, customers or keys.
Run it with `node src/server.js`, configure it with the variables in `.env.example`.
EOF
  printf 'STRIPE_KEY=your-stripe-key-here\nPORT=8080\n' > .env.example
  printf 'const port = process.env.PORT || 8080;\nconsole.log(`paperlane listening on ${port}`);\n' > src/server.js
  commit "2026-12-01T10:00:00Z" "paperlane: first public commit (fresh history)"
  exit 0
fi

# --- dirty: a plausible, messy internal repo ---------------------------------------------------
printf '# paperlane\n\nInternal invoicing API.\n' > README.md
printf 'const port = process.env.PORT || 8080;\nconsole.log(`paperlane listening on ${port}`);\n' > src/server.js
mkdir -p config
printf 'module.exports = { awsKey: "%s", region: "eu-west-1" };\n' "$aws_key" > config/aws.js
commit "2026-11-02T09:00:00Z" "wire up S3 uploads"

rm config/aws.js
printf 'module.exports = { region: "eu-west-1" };\n' > config/aws.js
commit "2026-11-03T09:00:00Z" "remove aws key from config (it is still in history)"

printf 'const stripe = require("stripe")("%s");\nmodule.exports = stripe;\n' "$stripe_key" > src/billing.js
printf 'STRIPE_KEY=%s\nPORT=8080\n' "$stripe_key" > .env
mkdir -p scripts
cat > scripts/deploy.sh <<'EOF'
#!/usr/bin/env bash
cd /Users/sam/code/paperlane && npm ci
rsync -a ./ deploy@10.0.4.17:/srv/paperlane/
ssh deploy@buildbox.tail4f2a1.ts.net systemctl restart paperlane
EOF
mkdir -p docs
printf 'Confidential: pricing tiers for the Initech deal, do not share.\n' > docs/pricing-notes.md
# a key that lives under tests/fixtures: reported, but classed "test-fixture" and not a blocker
mkdir -p tests/fixtures
printf 'AWS_KEY=%s\n' "$fixture_key" > tests/fixtures/sample.env
commit "2026-11-20T09:00:00Z" "billing, deploy script, pricing notes"
