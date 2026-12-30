# Contributing

Thank you for considering a contribution. This is a documentation repository.

## How to propose a change

1. Open an issue describing the correction or the addition, with the **source link** that supports it.
2. Fork, branch, make the change, run `./scripts/check.sh` (fails on site-specific data or broken references).
3. Open a pull request. Every factual change must name the document that says it and, if new, add the link to `docs/sources.md`.

## What is welcome

- Corrections where a flag or a number does not match the upstream docs.
- New verified facts about the engine release, the core card or DGX Spark documentation.
- Clarifications that make the runbook easier to follow.

## What is not accepted

- Any site-specific information (hostnames, IP addresses, service names, memory readings, internal paths).
- Unverified claims, guessed numbers, or content copied from a source without attribution.
- Version history inside the docs — the files describe the current state only.

## Sources

All references are listed in [docs/sources.md](docs/sources.md). Third-party terms are in [NOTICE](NOTICE) and [LICENSE](LICENSE).
