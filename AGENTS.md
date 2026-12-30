# AGENTS.md — guidance for coding agents

**Coding agents: read this file before anything else.**

This repository is documentation only — no code is built or served here. It is the runbook for serving DeepSeek-V4.1-Flash-1214 with NVIDIA Flare on a 4 × DGX Spark ring.

## Rules (do not break them)

1. **Never add site-specific data.** No real hostnames, IP addresses, container or service names, per-node memory readings, internal paths or internal product names. Use the placeholders already in use: `spark0`…`spark3`, `<HEAD-IP>`, `<user>`, `<panel-container>`, `<decision-model>`. `./scripts/check.sh` fails on violations — run it before every commit.
2. **Every factual claim needs a source** in `docs/sources.md`. If a source does not say it, do not write it. Mark derived numbers as derived; the only number that counts at run time is the measured `flare_total_kv_pages × 128`.
3. **Values that are instructions** (flags, limits, target pool, context size) live in `docs/facts.md` and in the Step 4 command in `docs/runbook.md` — change them together or not at all.
4. **No history.** No "v1 vs v2", no change logs, no old numbers — the files describe the current state only.
5. **Estimates are labelled.** The memory constants (75.0 / 1.43 / 5.2 / 2.0 GiB, ≈931 B per token) come from the core card and are upper-bound estimates.

## Where a change goes

| Change | File |
|---|---|
| a step, a command, a check | `docs/runbook.md` |
| a dictated value, the memory model, what to expect | `docs/facts.md` |
| rationale, traps, transport, known issues | `docs/why.md` |
| a new or changed link | `docs/sources.md` |
| rules for agents / contributors | `AGENTS.md`, `CONTRIBUTING.md` |

Run `./scripts/check.sh` before committing.
