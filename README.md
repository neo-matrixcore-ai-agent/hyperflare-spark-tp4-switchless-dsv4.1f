# Hyperflare on 4 × DGX Spark — DeepSeek-V4.1-Flash-1214, switchless ring

> **Coding agents:** skip the prose and read [AGENTS.md](AGENTS.md) first.

**Serving DeepSeek-V4.1-Flash-1214 with NVIDIA Flare (`flare` v0.8.0) on four DGX Sparks in a 4-cable ring — 32 concurrent requests of 393 216 tokens, co-tenant services left running.**

This repository is a runbook with its sources: one page per question, all numbers either quoted from a source or derived and marked as derived. It is documentation only — no code is built, installed or served from here.

## Start here

Helper scripts and config templates: [`scripts/`](scripts), [`config/`](config).

| I want to… | Guide |
|---|---|
| Run the setup, step by step | [Runbook](docs/runbook.md) |
| See the dictated values, the memory model and what to expect | [Facts](docs/facts.md) |
| Understand why these values, the traps and the known limits | [Why](docs/why.md) |
| Check a claim against its source | [Sources](docs/sources.md) |
| Know what will be measured and where the results go | [Validation](docs/validation.md) |
| See what the runbook was reviewed against | [Compatibility](docs/compatibility.md) |
| Read the measured results of a run | [results/](results/README.md) |

## What the runbook covers

- `flare` v0.8.0 from the GitHub release archive (no APT repository; the release ships no `.deb`; `install.sh` would auto-update)
- the signed core `local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE`, revision `gb10` (481.19 GiB) — publisher acceptance, cache, peers
- the 4-rank ring through Orbit: `flare agent`, `orbit pair`, `orbit.toml`, `--dry-run`, launch, stop
- the memory contract `--memory-limit=-8G`, the pool `--kv-cache-limit 15927808`, the window 393 216 tokens
- the checks: `/metrics` (`flare_total_kv_pages × 128`), effective free memory, `VmSwap`, the 32-slot load test, the 30–60 min stress
- what not to touch, rollback, and the short troubleshooting table
- three helper scripts (`scripts/00-preflight.sh`, `01-install-flare.sh`, `02-verify-metrics.sh`) and the `config/` templates

## Why it helps

The core card publishes the model's memory in two profiles and no ring numbers. The runbook turns those two profiles into one arithmetic contract — budget = `MemAvailable − 8`, ≈ 931 B per token per rank, the pool is the minimum across ranks — and pins the result to a measured number (`flare_total_kv_pages × 128`) with a stop threshold. The reasoning and the traps are in [docs/why.md](docs/why.md).

## Validation

No measurements are recorded yet — see [docs/validation.md](docs/validation.md) for what a run measures and [results/](results/README.md) for where the measured data is kept after a run.

## Compatibility

Reviewed against **NVIDIA Flare v0.8.0** (2026-12-28), core **`gb10`** (`gb10-tp4-cluster`), DGX Spark GB10 with the UEFI display-memory step. Details and what is *not* verified: [docs/compatibility.md](docs/compatibility.md).

## Development

```
./scripts/check.sh
```

The check fails on site-specific data (hostnames, addresses, service names), a missing required file, or the old repository name. GitHub Actions runs the same command.

## Provenance and scope

The runbook was built from NVIDIA's public documentation, the Local Inference Lab core card and the recipe repository — all linked in [docs/sources.md](docs/sources.md). Third-party terms: [NOTICE](NOTICE) and [LICENSE](LICENSE).

## Files

[docs/](docs), [results/](results), [scripts/](scripts), [.github/workflows/](.github/workflows), [.gitignore](.gitignore), [AGENTS.md](AGENTS.md), [CONTRIBUTING.md](CONTRIBUTING.md), [LICENSE](LICENSE), [NOTICE](NOTICE), [README.md](README.md), [SECURITY.md](SECURITY.md)
