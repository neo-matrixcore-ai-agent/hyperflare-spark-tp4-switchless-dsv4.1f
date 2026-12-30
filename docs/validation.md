# Validation — what a run measures, and where the numbers go

**No measurements are recorded yet.** This page says what a run records; measured data is kept under [results/](../results/README.md).

## What a run measures

| What | Where it is read | Gate |
|---|---|---|
| KV pool | `flare_total_kv_pages × 128` from `/metrics` | target **15 927 808**; if lower — continue at `per_req = floor(pool × 0.79 / 32)`, report the number (goal reached only at ≥ 15 728 640) |
| Pool usage under load | `flare_kv_cache_usage_ratio` while 32 requests run | ≤ 0.80 |
| Swap / preemption | `flare_swapped_requests`, `flare_admission_rejections_total`, `VmSwap` | 0; 0; < 1 MiB per flare pid |
| Free memory after launch | `free -m` (effective) on every node | ≥ 8 GiB on every node |
| Speed | TTFT and decode at C = 1 / 8 / 32 | no published ring baseline — record only |
| Stability | 30–60 min stress with 4–8 long prompts | no rank stall |

## How results are recorded

- one directory per run: `results/<YYYY-MM-DD>/`
- raw outputs as captured (`free -m`, `/metrics` excerpts, `flare doctor`, the `--dry-run` placement, the stress log)
- a short `summary.md` in the same directory with the table above filled in
- no site-specific names or addresses — the placeholders of the [runbook](runbook.md) are used

## Known open issue

Issue #1134 (GB10 TP4 prefill stall on long prompts) is the risk the stress step covers — see [why.md](why.md#transport).
