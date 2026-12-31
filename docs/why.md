# WHY — why these values, the traps, and the limits

## What Hyperflare is

NVIDIA's local inference server (`NVIDIA/hyperflare-inference`, Apache-2.0, v0.8.0). A signed **core** — weights, graphs and kernels prepared ahead of time with Ignition (PyTorch) — is served by the Rust runtime (`flare`) without Python, Docker or vLLM. OpenAI- and Anthropic-compatible APIs. NVIDIA's own README: *"Hyperflare is not, and will never be, a replacement for production inference engines like vLLM"* — a specialised option when its hardware and model coverage fit.

The model is split across four ranks (TP4); every layer the nodes exchange intermediate results over the ring cables. **Rank order = the order of `nodes` in `orbit.toml`.**

## Why the head is `spark0`

The ring is symmetric: any cyclic rotation of the node list is valid with no cable change, because the rule is *rank r port 0 → rank r+1 port 1*. Keeping the head on the node that already carries the site's containers avoids moving the client-facing address (the API stays on the same host/IP as before). Memory-wise the head is the tightest node anyway (its capped container counted), so the head choice costs no pool.

## The memory model (why `-8G` and why 393 216 tokens)

From `docs/cli-design.md`:

- `--memory-limit=-Xg` **leaves X GiB free at start** → budget = `MemAvailable(start) − X` per rank. (A numeric limit replaces Flare's own margins.)
- `--kv-cache-limit N` targets **N tokens in the shared pool including private draft pages**; it rounds down to 128-token pages and **silently uses fewer pages** when memory or the prepared extent limits it.
- On unified memory (DGX Spark) the automatic concurrency is capped at **min(max_active, 8)** → pass `--max-concurrency 32`.
- The KV pool is replicated on every rank → **the tightest node sets the pool**.
- `/v1/cache/capacity` is unsupported on multi-host → read the pool from `/metrics`: `flare_total_kv_pages × 128`.
- `flare_kv_cache_usage_ratio = (request + reserved) / total`.

The core card's own rule for a clean gb10 node is `--memory-limit=-10G`. On a node whose co-tenant services already hold ~12 GiB, `-10G` would leave ~16.9M tokens of pool; `-4G` would give ~23.9M with only 4 GiB of reserve. **`-8G` is the floor decision**: budget = MemAvailable − 8, 8 GiB free at start on every node, pool ~19.2M maximum on the tightest node.

Target arithmetic: 32 × 393 216 = 12 582 912 tokens; with the 20 % buffer the pool must be ≥ 15 728 640 → set `--kv-cache-limit 15927808` (sized at 0.79 so a few draft pages cannot push the ratio over 0.80). 15 927 808 × 931 B = 13.81 GiB of KV per rank, Flare ≈ 97.44 GiB per rank → what is left free after launch is `effective MemAvailable − 97.44 GiB` and must stay ≥ 8 GiB on every node.

| context / user | working set | pool (0.79) | KV per rank | pool ÷ the −8G ceiling |
|---:|---:|---:|---:|---:|
| 540 672 (528 KiB) | 17.30M | 21.90M | 18.99 GiB | 114 % — **does not fit at −8G** |
| 480 000 | 15.36M | 19.44M | 16.86 GiB | 101 % |
| 425 984 | 13.63M | 17.26M | 14.96 GiB | 90 % |
| **393 216** (chosen) | **12.58M** | **15.93M** | **13.81 GiB** | **83 %** |
| 327 680 | 10.49M | 13.27M | 11.51 GiB | 69 % |

The ceiling is the tightest node's −8G budget (measured in Step 0): `MemAvailable_eff − 8 − 83.6 GiB`. On the reference layout it was ≈ 19.2M tokens; if your measured ceiling is different, the percentages move but the chosen pool stands as long as every node keeps ≥ 8 GiB free.

## The traps

**The capped co-tenant.** A container with a 10 GiB memory cap that currently holds only ~3 GiB makes plain `free -m` read ~7 GiB more than what is really usable. Use the **effective** number: `MemAvailable − (cap − current)`. And **never use `--kv-cache-limit memory`**: with it Flare would take ~107 GiB and the first spike of the container toward its cap would take the site down. The numeric `--kv-cache-limit` is also the safety net when a cap is unset. Cap the container (`limits.memory`) and the GPU decision model (`HostConfig.Memory`, bytes, 0 = unset) so what `free -m` shows is what can be relied on.

**Page cache on unified memory** understates `MemAvailable` (NVIDIA known issues). Flush it before reading: `sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'` — and again right before the launch.

**Swap.** Flare warns at `VmSwap ≥ 1 MiB` of a flare process (nonzero row cache). Check with `for p in $(pgrep -x flare); do grep '^VmSwap:' /proc/$p/status; done`.

**0.800000 is not "≤ 0.80".** `flare_kv_cache_usage_ratio = (request + reserved) / total`: size the load test at **0.79** of the measured pool (`per_req = floor(pool × 0.79 / 32)`) so draft pages and a partially filled last page cannot flip the gate.

**Interactive `flare download`** — run it directly in `tmux`, never inside `$( … )` (the publisher prompt would be swallowed and the 481 GiB download dies with the shell). First use asks you to type the namespace `local-inference-lab`.

**`--served-model-name`** is a rank-0 flag; without it the served name is the default `model`.

**`install.sh` auto-updates** in the background; the archive extract does not. There is **no official APT repository** and v0.8.0 ships **no `.deb`** — GitHub Releases only.

**`nvidia-smi` prints `memory.total [N/A]`** on unified memory — expected.

**No T = 0.** The core fixes `temperature=1.0`, `top_p=1.0`, `top_k=-1`; a request with `temperature: 0` is served at 1.0 with **no signal** in the response (`flare_sampling_parameter_clamped_total` counts it).

**Vision is bounded** to 4 images / 4 096 visual tokens per request.

**`flare doctor` warns about MTU 9000** on direct links — warning, not failure. It fails on a wrong driver, missing links, bad GIDs/prefixes/overlaps.

**No neighbour-failure recovery**: a fault = stop all ranks together (`flare orbit stop`; rank zero first, peers 30 s later) and restart with the same `orbit run` — peers' caches stay.

**Disk prefix cache is not enabled here — if it ever is:** pass `--lossless-kv-compression cpu`, never `gpu` (#1262: an exported TP4 GB10 core needs all 48 SMs, the GPU codec reserves 2 → `46 < 48` and the start fails), keep `--prefix-cache-memory 0` on separate hosts, and only on a `flare` that contains #1233 (in v0.8.0 and later) — without it a multi-host `--prefix-cache-disk` eviction overflows the 64-frame record backlog and stops the server (#1232).

## Transport

`--roce-ring` (default) is **hardware hairpin**: qualified on 4 DGX Sparks for DeepSeek-V4.1-Flash TP4, but it needs `scripts/setup_cx7_hairpin_ring.sh --apply`, `devlink dev eswitch mode legacy`, a factory Global Pause — and **an out-of-band sending-host TX Ethertype tagger (e.g. 0x88b5) that is not in the repository**. `--roce-ring --roce-proxy` is the CPU relay: twice the inter-rank memory traffic, nothing to set up on the host; qualified for Qwen3.8-Flash / GLM-5.3 TP4 — **not explicitly for DeepSeek TP4** (the `gb10` core's RoCE proxy ABI 15 is expected to run over it). That is why the relay is used **only on the owner's go**. For a later phase only: a community **destination-keyed** TX tagger (`networking/cx7_tx_tag.c` in `tu95/sparking` and `bonellisystems/DeepSeek-V4.1-Flash-Pico-4x-DGX-Spark`, a per-`(ib_dev, dst_ip)` RDMA-TX rewrite `0x0800 → 0x88b5`) follows the same design this script expects — community-authored, unqualified by NVIDIA and not used in this runbook.

**Open issue #1134** — "GB10 (SM121) TP4 RoCEv2: intermittent GPU stall inside prefill6144" on long prompts. Its reporter ran `--memory-limit=-4GiB --roce-ring [--roce-proxy] --max-concurrency 32`; on the pre-fix stack 3/3 hairpin runs and 8/10 proxy runs failed. Fixed upstream in FlashInfer (`flashinfer#540`, `prefill_mg` v24), the `gb10` core rebuilt 24.12: a community run of the same 4× GB10 TP4 stack reports clean ~13.4k tok/s at 128K prefill and ~300 tok/s aggregate at 1K × 32 — not verified on other machines. Hence the 30–60 min stress in Step 7.

**Watch item #1287** — the same 4× GB10 TP4 stack (32 concurrent, prompts up to 804K) hit a **RoCE collective timeout waiting for rank 3 (HCA 0) after ~25 h / 667 requests**, with no fabric errors on any port. Not a blocker for a 30–60 min test; if this stack is ever promoted beyond testing, keep the full-cluster restart procedure and add a stalled-request watchdog.

## Not a lever

- **NVFP4 Engram** (PR #753, merged 2026-12-29): a *preparation* flag (`--engram-quantization nvfp4`) that re-quantises the Engram tables written into a core (FP8 188.8 GiB → 103.0 GiB). The published `gb10` core stores FP8, a core is signed and immutable → it would need a fresh core built from the 475 GiB checkpoint. And with disk-backed Engram it frees **disk**, not KV RAM. Derived from the PR's own row sizes (FP8: 256 B weights + 8 B scales = 264 B/row; NVFP4: 128 B + 16 B block-16 FP8 scales = 144 B/row): the per-row **scale** bytes double, so the resident scales would grow from 1.43 to ≈ 2.86 GiB/rank — it costs RAM rather than saving it.

## What other 4-Spark stacks dictate — and why we keep our numbers

A community runbook for the same hardware and base model ([`jcartu/WARMIND`](https://github.com/jcartu/WARMIND/blob/main/docs/WARMIND-1214-DUO-DGX-SPARK-TP4-GUIDE.md), 1214 with a per-request steering sidecar) uses a different serving memory profile:

| | WARMIND 1214 runbook | this runbook |
|---|---|---|
| free-memory reserve | `--memory-limit=-10G` | `-8G` |
| KV limit | `--kv-cache-limit memory` | numeric `15927808` |
| Engram row cache | `--embedding-table-cache-size 16GiB` | `2GiB` |
| KV result on clean 128 GB Sparks | ≈ **12.66–12.77M tokens/rank** | **15.93M** target |
| core | community-signed WARMIND-DUO core (steering sidecar) | publisher-signed `gb10` core |

Their profile leaves fewer KV tokens than our target **before** any co-tenant is counted, and `--kv-cache-limit memory` is exactly the capped-co-tenant trap above (see [The traps](#the-traps)). We keep our numbers. From that runbook only the operational pointers above are used (`#1262`, `#1232`/`#1233`, `#1287`, the `flare inspect` pre-launch check, subshell-wrapped blocks, `--tensor-parallel 4` on manual rank starts) — each backed by the NVIDIA issue or doc it cites, not by the runbook itself.

## Version notes (as of 2026-12-31)

- **Reviewed and pinned: `flare` v0.8.0** (2026-12-28; 8 releases in December, v0.7.5 … v0.8.0; the release cadence is many commits a week — re-check the release page before a run).
- **v0.8.1** (2026-12-31, 194 commits after v0.8.0): ships `.deb` packages again (amd64 + arm64; v0.8.0 had none); adds **rail-agnostic RoCE proxy ABI 16 and zero-flag legacy rail folding** (NVIDIA/hyperflare-inference #1356); rejects a legacy core (proxy ABI ≤ 15) with two rails on a **single-rail** ring, chain or hairpin **at startup**; explicit `--roce-hairpin` flag (mutually exclusive with `--roce-proxy`); `--rendezvous-token-file`; `flare inspect` lists captured MTP draft depths; `flare doctor` checks transparent hugepages. The `gb10` core is still proxy ABI 15 / dual-rail (revision unchanged since 2026-12-24) → do not switch to v0.8.1 for this run without re-checking the rail question.
- The core card numbers (32 concurrent, 1 048 576 context, 74.94–74.98 GiB fixed per rank, 1.43 GiB scales, 47.22 GiB/rank Engram, 481.19 GiB, disk 500+/130+ GiB, Execution ABI 6, RoCE Proxy ABI 15, runtime v0.7.5+) are the basis of every estimate here.
