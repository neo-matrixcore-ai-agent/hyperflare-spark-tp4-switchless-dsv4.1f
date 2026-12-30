#!/usr/bin/env bash
# Fails if site-specific data or broken internal references appear in the docs.
set -euo pipefail
cd "$(dirname "$0")/.."
bad=0
patterns='dgx[1-4]|192\.168\.|10\.[0-9]+\.[0-9]+\.[0-9]+|/home/[a-z]|12_llm|virtualmin|sparkdash|hermes-agent|hs-decide|hindsight'
if grep -rniE "$patterns" README.md docs results AGENTS.md CONTRIBUTING.md SECURITY.md NOTICE 2>/dev/null; then
  echo "FAIL: site-specific data found" >&2; bad=1
fi
for f in README.md docs/runbook.md docs/facts.md docs/why.md docs/sources.md docs/validation.md docs/compatibility.md results/README.md LICENSE NOTICE AGENTS.md CONTRIBUTING.md SECURITY.md; do
  [ -f "$f" ] || { echo "FAIL: missing $f" >&2; bad=1; }
done
if grep -q 'hyperflare-gb10-spark-runbook' README.md docs/*.md 2>/dev/null; then
  echo "FAIL: old repository name" >&2; bad=1
fi
[ "$bad" -eq 0 ] && echo "check passed"
exit "$bad"
