# Hyperflare (NVIDIA Flare) — DeepSeek-V4.1-Flash on 4 × DGX Spark (ring, no switch)

> **Coding agents:** skip the prose and read [AGENTS.md](AGENTS.md) first.

A step-by-step runbook for serving **DeepSeek-V4.1-Flash-1214** with **NVIDIA Flare** (`flare` v0.8.0) on four DGX Sparks connected in a 4-cable ring — **32 concurrent requests of 393 216 tokens**, with the co-tenant services left running.

The engine is [NVIDIA/hyperflare-inference](https://github.com/NVIDIA/hyperflare-inference) (Apache-2.0). The model core is [local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE](https://huggingface.co/local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE), revision `gb10` (MIT).

| Doc | What is in it |
|---|---|
| **README.md** (this file) | the runbook: what you get, what you need, the commands, what to send back |
| [docs/FACTS.md](docs/FACTS.md) | every dictated value, the memory table, what to expect (numbers, honest) |
| [docs/WHY.md](docs/WHY.md) | why these values: memory arithmetic, traps, known limits, known issue #1134 |
| [docs/SOURCES.md](docs/SOURCES.md) | every link behind every claim, and credits |

**Placeholders** — site-specific names and addresses are not in this repo:
`spark0` = the head (rank 0, API + controller), `spark1` / `spark2` / `spark3` = the other three; `<HEAD-IP>` = the head's LAN address; `<panel-container>` = a container with a memory cap that shares a node; `<decision-model>` = a GPU model container that shares a node.

## Repository layout

```
README.md              this runbook
AGENTS.md              rules for coding agents
CONTRIBUTING.md        how to propose a change
SECURITY.md            reporting
NOTICE                 third-party attributions
LICENSE                MIT
docs/FACTS.md          dictated values, memory model, expectations
docs/WHY.md            rationale, traps, transport, known issues
docs/SOURCES.md        links and credits
scripts/check.sh       leak guard + structure check (also run in CI)
.github/workflows/     CI: ./scripts/check.sh
```

---

## What you get at the end

| | |
|---|---|
| Slots | **32** concurrent requests (`--max-concurrency 32`) |
| Window per request | **393 216 tokens** (384 KiB; prompt + `max_tokens`). The core's own ceiling is 1 048 576 |
| KV pool | **15 927 808 tokens** (`--kv-cache-limit 15927808`; 124 436 pages × 128) |
| Memory | `--memory-limit=-8G` — 8 GiB kept free at start on the tightest node |
| Nodes | 4 ranks, `nodes = ["spark0","spark1","spark2","spark3"]`; **spark0 is the head** (rank 0, API + controller) |
| API | `http://<HEAD-IP>:8000/v1` — model name `deepseek-v4.1-flash-1214` |
| Transport | `--roce-ring --roce-proxy` (CPU relay over the ring cables; no cable change) |

The pool is the **minimum across the four ranks** — the node with the least effective MemAvailable (one that carries co-tenant services) sets it; measure it in Step 0.

---

## Before you start — the window must have

- [ ] the four Sparks in the **4-cable direct ring**: `spark0` p0 ↔ `spark1` p1 · `spark1` p0 ↔ `spark2` p1 · `spark2` p0 ↔ `spark3` p1 · `spark3` p0 ↔ `spark0` p1
- [ ] UEFI display reserved memory set to **Auto / 0.5 GB** (headless) → +1.5 GiB RAM per node
- [ ] the co-tenant services that share the nodes are in their final place (the site notes say which node carries which)
- [ ] the model that was on port 8000 stopped (`ss -tlnp | grep ':8000'` empty)
- [ ] SSH to all four as the same login user (`<user>` below — every command runs as it)
- [ ] a read-only Hugging Face token on `spark0`
- [ ] **an explicit go for the transport** — `--roce-ring --roce-proxy` is used only on the owner's go (see [docs/WHY.md](docs/WHY.md#transport))

---

## Step 0 — Facts (read-only)

On **every node** (`<user>@spark0..3`):

```sh
sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'     # page cache can understate MemAvailable on unified memory
uname -m; uname -r; getconf PAGESIZE; cat /sys/module/nvidia/version
free -m | head -2
swapon --show
df -BG --output=target,avail /
nvidia-smi --query-gpu=name,memory.total --format=csv     # memory.total prints [N/A] on DGX Spark — expected
sudo od -An -tx1 /sys/firmware/efi/efivars/NvidiaDispFrmStatus-284e19b9-235f-4aab-ae4c-190456d1bd76
```

On every node that carries a memory-capped co-tenant (there is at least one; the head usually has one):

```sh
# the container's cap (the agreed value, e.g. 10GiB)
lxc config get <panel-container> limits.memory
lxc list <panel-container> --format csv -c nsM
lxc info <panel-container> | grep -i 'Memory (current)'

# the GPU model's cgroup cap in bytes (e.g. 12884901888 = 12 GiB; 0 = unset)
docker inspect -f '{{.HostConfig.Memory}} {{.Name}}' <decision-model>
docker stats --no-stream <decision-model>
```

Write down and check:

- `MemAvailable` on all four. **On a node whose co-tenant has a memory cap, subtract its not-yet-held reserve**: `cap − current` → the *effective* value (e.g. cap 10 GiB, 3 GiB in use → subtract 7 GiB from the reading). **The smallest effective value sets the pool.**
- UEFI bytes: first 4 bytes are EFI attributes; then **mode (1 byte) + MiB (LE, 4 bytes)**. Expected `06 00 00 00  00  00 02 00 00` → Auto, 512 MiB. If mode is `03` (2 GB), the UEFI step is missing → **stop and report**.
- Caps as agreed (do not change another service's limit); if a cap is unset (`0`), write it in the report.
- Disk: `spark0` ≥ 500 GiB free; peers ≥ 130 GiB. `swapon --show` → no growth.

## Step 1 — Install `flare` v0.8.0

On **every node** — manual archive install (**not** `install.sh`, which auto-updates in the background):

```sh
VER=v0.8.0
base="https://github.com/NVIDIA/hyperflare-inference/releases/download/${VER}"
WORK=$(mktemp -d) && cd "$WORK"
curl -fsSLo flare-linux-arm64.tgz "${base}/flare-linux-arm64.tgz"
curl -fsSLo SHA256SUMS           "${base}/SHA256SUMS"
grep ' flare-linux-arm64.tgz$' SHA256SUMS | sha256sum -c -      # expects: flare-linux-arm64.tgz: OK
tar -xzf flare-linux-arm64.tgz
install -D -m 755 flare/flare "$HOME/.local/bin/flare"
cd "$HOME" && rm -rf "$WORK"
flare --version                                                  # v0.8.0
```

If the shell cannot find `flare`, log out and back in (`~/.local/bin` is in `PATH`).

## Step 2 — `flare doctor`, agents, pairing

On **every node**:

```sh
flare doctor                  # pass; an MTU 9000 warning on direct links is expected (warning, not failure)
flare agent install --accept-first
```

On the head (`spark0`):

```sh
flare orbit pair spark0 spark1 spark2 spark3          # if names do not resolve: use IP:29900 for each
```

then append to `~/.config/flare/orbit.toml` on `spark0` (keep the pairing records):

```toml
[cluster.sparks]
nodes = ["spark0", "spark1", "spark2", "spark3"]     # THE ORDER IS THE RING
```

```sh
flare orbit status --cluster sparks
flare orbit check --cluster sparks --roce-ring --roce-proxy     # read-only rail probes
```

## Step 3 — Hugging Face token and the core (on `spark0`, in `tmux`)

```sh
mkdir -p ~/.cache/huggingface
printf '%s\n' '<read-only HF token>' > ~/.cache/huggingface/token
chmod 600 ~/.cache/huggingface/token
```

Then, in `tmux` on `spark0` — run `flare download` **directly**, not inside `$( … )` (the prompt would be swallowed and the 481 GiB download dies with the shell):

```sh
flare download local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE --revision gb10 --tensor-parallel 4
```

- First use is interactive: check the printed publisher (`Local Inference Lab, Inc.`, fingerprint starting `937c0143`) and the MIT licence, then type the namespace **`local-inference-lab`** to accept.
- 481.19 GiB; the signature and every digest are verified. When it finishes, the last printed line is the core path — copy it:

```sh
core_path=<paste the printed path>          # under ~/.cache/flare/cores/…
echo "$core_path"
```

## Step 4 — Dry run (nothing is launched)

On `spark0`:

```sh
flare orbit run "spark0:${core_path}/model.safetensors" \
  --cluster sparks --name hyperflare \
  --deployment gb10-tp4-cluster \
  --roce-ring --roce-proxy \
  --max-concurrency 32 \
  --mtp-draft-tokens 7 --mtp-adaptive-verification \
  --scheduler-policy balanced \
  --embedding-table-storage disk --embedding-table-resident-scales \
  --embedding-table-cache-size 2GiB --embedding-table-workers 4 \
  --kv-cache-limit 15927808 \
  --memory-limit=-8G \
  --host 127.0.0.1 --port 8100 --served-model-name deepseek-v4.1-flash-1214 \
  --dry-run
```

Expect: 4 members, one GPU per node, rank order `spark0, spark1, spark2, spark3`, the memory limit applied, ring/relay mode, no launch. **If the placement or the order differs — stop and send the output.**

## Step 5 — Launch

Right before it, on every node once more: `sudo sh -c 'sync; echo 3 > /proc/sys/vm/drop_caches'` and `free -m`.
Run the same command **without `--dry-run`** in `tmux` on `spark0` (or add `--detach`, then `flare orbit attach hyperflare`). The first start sends the core's shards to the peers over the cables — count that time.

```sh
curl -fsS http://127.0.0.1:8100/health
curl -fsS http://127.0.0.1:8100/v1/models
```

Bridge for the clients on `spark0` — check the port is free, then start `socat` detached:

```sh
ss -tlnp | grep ':8000'                                # must print nothing
nohup socat TCP-LISTEN:8000,bind=0.0.0.0,reuseaddr,fork TCP:127.0.0.1:8100 >/tmp/socat-8000.log 2>&1 &
```

**Two checks right away:**

```sh
curl -fsS http://127.0.0.1:8100/health
curl -fsS http://<HEAD-IP>:8000/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"deepseek-v4.1-flash-1214","messages":[{"role":"user","content":"Say hello."}],"max_tokens":64}'
```

Expected: `ok`; JSON with `choices` and `"model":"deepseek-v4.1-flash-1214"`.

## Step 6 — Verify (before any load)

On `spark0`:

```sh
curl -fsS http://127.0.0.1:8100/metrics > /tmp/flare-metrics.txt
grep -E '^flare_(total_kv_pages|device_kv_pages|kv_cache_usage_ratio|swapped_requests|admission_rejections_total)' /tmp/flare-metrics.txt
```

- **`flare_total_kv_pages × 128`** — write it down. The target is **15 927 808**. **If it is smaller than 15.7M — stop and report.**
- On every node — **effective** free memory ≥ 8 GiB (on a node with a capped co-tenant: raw `free -m` available ≥ 8 GiB + (cap − current)). `swapon --show` → no growth. Swap of every flare process stays **< 1 MiB**:

```sh
for p in $(pgrep -x flare); do echo "pid=$p"; grep '^VmSwap:' /proc/$p/status; done
```

- `/v1/models`: `flare.sampling_defaults` shows **temperature 1.0** (there is no T = 0 on this core) and the name `deepseek-v4.1-flash-1214`. One `POST /v1/chat/completions` and one `POST /tokenize`.

## Step 7 — Load test (32 slots)

1. 32 **distinct** long prompts (unique prefixes); count each with `POST /tokenize` (or `/v1/messages/count_tokens`). Size each request from the **measured** pool: **`per_req = floor(measured_pool × 0.79 / 32)`** → **≈ 393 000** at 15 927 808 (the promise is 393 216). Prompt + `max_tokens` together are the window.
2. Fire all 32 concurrently; while they run, read `/metrics`: `flare_kv_cache_usage_ratio` ≤ 0.80, `flare_swapped_requests` 0, `flare_admission_rejections_total` 0; record `flare_request_kv_tokens`.
3. TTFT and decode at C = 1 / 8 / 32 (same prompts). No ring numbers are published; the card's switch numbers are an upper reference only.
4. 30–60 min stress with 4–8 long prompts — the shape of the open issue #1134. If a rank faults: stop all ranks together, keep the logs.

## Step 8 — Stop / rollback

On `spark0`:

```sh
flare orbit stop hyperflare            # rank zero first, peers 30 s later
pkill -f 'socat TCP-LISTEN:8000'
```

Restart = full stop, then the same `orbit run` (the peers' caches stay). Full cleanup: `flare orbit rm hyperflare` (keeps the cached core), remove `~/.local/bin/flare` and the `flare-agent` user unit if asked to. `~/.cache/flare/cores` holds 481 GiB — delete only when told.

---

## What to send back

- `free -m` from Step 0 (all four) + the LXC/Docker cap lines + the effective MemAvailable you computed for `spark0`.
- `flare doctor` per node; `flare orbit status`; the `--dry-run` placement.
- `flare_total_kv_pages` × 128 and the other metrics — after boot and during the 32-request run; `VmSwap`.
- TTFT / decode at C = 1 / 8 / 32; the stress log; `free -m` + `swapon --show` after.
- Any refusal, warning or fatal line verbatim.

## Do not touch

- The co-tenant services on the nodes — no limit changes of your own, no restarts.
- The old model files, the other engine's files.
- No kernel, no driver, no UEFI writes in this runbook.
- No `--kv-cache-limit memory`; **do not reduce the free-memory reserve below 8 GiB** (no `-6G`, `-4G`; `-8G` or larger only).
- Do not edit anything inside `~/.cache/flare/cores`.

## Troubleshooting (short)

| Symptom | What it means |
|---|---|
| `free -m` on a node reads higher than the effective figure | its capped co-tenant holds less than its cap — subtract `cap − current` (Step 0) |
| `nvidia-smi` shows `memory.total [N/A]` | expected on DGX Spark unified memory |
| `/metrics` pool smaller than the target | Flare uses what memory allows and silently fewer pages — report the number, do not change flags |
| `temperature: 0` returns 200 and looks different | the core fixes temperature 1.0 and clamps silently; `flare_sampling_parameter_clamped_total` counts it |
| vision request rejected | the core allows 4 images / 4 096 visual tokens per request |
| a rank faults mid-run | no neighbour-failure recovery — stop all ranks together and restart; keep the logs (issue #1134) |
| `:8000` busy before socat | the old bridge/model is still running — stop it first |

More in [docs/WHY.md](docs/WHY.md).

## Sources and credits

All numbers come from NVIDIA's own docs and the model publisher's card — links, quotes and what each backs: [docs/SOURCES.md](docs/SOURCES.md).

- Engine: [NVIDIA/hyperflare-inference](https://github.com/NVIDIA/hyperflare-inference) v0.8.0 (Apache-2.0)
- Recipes: [local-inference-lab/hyperflare-blackwell-recipes](https://github.com/local-inference-lab/hyperflare-blackwell-recipes) (Apache-2.0)
- Core: [local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE](https://huggingface.co/local-inference-lab/DeepSeek-V4.1-Flash-1214-FLARE) rev `gb10` (MIT)
- Base model: [deepseek-ai/DeepSeek-V4.1-Flash-1214](https://huggingface.co/deepseek-ai/DeepSeek-V4.1-Flash-1214) (MIT)
- DGX Spark docs: [User Guide](https://docs.nvidia.com/dgx/dgx-spark/index.html) · [UEFI](https://docs.nvidia.com/dgx/dgx-spark/uefi-settings.html) · [Known issues](https://docs.nvidia.com/dgx/dgx-spark/known-issues.html) · [Clustering](https://docs.nvidia.com/dgx/dgx-spark/spark-clustering.html) · [Porting guide](https://docs.nvidia.com/dgx/dgx-spark-porting-guide/latest/optimization.html)
- Community tools reviewed (not used): [dgx-spark-memory-saver](https://github.com/christopherowen/dgx-spark-memory-saver) · [dgx-spark-fan-control](https://github.com/christopherowen/dgx-spark-fan-control)

## License

The text in this repository is free to reuse (MIT). NVIDIA Flare is Apache-2.0; the core and base model are MIT; third-party terms remain with their owners.
