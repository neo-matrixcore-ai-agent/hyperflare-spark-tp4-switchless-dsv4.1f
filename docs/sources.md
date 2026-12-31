# Sources — everything this repository quotes or derives, and who wrote it

Checked 2026-12-30. Every factual statement in this repository comes from one of these documents; derived numbers are marked as derived in [facts.md](facts.md).

## The engine — NVIDIA/hyperflare-inference (Apache-2.0)

| Link | What it backs in this repository |
|---|---|
| https://github.com/NVIDIA/hyperflare-inference/releases/tag/v0.8.0 | release **v0.8.0** (2026-12-28); assets `flare-linux-arm64.tgz` (21 469 326 B), `SHA256SUMS`; no `.deb` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/dgx-spark.md | the archive install, the interactive publisher acceptance, the default served-model name `model` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/cli-design.md | `--memory-limit` forms and rules, `--kv-cache-limit`, the unified-memory concurrency cap, `--max-concurrency`, rank-0 `--served-model-name` / `--host` / `--port`, `flare doctor` checks and warnings, the VmSwap ≥ 1 MiB warning, `orbit stop` order |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/multi-host.md | ring = rank order = cables (port 0 → next rank's port 1); `--roce-ring` hardware hairpin needs an out-of-band TX Ethertype tagger; `--roce-ring --roce-proxy` CPU relay; the qualification list |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/orbit.md | `flare agent install --accept-first`, `orbit pair`, `[cluster.sparks] nodes` (order = the ring), placement, `--dry-run`, `orbit stop` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/api.md | `/health`, `/v1/models`, `/metrics`, `flare_total_kv_pages`, `flare_kv_cache_usage_ratio`, `flare_swapped_requests`, `flare_admission_rejections_total`, `/tokenize`, `/v1/messages/count_tokens`, `flare_sampling_parameter_clamped_total` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/packaging-and-release.md | `install.sh` auto-update vs manual archive extract; no official APT repository |
| https://github.com/NVIDIA/hyperflare-inference/issues/1134 | the open GB10 TP4 prefill stall on long prompts |

### Quotes used (exact wording)

| Quote | Source |
|---|---|
| “`--memory-limit 30g` caps Flare at `30 GiB` per selected GPU (weights, graphs, scratch, state, caches); `-30g` leaves `30 GiB` free at startup; `0.8` budgets 80% of CUDA-visible total memory (not free memory; other processes still limit supply).” | [docs/cli-design.md](https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/cli-design.md) |
| “A numeric `--memory-limit`, numeric `[memory] limit`, or configured `[memory] reserve` replaces the workstation ceiling, default serving reserve, `64 MiB` driver margin, and integrated-GPU reserves.” | [docs/cli-design.md](https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/cli-design.md) |
| “No official Flare APT repository host or release signing key fingerprint is published yet.” | [docs/packaging-and-release.md](https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/packaging-and-release.md) |
| “Hyperflare is not, and will never be, a replacement for production inference engines like vLLM.” | [README](https://github.com/NVIDIA/hyperflare-inference/blob/main/README.md) |
| “…tagger (rewriting multi-hop transit destinations only to e.g. `0x88b5`/`0x88b8`, leaving 1-hop peers `0x0800`) with `--transit-ethertype 0x88b5` on intermediate hosts.” | [docs/multi-host.md](https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/multi-host.md) |
| “GB10 (SM121) TP4 RoCEv2: intermittent GPU stall inside prefill6144 between 6 MiB and 30 MiB KIND_GATHER_SHARDS collectives” | [issue #1134](https://github.com/NVIDIA/hyperflare-inference/issues/1134) |

## The model core — Local Inference Lab

| Link | What it backs in this repository |
|---|---|
| https://huggingface.co/local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE/blob/gb10/README.md | the core card: 481.19 GiB, up to **32 concurrent requests**, 1,048,576 max context (quote below), 74.94–74.98 GiB GPU/rank, 1.43 GiB/rank scales, 47.22 GiB/rank Engram, disk 500+/130+ GiB, quantisation, fixed temperature 1.0, 4 images / 4 096 tokens, the two memory profiles the ≈931 B/token figure is derived from |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/blob/main/docs/models/deepseek.md | the `deepseek41` recipe: checkpoint, 128-token pages, concurrency-32 defaults, DSpark 7, Engram FP8, `--engram-quantization` |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/blob/main/docs/model-preparation.md | `ignition export`, multi-host export (`--ranks` / `ignition join`), the recipe table (TP 1–6, 1 048 576 context) |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/pull/753 | `--engram-quantization nvfp4` (merged 2026-12-29; FP8 188.8 GiB → 103.0 GiB) — the “not a lever” note in [why.md](why.md) |
| https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214 | the base checkpoint (MIT) |

### Quote used

| Quote | Source |
|---|---|
| “Text + Vision (`image_concurrency=4`), prompt logprobs (`scored_prefill`), up to **32 concurrent requests**, **1,048,576** max context” | [core card](https://huggingface.co/local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE/blob/gb10/README.md) |

## DGX Spark — NVIDIA documentation

| Link | What it backs in this repository |
|---|---|
| https://docs.nvidia.com/dgx/dgx-spark/index.html | the User Guide map |
| https://docs.nvidia.com/dgx/dgx-spark/release-notes.html | DGX OS 7.6.0, driver 580.178.04, CUDA 13.0.3, kernel 7.0.0-1019; Oct 2026 Dynamic Display Reserved Memory |
| https://docs.nvidia.com/dgx/dgx-spark/known-issues.html | `cudaMemGetInfo` ignores swap-reclaimable memory; the `drop_caches` workaround |
| https://docs.nvidia.com/dgx/dgx-spark/uefi-settings.html | Display Reserved Memory in UEFI (default 2 GB; Auto = 0.5 GB headless → +1.5 GiB) |
| https://docs.nvidia.com/dgx/dgx-spark/spark-clustering.html | QSFP ports 0/1, 200 Gb/s, two Ethernet + two RoCE interfaces per cable, approved cables |
| https://docs.nvidia.com/dgx/dgx-spark-porting-guide/latest/cuda.html | unified memory: GPUDirect RDMA unsupported |
| https://docs.nvidia.com/dgx/dgx-spark-porting-guide/latest/optimization.html | Display Reserved Memory sizes; the `NvidiaDispFrmSizeRequest` / `NvidiaDispFrmStatus` UEFI variables and their byte layout |
| https://github.com/NVIDIA/dgx-spark-playbooks/blob/main/nvidia/playbook-connect-multiple-sparks/README.md | four-device direct ring cabling (port 0 of each Spark → port 1 of the next); never mix direct and switch links |
| https://build.nvidia.com/playbooks/connect-multiple-sparks/advance | the manual cluster-setup playbook (same ring layout in NVIDIA's steps) |

## Reviewed, not used

| Link | What it is | Why it is here |
|---|---|---|
| https://github.com/jcartu/WARMIND/blob/main/docs/WARMIND-1214-DUO-DGX-SPARK-TP4-GUIDE.md | community runbook for the same 4× GB10 TP4 stack and base model, with a steering sidecar core | its memory profile is **not** ours (16 GiB Engram cache + `-10G` + `--kv-cache-limit memory` ≈ 12.7M KV/rank) — all technical points taken from it are backed by the NVIDIA issue or doc listed above (`#1262`, `#1232`/`#1233`, `#1287`) |

## Credits — the people and projects behind the sources

Everything above is their work; this repository only quotes and links it.

**NVIDIA Flare** — [NVIDIA/hyperflare-inference](https://github.com/NVIDIA/hyperflare-inference) (Apache-2.0). GitHub-listed contributors, most commits first: [@lukealonso](https://github.com/lukealonso), [@jcartu](https://github.com/jcartu), [@original-el8](https://github.com/original-el8), [@voipmonitor](https://github.com/voipmonitor), [@yatesdr](https://github.com/yatesdr), [@eugr](https://github.com/eugr), [@aliasocracy](https://github.com/aliasocracy), [@FujitsuPolycom](https://github.com/FujitsuPolycom), [@mark-yong](https://github.com/mark-yong), [@WynnD](https://github.com/WynnD).

**Hyperflare recipes** — [local-inference-lab/hyperflare-blackwell-recipes](https://github.com/local-inference-lab/hyperflare-blackwell-recipes) (Apache-2.0). Contributors: [@lukealonso](https://github.com/lukealonso), [@aliasocracy](https://github.com/aliasocracy), [@voipmonitor](https://github.com/voipmonitor), [@jcartu](https://github.com/jcartu), [@original-el8](https://github.com/original-el8), [@yatesdr](https://github.com/yatesdr), [@eugr](https://github.com/eugr), [@FujitsuPolycom](https://github.com/FujitsuPolycom), [@nero-](https://github.com/nero-), [@brandonmmusic-max](https://github.com/brandonmmusic-max), [@rickybrent](https://github.com/rickybrent).

**The model core** — published by Local Inference Lab, Inc. (signed publisher `local-inference-lab`); the base checkpoint `deepseek-ai/DeepSeek-V4.1-Flash-1214` by DeepSeek (MIT).

**DGX Spark documentation and playbooks** — NVIDIA Corporation (docs.nvidia.com; NVIDIA/dgx-spark-playbooks).

Third-party licence terms are in [NOTICE](../NOTICE) and [LICENSE](../LICENSE).
