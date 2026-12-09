# Apple Silicon (M6 / 16 GB UMA / GPTK 4) Before-vs-After Benchmark Report

- **Baselines**: `VIne@edd9b20` + `larp@254f144`
- **Protocol**: Interleaved A/B/A/B (2 baseline + 2 optimized rounds)

## 1. Frame Time & Sustained FPS (W1 & W2)

| Benchmark | Baseline FPS | Optimized FPS | Speedup | Baseline Median / P95 (ms) | Optimized Median / P95 (ms) | Notes |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| W1: TBDR 1080p Multi-Pass (Windowed) | 84.31 | 119.97 | **1.42x** | 11.69 / 12.47 | 8.35 / 8.66 |  |
| W1b: 1080p BeginRenderPass + 4x MSAA Resolve | N/A (E_NOTIMPL) | 120.00 | — | N/A | 8.38 / 9.13 |  |
| W2a: 1080p Upscale (OWN Sync vs MetalFX Async) | 119.98 | 119.97 | **1.00x** | 8.65 / 9.08 | 8.17 / 9.46 | metalfx_temporal |
| W2b: 1080p Upscale + 2x Frame Interp (Windowed) | 119.98 | 120.01 | **1.00x** | 8.65 / 9.08 | 8.21 / 9.34 | metalfx_temporal+frame_interp_2x |
| W2c: 1080p GPU Pipeline Throughput (Uncapped) | 199.84 | 303.54 | **1.52x** | 4.87 / 5.51 | 0.57 / 6.99 | metalfx_temporal+frame_interp_2x |

## 2. 16 GB UMA Residency & Allocation Churn (W3: `bench_m6_uma` + `footprint -p`)

| Metric | Baseline (`254f144`) | Optimized (`HEAD`) | Delta / Ratio |
| --- | ---: | ---: | ---: |
| Total Churn+Sweep Wall Time (ms) | 2364.70 | 2579.49 | 0.92x |
| `pieces` 64 MiB Pool Churn (ms) | 81.23 | 308.21 | 0.26x |
| `Shadow` Loose Window Copy (ms) | 12.11 | 38.64 | 0.31x |
| Barriers + 1080p Recording (ms) | 5.09 | 5.02 | 1.01x |

### `footprint -p <pid>` Residency Samples (MB)

| Phase | Baseline `phys_footprint` | Optimized `phys_footprint` | Reduction | Baseline `IOAccelerator` | Optimized `IOAccelerator` | Baseline `phys_peak` | Optimized `phys_peak` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `peak_before_evict` | 894.5 | 683.5 | **1.31x** | 512.0 | 263.0 | 895.5 | 1196.0 |
| `post_idle_reclaim` | 885.5 | 543.5 | **1.63x** | 509.0 | 128.9 | 895.5 | 1196.0 |
