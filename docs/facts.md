# FACTS — dictated values, memory per node, what to expect

Everything here is either a quote from a source (see [SOURCES.md](SOURCES.md)) or an arithmetic derivation from it. Estimates are marked as such — the number that counts is the **measured** `flare_total_kv_pages × 128`.

## The values we dictate (and check right after launch)

| Key | What it carries | What it should say |
|---|---|---|
| Engine | the binary | `flare` **v0.8.0** — `flare-linux-arm64.tgz` checked against the release `SHA256SUMS`; manual archive extract (not `install.sh`, which auto-updates) |
| Core | what is served | `local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE`, revision **`gb10`**, deployment **`gb10-tp4-cluster`**, **481.19 GiB**; publisher `local-inference-lab` (fingerprint `937c0143…`); cache `~/.cache/flare/cores` on the head |
| Base model & quantisation | | `deepseek-ai/DeepSeek-V4.1-Flash-1214` (MIT) — routed MoE experts **MXFP4** + 1-bit CSF scales, MLA **BF16**, token head **BF16**, draft head **NVFP4**, Engram **FP8** (disk-backed), KV pages 128 tokens |
| Ring / cables | | 4-cable direct ring: `spark0` p0 ↔ `spark1` p1 · `spark1` p0 ↔ `spark2` p1 · `spark2` p0 ↔ `spark3` p1 · `spark3` p0 ↔ `spark0` p1 |
| Nodes / ranks | order *is* the ring | **`spark0` = 0 (head, controller, API)** · `spark1` = 1 · `spark2` = 2 · `spark3` = 3 → `nodes = ["spark0","spark1","spark2","spark3"]` |
| Transport | | `--roce-ring --roce-proxy` (CPU relay; only on the owner's go) |
| Slots | | **`--max-concurrency 32`** (the automatic cap on unified memory is 8) |
| Context per request | | **393 216 tokens** (384 KiB = 3 072 pages of 128) — the client-side window; the core's own ceiling is 1 048 576 |
| KV | | **`--kv-cache-limit 15927808`** (= 124 436 pages of 128 = 32 × 393 216 ÷ 0.79; the exact 20 % requirement is 15 728 640) |
| Memory | | **`--memory-limit=-8G`** = 8 GiB free at start (**floor** — no smaller reserve: not `-6G`, not `-4G`). One value for the whole `orbit run`; each rank computes `budget = its own MemAvailable − 8`, so it binds only on the tightest node |
| Engram | | `--embedding-table-storage disk --embedding-table-resident-scales --embedding-table-cache-size 2GiB --embedding-table-workers 4` |
| Speculation / scheduler | | `--mtp-draft-tokens 7 --mtp-adaptive-verification --scheduler-policy balanced` |
| API | | rank 0: `--host 127.0.0.1 --port 8100 --served-model-name deepseek-v4.1-flash-1214` + socat `0.0.0.0:8000 → 127.0.0.1:8100`; clients `http://<HEAD-IP>:8000/v1` |
| UEFI display reservation | +1.5 GiB on every node | `NvidiaDispFrmStatus` = `06 00 00 00 00 00 02 00 00` (Auto, 512 MiB); `MemTotal` ≈ 126 144 MiB (123.2 GiB) |
| Disk | | head ≥ 500 GiB free; peers ≥ 130 GiB |
| Paths | | binary `~/.local/bin/flare`; agent `~/.local/lib/flare-agent/flare` + `flare-agent` user unit (port 29900); config `~/.config/flare/orbit.toml`; cores `~/.cache/flare/cores`; HF token `~/.cache/huggingface/token` (0600) |
| Target | | **15 927 808** (`flare_total_kv_pages × 128`). If lower: continue with `per_req = floor(measured_pool × 0.79 / 32)` and report the number — the 32 × 393 216 goal is reached only at ≥ 15 728 640 |

## The memory arithmetic

Contract per rank: `KV_GiB ≈ MemAvailable_eff − X − 81.6 − cache_GiB`

| constant | value |
|---|---:|
| fixed (TP4 GPU/rank, card 74.94–74.98) | 75.0 GiB |
| resident scales (disk profile) | 1.43 GiB |
| Engram row cache | 2.0 GiB |
| overhead (buffers, pools …) | ≈ 5.2 GiB |
| **KV cost** | **≈ 931 B per token per rank** — upper bound; 880–906 plausible → 1 GiB ≈ 1.15–1.22M tokens |

The 931 B/token figure is derived from the card's two published profiles (1.36M KV tokens with `-10G` + 25 GiB cache; ~31M with `-8G` + 2 GiB cache). A node's **effective** MemAvailable is the measured `MemAvailable` minus any reservation a co-tenant holds on paper but not in RAM (`cap − current`).

How to fill the table from your Step 0 readings (after the UEFI step a clean node shows ≈ 120.0 GiB with ≈ 3.2 GiB for the DGX OS; your numbers will differ slightly — the **effective** column already subtracts any co-tenant's not-yet-held reserve):

| Node | Rank | Effective MemAvailable (measured) | Budget at −8G | KV ceiling | Tokens ceiling |
|---|---:|---:|---:|---:|---:|
| head | 0 | M₀ | M₀ − 8 | M₀ − 8 − 83.6 | GiB × 1.153M |
| `spark1` | 1 | M₁ | M₁ − 8 | M₁ − 8 − 83.6 | … |
| `spark2` | 2 | M₂ | M₂ − 8 | M₂ − 8 − 83.6 | … |
| `spark3` | 3 | M₃ | M₃ − 8 | M₃ − 8 − 83.6 | … |

The **ceiling** of the pool is the smallest of the four (normally the node with the largest co-tenant memory). The **decided pool** sits below it:

| with the decided `--kv-cache-limit 15927808` | value |
|---|---:|
| working set (32 × 393 216) | 12 582 912 tokens |
| pool | 15 927 808 tokens = 124 436 pages |
| layout of the pool | 0.79 of it used at full 32 slots |
| KV per rank | **13.81 GiB** |
| Flare total per rank (81.6 + 2.0 + 13.81) | **97.44 GiB** |
| free after launch on a node | effective MemAvailable − 97.44 GiB |
| must be | **≥ 8 GiB effective on every node** (the floor) |

If the measured effective MemAvailable on any node is below ≈ 105.5 GiB the floor cannot be held with this pool — report the readings; do not change flags.

**Note on the numeric cap:** `--kv-cache-limit` is a cap, so `/metrics` shows the cap (15 927 808), not the node's maximum. To read the true −8G ceiling of a node, boot once with a higher numeric value (e.g. `--kv-cache-limit 21760000`) and read `flare_total_kv_pages × 128` — that is a separate measurement, not the target.

## What to expect (honest)

- **Pool:** the target is **15 927 808** (32 × 393 216 with the 20 % buffer; load test `per_req = floor(measured_pool × 0.79 / 32)` ≈ **393 000**). Report a higher measured pool; **stop and report if below 15 927 808 (floor 15 728 640)**.
- **Speed:** ring numbers for this core are not published. The card's numbers were measured **on a switch** — upper reference only (cold prefill ~15.9–16.1k tok/s at 65–262K; decode C=1 code ~125 tok/s; C=32 coding ~638 tok/s). The relay path (`--roce-proxy`) has an unmeasured diagonal cost.
- **No T = 0**: `temperature`/`top_p`/`top_k` are fixed at 1.0/1.0/−1 — deterministic temperature-0 checks do not apply.
- **Vision**: 4 images / 4 096 visual tokens per request (`image_concurrency = 4`).
- **Risk:** issue #1134 (GB10 TP4 prefill stall on long prompts) is open — the 30–60 min stress covers it. Watch item #1287 (RoCE collective timeout after ~25 h at concurrency 32) is outside this test — see [why.md](why.md#transport).
- **Pre-launch check:** `flare inspect <core>/model.safetensors --tensor-parallel 4 --all --json` must show the `gb10-tp4-cluster` deployment with Execution ABI `6` / RoCE Proxy ABI `15`.
- **All numbers above are estimates** until the boot metrics are read; the driver is the measured `flare_total_kv_pages × 128`, the load-run ratio (`≤ 0.80`), `flare_swapped_requests = 0` and `VmSwap < 1 MiB`.

## Success criteria

1. `flare --version` = v0.8.0 on the four; `flare orbit status --cluster sparks` shows four nodes.
2. Launch completes; `/health` and one chat completion succeed from `http://<HEAD-IP>:8000/v1` with model `deepseek-v4.1-flash-1214`.
3. `flare_total_kv_pages × 128` is measured and returned — target **15 927 808**.
4. The 32-request run at `floor(measured_pool × 0.79 / 32)` tokens shows `flare_kv_cache_usage_ratio ≤ 0.80`, `flare_swapped_requests` 0, `flare_admission_rejections_total` 0.
5. After boot: **effective** `free -m` ≥ 8 GiB on every node; `VmSwap` < 1 MiB on every `flare` pid; no swap growth.
6. 30–60 min stress passes without a rank stall.
7. The co-tenant services stay up the whole time.
