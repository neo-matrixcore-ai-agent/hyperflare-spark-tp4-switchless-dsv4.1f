#!/usr/bin/env bash
# Fails if site-specific data or broken internal references appear in the docs.
set -euo pipefail
cd "$(dirname "$0")/.."
bad=0
patterns='dgx[1-4]|192\.168\.|10\.[0-9]+\.[0-9]+\.[0-9]+|/home/[a-z]|12_llm|virtualmin|sparkdash|hermes-agent|hs-decide|hindsight'
if grep -rniE --exclude=check.sh "$patterns" README.md docs results config scripts AGENTS.md CONTRIBUTING.md SECURITY.md NOTICE 2>/dev/null; then
  echo "FAIL: site-specific data found" >&2; bad=1
fi
for f in README.md docs/runbook.md docs/facts.md docs/why.md docs/sources.md docs/validation.md docs/compatibility.md results/README.md config/site.env.example config/orbit.toml.example scripts/00-preflight.sh scripts/01-install-flare.sh scripts/02-verify-metrics.sh LICENSE NOTICE AGENTS.md CONTRIBUTING.md SECURITY.md; do
  [ -f "$f" ] || { echo "FAIL: missing $f" >&2; bad=1; }
done
if grep -q 'hyperflare-gb10-spark-runbook' README.md docs/*.md 2>/dev/null; then
  echo "FAIL: old repository name" >&2; bad=1
fi
for s in scripts/*.sh; do bash -n "$s" || { echo "FAIL: syntax $s" >&2; bad=1; }; done
[ "$bad" -eq 0 ] && echo "check passed"
exit "$bad"
