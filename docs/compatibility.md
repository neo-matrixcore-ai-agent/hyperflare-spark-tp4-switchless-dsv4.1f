# Compatibility — what the runbook was reviewed against

| Component | Reviewed version |
|---|---|
| Engine | NVIDIA Flare **v0.8.0** (release 2026-12-28) — `flare-linux-arm64.tgz` + `SHA256SUMS` |
| Core | `local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE`, revision **`gb10`**, deployment `gb10-tp4-cluster` (481.19 GiB) |
| Base model | `deepseek-ai/DeepSeek-V4.1-Flash-1214` (MIT) |
| Hardware | 4 × NVIDIA DGX Spark (GB10, aarch64), 4-cable direct ring, 200 Gb/s QSFP links |
| Firmware | UEFI display reserved memory set to Auto / 0.5 GB (headless) |
| Kernel page size | **4 KiB** — a 64 KiB-page kernel is not part of this runbook |

## Not used — reviewed only

| Tool | Why not |
|---|---|
| `dgx-spark-memory-saver` | patches GPU page-table allocation for a **64 KiB** kernel; validated for one kernel/driver pair only; this runbook stays on 4 KiB pages |
| `dgx-spark-fan-control` | thermal fan floors — no memory effect |
| `dgx-spark-power-control` | power limits — no memory effect |
| `dgx-spark-networking` | a different ring stack; Flare needs only a unique 2-rank IPv4 subnet or LLDP per cable |
| `NVFlare` | a different project (federated learning) — name collision |

## Not verified

The estimates in [facts.md](facts.md) are marked as estimates. The measured `MemAvailable` of the nodes, the real KV bytes per token, ring speed over the relay and the behaviour of issue #1134 are confirmed only by a run — see [validation.md](validation.md).
