# SOURCES — every link behind every claim

All facts in this repository are quoted or derived from these sources (checked 2026-12-30).

## The engine — NVIDIA/hyperflare-inference (Apache-2.0)

| Link | What it backs |
|---|---|
| https://github.com/NVIDIA/hyperflare-inference/releases/tag/v0.8.0 | release **v0.8.0** (2026-12-28); assets `flare-linux-arm64.tgz` (21 469 326 B), `SHA256SUMS`; no `.deb` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/dgx-spark.md | the archive install, `--memory-limit 60G` example, the interactive publisher acceptance, the default model name `model` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/cli-design.md | `--memory-limit=-Xg` (X GiB free at start; budget = MemAvailable − X), `--kv-cache-limit N` (incl. private draft pages; fewer pages if memory is short; `memory` = take what fits), the unified-memory cap 8, `--max-concurrency`, rank-0 `--served-model-name` / `--host` / `--port`, `flare doctor` checks and warnings, the VmSwap ≥ 1 MiB warning, `orbit stop` order |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/multi-host.md | ring = rank order = cables (port 0 → the next rank's port 1), `--roce-ring` hardware hairpin (needs the out-of-band TX Ethertype tagger, not in the repo), `--roce-ring --roce-proxy` (CPU relay, 2–16 ranks), the qualification list |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/orbit.md | `flare agent install --accept-first`, `orbit pair`, `[cluster.sparks] nodes` (order = the ring), placement, `--dry-run`, `orbit stop`, rank-0 API flags |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/api.md | `/health`, `/v1/models`, `/metrics`, `flare_total_kv_pages`, `flare_kv_cache_usage_ratio`, `flare_swapped_requests`, `flare_admission_rejections_total`, `/tokenize`, `/v1/messages/count_tokens`, `flare_sampling_parameter_clamped_total` |
| https://github.com/NVIDIA/hyperflare-inference/blob/main/docs/packaging-and-release.md | `install.sh` auto-update vs manual archive extract; the assets; no official APT repository |
| https://github.com/NVIDIA/hyperflare-inference/issues/1134 | the open GB10 TP4 prefill stall on long prompts |

## The model core — Local Inference Lab

| Link | What it backs |
|---|---|
| https://huggingface.co/local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE/blob/gb10/README.md | the core card: 481.19 GiB, 32 concurrent, 1 048 576 context, 74.94–74.98 GiB GPU/rank, 1.43 GiB/rank scales, 47.22 GiB/rank Engram, disk 500+/130+ GiB, quantisation (MXFP4 experts + CSF, BF16 MLA/head, NVFP4 draft, FP8 Engram), fixed temperature 1.0, 4 images / 4 096 tokens, the two memory profiles the ≈931 B/token figure is derived from |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/blob/main/docs/models/deepseek.md | the `deepseek41` recipe: checkpoint, 128-token pages, concurrency-32 defaults, DSpark 7, Engram FP8, `--engram-quantization` (PR #753) |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/blob/main/docs/model-preparation.md | `ignition export`, multi-host export (`--ranks` / `ignition join`), the recipe table (TP 1–6, 1 048 576 context) |
| https://github.com/local-inference-lab/hyperflare-blackwell-recipes/pull/753 | `--engram-quantization nvfp4` (merged 2026-12-29; FP8 188.8 GiB → 103.0 GiB) |
| https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214 | the base checkpoint (MIT) |

## DGX Spark — NVIDIA documentation

| Link | What it backs |
|---|---|
| https://docs.nvidia.com/dgx/dgx-spark/index.html | the User Guide map |
| https://docs.nvidia.com/dgx/dgx-spark/release-notes.html | DGX OS 7.6.0, driver 580.178.04, CUDA 13.0.3, kernel 7.0.0-1019; Oct 2026 Dynamic Display Reserved Memory |
| https://docs.nvidia.com/dgx/dgx-spark/known-issues.html | `cudaMemGetInfo` ignores swap-reclaimable memory; the `drop_caches` workaround |
| https://docs.nvidia.com/dgx/dgx-spark/uefi-settings.html | Display Reserved Memory in UEFI (default 2 GB; Auto = 0.5 GB headless → +1.5 GiB) |
| https://docs.nvidia.com/dgx/dgx-spark/spark-clustering.html | QSFP ports 0/1, 200 Gb/s, two Ethernet + two RoCE interfaces per cable, approved cables |
| https://docs.nvidia.com/dgx/dgx-spark-porting-guide/latest/cuda.html | unified memory: GPUDirect RDMA unsupported |
| https://docs.nvidia.com/dgx/dgx-spark-porting-guide/latest/optimization.html | Display Reserved Memory sizes; the `NvidiaDispFrmSizeRequest` / `NvidiaDispFrmStatus` UEFI variables and their byte layout |
| https://github.com/NVIDIA/dgx-spark-playbooks/blob/main/nvidia/playbook-connect-multiple-sparks/README.md | four-device direct ring cabling (port 0 of each Spark → port 1 of the next); never mix direct and switch links |
| https://build.nvidia.com/playbooks/connect-multiple-sparks/advance | the manual cluster-setup playbook (same ring layout in NVIDIA's own steps) |

## Reviewed, not used

| Link | Why not |
|---|---|
| https://github.com/NVIDIA/NVFlare | a different project (federated learning) — name collision only |
| https://github.com/christopherowen/dgx-spark-memory-saver | 64 KiB-kernel page-table packing: only validated for specific kernel/driver pairs; Flare's host mapping is qualified on 4 KiB pages |
| https://github.com/christopherowen/dgx-spark-fan-control | thermal fan floors/curve — no memory effect |
| https://github.com/christopherowen/dgx-spark-power-control | power limits — no memory effect |
| https://github.com/christopherowen/dgx-spark-networking | a different ring stack; Flare does not use it (it only needs a unique 2-rank IPv4 subnet or LLDP per cable) |

## Credits

The runbook was built from NVIDIA's public documentation, the Local Inference Lab core card and the community projects listed above. All trademarks remain with their owners; third-party terms (Apache-2.0 for NVIDIA Flare and the recipes, MIT for the core and base model) remain applicable.
