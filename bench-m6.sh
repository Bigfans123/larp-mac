#!/bin/zsh
# Reproducible before-vs-after Apple M6 hardware benchmark runner (W1, W2, W3).
# Compares baseline commits:
#   - VIne: edd9b20
#   - larp: 254f144
# against optimized HEADs in $LARP_MAC_ROOT/repos/{VIne,larp}
# using interleaved A/B/A/B rounds + live `footprint -p <pid>` sampling.
#
# Outputs:
#   - $LARP_MAC_ROOT/bench-report.json
#   - $LARP_MAC_ROOT/bench-report.md
#   - (and if BENCH_TEAMWORK_REPORT is set, copies markdown report there)
set -euo pipefail

source "${0:A:h}/env.sh"

export PATH="$LARP_MAC_ROOT/toolchains/llvm-mingw/bin:$LARP_MAC_ROOT/toolchains/rustup/toolchains/1.98.1-aarch64-apple-darwin/bin:$PATH"
export CC_x86_64_pc_windows_gnullvm=$LARP_MAC_ROOT/toolchains/gnullvm-cc.sh
export CXX_x86_64_pc_windows_gnullvm=$LARP_MAC_ROOT/toolchains/gnullvm-cxx.sh
export AR_x86_64_pc_windows_gnullvm=$LARP_MAC_ROOT/toolchains/llvm-mingw/bin/x86_64-w64-mingw32-ar
export CARGO_TARGET_X86_64_PC_WINDOWS_GNULLVM_LINKER=$LARP_MAC_ROOT/toolchains/gnullvm-cc.sh
export LLVM_PREFIX=$LARP_MAC_ROOT/toolchains/llvm-mingw
export MINGW_PREFIX=$LARP_MAC_ROOT/toolchains/llvm-mingw
export LLD_PREFIX=$LARP_MAC_ROOT/toolchains/llvm-mingw

VINE_REPO="$LARP_MAC_ROOT/repos/VIne"
LARP_REPO="$LARP_MAC_ROOT/repos/larp"
WINE="$VINE_REPO/target/wine-cx/bin/wine"
export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache"
export WINEPREFIX="${WINEPREFIX:-$LARP_MAC_ROOT/runtime/wineprefix-larp}"
export WINEDLLOVERRIDES="d3d12,dxgi=n;d3d12core=b;nvapi64=;nvapi=;d3d12sdklayers="
export WINEMSYNC=1
export WINEDEBUG=-all

BASE_ROOT="$LARP_MAC_ROOT/tmp/bench-baseline"
BASE_VINE_WT="$BASE_ROOT/VIne"
BASE_LARP_WT="$BASE_ROOT/larp"
BASE_VINE_BIN="$BASE_ROOT/vine-bin"
BASE_LARP_BIN="$BASE_ROOT/larp-bin"

OPT_OVERLAY="$LARP_MAC_ROOT/runtime/metal-overlay"
OPT_TESTBIN="$LARP_MAC_ROOT/runtime/test-bin"

# setup-sources.sh tags the baseline; the hashes are the original development commits.
VINE_BASE_COMMIT="$(git -C "$VINE_REPO" rev-parse --short bench-baseline 2>/dev/null || print edd9b20)"
LARP_BASE_COMMIT="$(git -C "$LARP_REPO" rev-parse --short bench-baseline 2>/dev/null || print 254f144)"
ROUNDS="${BENCH_ROUNDS:-2}"

mkdir -p "$BASE_ROOT" "$BASE_VINE_BIN/x86_64-windows" "$BASE_VINE_BIN/x86_64-unix" "$BASE_LARP_BIN"

print "=== [1/4] Preparing baseline git worktrees ($VINE_BASE_COMMIT, $LARP_BASE_COMMIT) ==="
ensure_worktree() {
  local repo="$1" wt="$2" commit="$3"
  if [[ -d "$wt/.git" || -f "$wt/.git" ]]; then
    local cur
    cur="$(git -C "$wt" rev-parse --short HEAD 2>/dev/null || true)"
    if [[ "$cur" != "$commit"* ]]; then
      git -C "$repo" worktree remove --force "$wt" 2>/dev/null || rm -rf "$wt"
      git -C "$repo" worktree add --detach "$wt" "$commit"
    fi
  else
    rm -rf "$wt"
    git -C "$repo" worktree add --detach "$wt" "$commit"
  fi
}

ensure_worktree "$VINE_REPO" "$BASE_VINE_WT" "$VINE_BASE_COMMIT"
ensure_worktree "$LARP_REPO" "$BASE_LARP_WT" "$LARP_BASE_COMMIT"

# Overlay ONLY benchmark test sources into baseline worktrees without touching product code.
cp "$VINE_REPO/crates/victory-d3d12/tests/bench_m6.rs" "$BASE_VINE_WT/crates/victory-d3d12/tests/bench_m6.rs"
mkdir -p "$BASE_LARP_WT/crates/larp-gpu/tests"
cp "$LARP_REPO/crates/larp-gpu/tests/bench_m6_uma.rs" "$BASE_LARP_WT/crates/larp-gpu/tests/bench_m6_uma.rs"

print "=== [2/4] Building baseline artifacts ==="
(
  cd "$BASE_VINE_WT"
  unset RUSTFLAGS || true
  cargo build --release -p victory-d3d12 -p victory-dxgi --target x86_64-pc-windows-gnullvm
  cargo build --release -p victoryfx --target x86_64-pc-windows-gnullvm
  cargo build --release -p victoryfx-unix --target x86_64-apple-darwin
  cargo test -p victory-d3d12 --test bench_m6 --target x86_64-pc-windows-gnullvm --no-run

  cp target/x86_64-pc-windows-gnullvm/release/victory_d3d12.dll "$BASE_VINE_BIN/d3d12.dll"
  cp target/x86_64-pc-windows-gnullvm/release/victory_dxgi.dll "$BASE_VINE_BIN/dxgi.dll"
  cp target/x86_64-pc-windows-gnullvm/release/victoryfx.dll "$BASE_VINE_BIN/x86_64-windows/victoryfx.dll"
  printf 'Wine builtin DLL\0' | dd of="$BASE_VINE_BIN/x86_64-windows/victoryfx.dll" bs=1 seek=64 conv=notrunc 2>/dev/null
  cp "$BASE_VINE_BIN/x86_64-windows/victoryfx.dll" "$BASE_VINE_BIN/victoryfx.dll"
  cp target/x86_64-apple-darwin/release/libvictoryfx_unix.dylib "$BASE_VINE_BIN/x86_64-unix/victoryfx.so"
  cp "$BASE_VINE_BIN/x86_64-unix/victoryfx.so" "$BASE_VINE_BIN/victoryfx.so"
  for f in libunwind.dll libc++.dll; do
    cp "$LLVM_MINGW_HOME/x86_64-w64-mingw32/bin/$f" "$BASE_VINE_BIN/$f"
  done
  local exe
  exe="$(ls -t target/x86_64-pc-windows-gnullvm/debug/deps/bench_m6-*.exe | head -1)"
  cp "$exe" "$BASE_VINE_BIN/bench_m6.exe"
)

(
  cd "$BASE_LARP_WT"
  export RUSTFLAGS="-C link-arg=-luuid"
  cargo test -p larp-gpu --test bench_m6_uma --target x86_64-pc-windows-gnullvm --no-run
  cp "$BASE_VINE_BIN/d3d12.dll" "$BASE_LARP_BIN/d3d12.dll"
  cp "$BASE_VINE_BIN/dxgi.dll" "$BASE_LARP_BIN/dxgi.dll"
  cp "$BASE_VINE_BIN/libc++.dll" "$BASE_LARP_BIN/libc++.dll"
  cp "$BASE_VINE_BIN/libunwind.dll" "$BASE_LARP_BIN/libunwind.dll"
  local exe
  exe="$(ls -t target/x86_64-pc-windows-gnullvm/debug/deps/bench_m6_uma-*.exe | head -1)"
  cp "$exe" "$BASE_LARP_BIN/bench_m6_uma.exe"
)

print "=== [3/4] Building & staging optimized HEAD artifacts ==="
(
  cd "$VINE_REPO"
  unset RUSTFLAGS || true
  cargo build --release -p victory-d3d12 -p victory-dxgi --target x86_64-pc-windows-gnullvm
  sh tools/macos/build-victoryfx.sh "$VINE_REPO/target/victoryfx"
  cargo test -p victory-d3d12 --test bench_m6 --target x86_64-pc-windows-gnullvm --no-run

  mkdir -p "$OPT_OVERLAY/x86_64-windows" "$OPT_OVERLAY/x86_64-unix" "$OPT_TESTBIN"
  cp target/x86_64-pc-windows-gnullvm/release/victory_d3d12.dll "$OPT_OVERLAY/d3d12.dll"
  cp target/x86_64-pc-windows-gnullvm/release/victory_dxgi.dll "$OPT_OVERLAY/dxgi.dll"
  cp target/victoryfx/x86_64-windows/victoryfx.dll "$OPT_OVERLAY/x86_64-windows/victoryfx.dll"
  cp target/victoryfx/x86_64-unix/victoryfx.so "$OPT_OVERLAY/x86_64-unix/victoryfx.so"
  cp target/victoryfx/x86_64-windows/victoryfx.dll "$OPT_OVERLAY/victoryfx.dll"
  cp target/victoryfx/x86_64-unix/victoryfx.so "$OPT_OVERLAY/victoryfx.so"
  for f in libunwind.dll libc++.dll; do
    cp "$LLVM_MINGW_HOME/x86_64-w64-mingw32/bin/$f" "$OPT_OVERLAY/$f"
    cp "$OPT_OVERLAY/$f" "$OPT_TESTBIN/$f"
  done
  cp "$OPT_OVERLAY/d3d12.dll" "$OPT_TESTBIN/d3d12.dll"
  cp "$OPT_OVERLAY/dxgi.dll" "$OPT_TESTBIN/dxgi.dll"
  local exe
  exe="$(ls -t target/x86_64-pc-windows-gnullvm/debug/deps/bench_m6-*.exe | head -1)"
  cp "$exe" "$OPT_TESTBIN/bench_m6.exe"
)

(
  cd "$LARP_REPO"
  export RUSTFLAGS="-C link-arg=-luuid"
  cargo test -p larp-gpu --test bench_m6_uma --target x86_64-pc-windows-gnullvm --no-run
  local exe
  exe="$(ls -t target/x86_64-pc-windows-gnullvm/debug/deps/bench_m6_uma-*.exe | head -1)"
  cp "$exe" "$OPT_TESTBIN/bench_m6_uma.exe"
)

LOG_DIR="$LARP_MAC_ROOT/tmp/bench-logs"
rm -rf "$LOG_DIR"
mkdir -p "$LOG_DIR"

mb_conv() {
  awk '{
    v = $1; u = $2;
    if (u == "GB") v *= 1024;
    else if (u == "KB") v /= 1024;
    else if (u == "B") v /= 1048576;
    printf "%.2f", v
  }'
}

run_w1_w2() {
  local mode="$1" round="$2" bin_dir="$3" dll_path="$4" out_log="$5"
  (
    cd "$bin_dir"
    export WINEDLLPATH="$dll_path"
    export VICTORY_HOST=metal
    export VICTORY_D3D12_WRITABLE_ALIAS=1
    export VICTORY_D3D12_COPY_ENCODERS=merge
    export BENCH_M6_WARMUP="${BENCH_M6_WARMUP:-60}"
    export BENCH_M6_FRAMES="${BENCH_M6_FRAMES:-300}"
    export BENCH_M6_DRAWS="${BENCH_M6_DRAWS:-3000}"
    export BENCH_M6_W2_DRAWS="${BENCH_M6_W2_DRAWS:-1200}"
    if [[ "$mode" == "optimized" ]]; then
      export VICTORY_D3D12_BUFFER_POOL=1
      export VICTORY_D3D12_ENCODER_ORDER=d3d12
      export VICTORY_D3D12_DISPATCH_BARRIERS=d3d12
      export VICTORY_D3D12_INDIRECT_ENCODERS=0
      export VICTORY_D3D12_LEAN=2
      export VICTORY_D3D12_GPU_DEBUG=0
      unset BENCH_M6_BASELINE || true
    else
      export VICTORY_D3D12_BUFFER_POOL=0
      export VICTORY_D3D12_ENCODER_ORDER=chain
      export VICTORY_D3D12_DISPATCH_BARRIERS=all
      export VICTORY_D3D12_INDIRECT_ENCODERS=0
      export VICTORY_D3D12_LEAN=0
      export VICTORY_D3D12_GPU_DEBUG=0
      export BENCH_M6_BASELINE=1
    fi
    print ">> [$mode round $round] Running W1 & W2 (bench_m6.exe)..."
    "$WINE" ./bench_m6.exe --ignored --nocapture --test-threads=1 > "$out_log" 2>&1
  )
}

run_w3_with_footprint() {
  local mode="$1" round="$2" bin_dir="$3" dll_path="$4" out_log="$5" fp_tsv="$6"
  local fp_dir="$LOG_DIR/fp-${mode}-${round}"
  rm -rf "$fp_dir"
  mkdir -p "$fp_dir"
  printf 'phase\tlabel\tioaccel_mb\tunmapped_gfx_mb\tphys_footprint_mb\tphys_peak_mb\n' > "$fp_tsv"

  (
    cd "$bin_dir"
    export WINEDLLPATH="$dll_path"
    export VICTORY_HOST=metal
    export VICTORY_D3D12_WRITABLE_ALIAS=1
    export VICTORY_D3D12_COPY_ENCODERS=merge
    export BENCH_FOOTPRINT_DIR="Z:${fp_dir//\//\\}"
    export BENCH_M6_W3_ROUNDS="${BENCH_M6_W3_ROUNDS:-12}"
    export BENCH_M6_W3_LOOSE="${BENCH_M6_W3_LOOSE:-64}"
    export BENCH_M6_W3_TEXTURES="${BENCH_M6_W3_TEXTURES:-8}"
    if [[ "$mode" == "optimized" ]]; then
      export VICTORY_D3D12_BUFFER_POOL=1
      export VICTORY_D3D12_ENCODER_ORDER=d3d12
      export VICTORY_D3D12_DISPATCH_BARRIERS=d3d12
      export VICTORY_D3D12_INDIRECT_ENCODERS=0
      export VICTORY_D3D12_LEAN=2
      export VICTORY_D3D12_GPU_DEBUG=0
    else
      export VICTORY_D3D12_BUFFER_POOL=0
      export VICTORY_D3D12_ENCODER_ORDER=chain
      export VICTORY_D3D12_DISPATCH_BARRIERS=all
      export VICTORY_D3D12_INDIRECT_ENCODERS=0
      export VICTORY_D3D12_LEAN=0
      export VICTORY_D3D12_GPU_DEBUG=0
    fi
    "$WINE" ./bench_m6_uma.exe --ignored --nocapture --test-threads=1 > "$out_log" 2>&1
  ) &
  local run_pid=$!

  print ">> [$mode round $round] Running W3 + footprint probe..."
  local n=1
  while kill -0 "$run_pid" 2>/dev/null; do
    if [[ -f "$fp_dir/phase-$n" ]]; then
      local target_pid
      target_pid="$(pgrep -f 'bench_m6_uma' | tail -1 || true)"
      if [[ -n "$target_pid" ]]; then
        local fp_out ioaccel unmapped phys peak lbl
        fp_out="$(footprint -p "$target_pid" 2>/dev/null || true)"
        ioaccel="$(printf '%s\n' "$fp_out" | grep -E '  IOAccelerator \(graphics\)$' | head -1 | awk '{print $1, $2}' | mb_conv)"
        unmapped="$(printf '%s\n' "$fp_out" | grep -E '  Owned physical footprint \(unmapped\) \(graphics\)$' | head -1 | awk '{print $1, $2}' | mb_conv)"
        phys="$(printf '%s\n' "$fp_out" | awk '/phys_footprint:/ {print $2, $3}' | head -1 | mb_conv)"
        peak="$(printf '%s\n' "$fp_out" | awk '/phys_footprint_peak:/ {print $2, $3}' | head -1 | mb_conv)"
        lbl="$(cat "$fp_dir/phase-$n")"
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$n" "$lbl" "${ioaccel:-0}" "${unmapped:-0}" "${phys:-0}" "${peak:-0}" >> "$fp_tsv"
      fi
      touch "$fp_dir/ack-$n"
      n=$((n + 1))
    fi
    sleep 0.1
  done
  wait "$run_pid"
}

print "=== [4/4] Running interleaved A/B/A/B benchmark rounds (rounds=$ROUNDS) ==="
for r in $(seq 1 "$ROUNDS"); do
  run_w1_w2 "baseline" "$r" "$BASE_VINE_BIN" "$BASE_VINE_BIN" "$LOG_DIR/w12_baseline_r${r}.log"
  run_w1_w2 "optimized" "$r" "$OPT_TESTBIN" "$OPT_OVERLAY" "$LOG_DIR/w12_optimized_r${r}.log"
  run_w3_with_footprint "baseline" "$r" "$BASE_LARP_BIN" "$BASE_VINE_BIN" "$LOG_DIR/w3_baseline_r${r}.log" "$LOG_DIR/w3_baseline_r${r}.tsv"
  run_w3_with_footprint "optimized" "$r" "$OPT_TESTBIN" "$OPT_OVERLAY" "$LOG_DIR/w3_optimized_r${r}.log" "$LOG_DIR/w3_optimized_r${r}.tsv"
done

python3 - "$LOG_DIR" "$ROUNDS" "$LARP_MAC_ROOT/bench-report.json" "$LARP_MAC_ROOT/bench-report.md" "${BENCH_TEAMWORK_REPORT:-}" <<'PYEOF'
import json, glob, os, sys, statistics

log_dir, rounds_s, json_out, md_out, tw_out = sys.argv[1:6]
rounds = int(rounds_s)

def load_bench(mode):
    by_name = {}
    for pat in [f"w12_{mode}_r*.log", f"w3_{mode}_r*.log"]:
        for path in sorted(glob.glob(os.path.join(log_dir, pat))):
            with open(path) as f:
                for line in f:
                    if line.startswith("BENCH_JSON:"):
                        obj = json.loads(line[len("BENCH_JSON:"):].strip())
                        by_name.setdefault(obj["name"], []).append(obj)
    return by_name

def load_fp(mode):
    phases = {}
    for path in sorted(glob.glob(os.path.join(log_dir, f"w3_{mode}_r*.tsv"))):
        with open(path) as f:
            hdr = f.readline().strip().split("\t")
            for line in f:
                cols = line.strip().split("\t")
                if len(cols) == len(hdr):
                    row = dict(zip(hdr, cols))
                    lbl = row["label"]
                    phases.setdefault(lbl, []).append({
                        "ioaccel_mb": float(row["ioaccel_mb"] or 0),
                        "unmapped_gfx_mb": float(row["unmapped_gfx_mb"] or 0),
                        "phys_footprint_mb": float(row["phys_footprint_mb"] or 0),
                        "phys_peak_mb": float(row["phys_peak_mb"] or 0),
                    })
    return phases

def avg_dict(rows, keys):
    if not rows:
        return None
    out = {"samples": len(rows)}
    for k in keys:
        vals = [float(r[k]) for r in rows if k in r]
        if vals:
            out[k] = round(statistics.mean(vals), 3)
    for k in ("backend", "draws_per_frame", "rounds", "loose_windows", "textures_1080p", "msaa"):
        if k in rows[0]:
            out[k] = rows[0][k]
    return out

base_b = load_bench("baseline")
opt_b = load_bench("optimized")
base_fp = load_fp("baseline")
opt_fp = load_fp("optimized")

perf_keys = ["fps", "mean_ms", "median_ms", "p95_ms", "p99_ms", "total_ms",
             "pieces_churn_ms", "shadow_loose_ms", "barriers_copy_ms", "evict_sweep_ms"]

summary = {
    "baseline_commits": {"VIne": "edd9b20", "larp": "254f144"},
    "rounds": rounds,
    "baseline": {k: avg_dict(v, perf_keys) for k, v in base_b.items()},
    "optimized": {k: avg_dict(v, perf_keys) for k, v in opt_b.items()},
    "footprint_mb": {
        "baseline": {k: avg_dict(v, ["ioaccel_mb", "unmapped_gfx_mb", "phys_footprint_mb", "phys_peak_mb"]) for k, v in base_fp.items()},
        "optimized": {k: avg_dict(v, ["ioaccel_mb", "unmapped_gfx_mb", "phys_footprint_mb", "phys_peak_mb"]) for k, v in opt_fp.items()},
    },
}

with open(json_out, "w") as f:
    json.dump(summary, f, indent=2)

def fmt_pair(b, o):
    if not b or not o:
        return "N/A"
    return f"{b:.2f} -> {o:.2f}"

lines = [
    "# Apple Silicon (M6 / 16 GB UMA / GPTK 4) Before-vs-After Benchmark Report",
    "",
    f"- **Baselines**: `VIne@edd9b20` + `larp@254f144`",
    f"- **Protocol**: Interleaved A/B/A/B ({rounds} baseline + {rounds} optimized rounds)",
    "",
    "## 1. Frame Time & Sustained FPS (W1 & W2)",
    "",
    "| Benchmark | Baseline FPS | Optimized FPS | Speedup | Baseline Median / P95 (ms) | Optimized Median / P95 (ms) | Notes |",
    "| --- | ---: | ---: | ---: | ---: | ---: | --- |",
]

pairs = [
    ("W1: TBDR 1080p Multi-Pass (Windowed)", "w1_tbdr_1080p_multipass", "w1_tbdr_1080p_multipass"),
    ("W1b: 1080p BeginRenderPass + 4x MSAA Resolve", None, "w1_tbdr_renderpass_msaa_1080p"),
    ("W2a: 1080p Upscale (OWN Sync vs MetalFX Async)", "w2_1080p_upscale_baseline_own", "w2_1080p_upscale_only_opt"),
    ("W2b: 1080p Upscale + 2x Frame Interp (Windowed)", "w2_1080p_upscale_baseline_own", "w2_1080p_upscale_plus_fg_opt"),
    ("W2c: 1080p GPU Pipeline Throughput (Uncapped)", "w2_1080p_gpu_throughput_baseline", "w2_1080p_gpu_throughput_opt"),
]

for title, bk, ok in pairs:
    b = summary["baseline"].get(bk) if bk else None
    o = summary["optimized"].get(ok) if ok else None
    if b and o:
        sp = o["fps"] / max(b["fps"], 1e-6)
        lines.append(
            f"| {title} | {b['fps']:.2f} | {o['fps']:.2f} | **{sp:.2f}x** | "
            f"{b['median_ms']:.2f} / {b['p95_ms']:.2f} | {o['median_ms']:.2f} / {o['p95_ms']:.2f} | "
            f"{o.get('backend', '')} |"
        )
    elif o:
        lines.append(
            f"| {title} | N/A (E_NOTIMPL) | {o['fps']:.2f} | — | N/A | "
            f"{o['median_ms']:.2f} / {o['p95_ms']:.2f} | {o.get('backend', '')} |"
        )

w3b = summary["baseline"].get("w3_uma_residency_and_churn")
w3o = summary["optimized"].get("w3_uma_residency_and_churn")
lines += [
    "",
    "## 2. 16 GB UMA Residency & Allocation Churn (W3: `bench_m6_uma` + `footprint -p`)",
    "",
]
if w3b and w3o:
    lines += [
        "| Metric | Baseline (`254f144`) | Optimized (`HEAD`) | Delta / Ratio |",
        "| --- | ---: | ---: | ---: |",
        f"| Total Churn+Sweep Wall Time (ms) | {w3b['total_ms']:.2f} | {w3o['total_ms']:.2f} | {w3b['total_ms']/max(w3o['total_ms'],1e-6):.2f}x |",
        f"| `pieces` 64 MiB Pool Churn (ms) | {w3b['pieces_churn_ms']:.2f} | {w3o['pieces_churn_ms']:.2f} | {w3b['pieces_churn_ms']/max(w3o['pieces_churn_ms'],1e-6):.2f}x |",
        f"| `Shadow` Loose Window Copy (ms) | {w3b['shadow_loose_ms']:.2f} | {w3o['shadow_loose_ms']:.2f} | {w3b['shadow_loose_ms']/max(w3o['shadow_loose_ms'],1e-6):.2f}x |",
        f"| Barriers + 1080p Recording (ms) | {w3b['barriers_copy_ms']:.2f} | {w3o['barriers_copy_ms']:.2f} | {w3b['barriers_copy_ms']/max(w3o['barriers_copy_ms'],1e-6):.2f}x |",
    ]

lines += [
    "",
    "### `footprint -p <pid>` Residency Samples (MB)",
    "",
    "| Phase | Baseline `phys_footprint` | Optimized `phys_footprint` | Reduction | Baseline `IOAccelerator` | Optimized `IOAccelerator` | Baseline `phys_peak` | Optimized `phys_peak` |",
    "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
]
for phase in ("peak_before_evict", "post_idle_reclaim"):
    bf = summary["footprint_mb"]["baseline"].get(phase)
    of = summary["footprint_mb"]["optimized"].get(phase)
    if bf and of:
        red = bf["phys_footprint_mb"] / max(of["phys_footprint_mb"], 1e-6)
        lines.append(
            f"| `{phase}` | {bf['phys_footprint_mb']:.1f} | {of['phys_footprint_mb']:.1f} | **{red:.2f}x** | "
            f"{bf['ioaccel_mb']:.1f} | {of['ioaccel_mb']:.1f} | {bf['phys_peak_mb']:.1f} | {of['phys_peak_mb']:.1f} |"
        )

md_text = "\n".join(lines) + "\n"
with open(md_out, "w") as f:
    f.write(md_text)
if tw_out:
    os.makedirs(os.path.dirname(tw_out), exist_ok=True)
    with open(tw_out, "w") as f:
        f.write(md_text)
print(md_text)
PYEOF
