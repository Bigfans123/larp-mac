# Changes ported from upstream larp and VODKA

## Upstream larp

Patches `0007`, `0008`, `0009` and `0011` in [`patches/larp`](../patches/larp) carry changes that
[larpcity/larp](https://github.com/larpcity/larp) made after v1.2.3. They were cherry-picked as
batches, so the patches bear this project's name as committer. **The work is that of the authors below**,
licensed GPL-3.0-or-later like the rest of larp. Some were adapted where they met the Apple Silicon changes.

This list is compiled from the numbers and commits named in the development notes. It may miss an
item ported without a number; upstream's history is the authority.

| PR / issue | Upstream commit | Author | Change |
|---|---|---|---|
| [#709](https://github.com/larpcity/larp/pull/709) | [`7c24b49`](https://github.com/larpcity/larp/commit/7c24b49b3ecb252393a9cce9dc21b18e5b36b869) | deebsy | fix(hooks): wrap the range allocator's slot ensure in its own lock |
| [#1065](https://github.com/larpcity/larp/pull/1065) | [`3bf768c`](https://github.com/larpcity/larp/commit/3bf768cff7863fce2478b0738a767fedb1b6cef0) | biega-dev | gpu: limit root constant updates to the changed word range |
| [#1066](https://github.com/larpcity/larp/pull/1066) | [`1045aa3`](https://github.com/larpcity/larp/commit/1045aa352d21f660323e81fdf12e8192e585085b) | biega-dev | gpu: skip overlap sorting for ordered disjoint copy batches |
| [#1073](https://github.com/larpcity/larp/pull/1073) | [`ea831c5`](https://github.com/larpcity/larp/commit/ea831c5492974ef0b4a13cde414c85cde4308e83) | biega-dev | gpu: stream preordered copy runs without building an index vector |
| [#1161](https://github.com/larpcity/larp/pull/1161) | [`0402057`](https://github.com/larpcity/larp/commit/040205745bba4723a74d7e0bb5143d279289551b) | Logan | perf(gpu): signal copy fence immediately after submission uploads to overlap with prep |
| [#1230](https://github.com/larpcity/larp/pull/1230) | [`d964563`](https://github.com/larpcity/larp/commit/d964563723d1cf918d080f8afd31179817e9037c) | Logan | perf(gpu): skip submitting untouched empty command lists to ExecuteCommandLists |
| [#1448](https://github.com/larpcity/larp/pull/1448) | [`5807999`](https://github.com/larpcity/larp/commit/5807999432e8636aa619180ee2defe1999cb8c0e) | ExzoTikStyle | perf(present): fast-path execute_own and skip redundant backbuffer barrier |
| [#1477](https://github.com/larpcity/larp/pull/1477) | [`81f6c0e`](https://github.com/larpcity/larp/commit/81f6c0ec4b54f03be6aede434bf9091d1eb9a1b8) | eyyun | perf(gpu/indirect): eliminate per-thread global atomics and CAS retry loop in argument clamp shader |
| [#1526](https://github.com/larpcity/larp/pull/1526) | [`9a11900`](https://github.com/larpcity/larp/commit/9a1190075625b60dc6505f54d2a26aec015ff590) | eyyun | perf(gpu/regions): lock-free seqlock fast paths for owned, execute-read, and graphics-heap queries |
| [#1537](https://github.com/larpcity/larp/pull/1537) | [`e81f3a0`](https://github.com/larpcity/larp/commit/e81f3a05c64241e657baa64b210785cd05c05a86) | eyyun | perf(gpu/bufobj): lock-free per-heap bounds fast path, read-before-write releases, and zero-Arc in_one |
| [#1557](https://github.com/larpcity/larp/pull/1557) | [`54bf91a`](https://github.com/larpcity/larp/commit/54bf91a70f6b550ae905125411ee8e2e38b347ef) | Logan | perf(gpu): deduplicate redundant fixed-function state calls and avoid depth-bounds QI |
| [#1566](https://github.com/larpcity/larp/pull/1566) | [`0db921c`](https://github.com/larpcity/larp/commit/0db921c3d2290d9bf2271f219830b8dc6775780f) | eyyun | perf(gpu/finals): per-class live seqlock bounds, zero-alloc probes, and in-place interval merge |
| [#1602](https://github.com/larpcity/larp/pull/1602) | [`73c684b`](https://github.com/larpcity/larp/commit/73c684b9d2a597eec34c5e2d924da863d6f5fdfc) | eyyun | perf(gpu/heapfeed): coalesce contiguous copy-queue regions, stack-first outside(), and lock-free metadata |
| [#1716](https://github.com/larpcity/larp/pull/1716) | [`bc0ba8d`](https://github.com/larpcity/larp/commit/bc0ba8de6e0ee5f3995b715de5ebd3d7afca0a3b) | Antoan Peychev | perf(formats/texture): macro-tile cache-line coalesced detile/tile and static swizzle LUTs |
| [#1717](https://github.com/larpcity/larp/pull/1717) | [`45ea36c`](https://github.com/larpcity/larp/commit/45ea36cae6de9f1a48c7ef7fcd24aec7562e458e) | Thiago Diogo | perf(gpu): place small GPU-owned host copies in shared heaps |
| [#1774](https://github.com/larpcity/larp/pull/1774) | [`590f3e7`](https://github.com/larpcity/larp/commit/590f3e7db5360b96c8e0d07f8f6d08cd9ea3c698) | Antoan Peychev | fix(gpu/readbacks): fix seqlock ordering and stale-hash race in closing()/check() |
| [#1824](https://github.com/larpcity/larp/pull/1824) | [`63b25ff`](https://github.com/larpcity/larp/commit/63b25ff0ec0616cafb2a035b26405562a6c1ed4f) | ExzoTikStyle | perf(dsp): 1024-pt safe scalar real-FFT convolution in chad.dll |
| [#1825](https://github.com/larpcity/larp/pull/1825) | [`d165fd6`](https://github.com/larpcity/larp/commit/d165fd67c6bd3c5afce75e59f1d4b63d87fe5c92) | ExzoTikStyle | fix(larp-gpu): fix ResourceDesc1 64-byte ABI and allocation_info2 stride |
| [#1926](https://github.com/larpcity/larp/pull/1926) | [`b217c7e`](https://github.com/larpcity/larp/commit/b217c7ea49904c8276462744cac09a6ebeb40ef4) | Thiago Diogo | perf(gpu): look up a mapped view's aliases in one pass |
| [#1937](https://github.com/larpcity/larp/pull/1937) | [`58a733c`](https://github.com/larpcity/larp/commit/58a733cbf70fd91081d3b5f7a0b47bc103972aff) | deebsy | feat(hle): hold the world LOD scale at what lod_scale asks |
| [#1997](https://github.com/larpcity/larp/pull/1997) | [`111bb0d`](https://github.com/larpcity/larp/commit/111bb0dabfef52382c46c88ff49e782915844718) | Mert Bak | perf(gpu/pipeline): zero-copy catalog parsing and shared GraphicsState with cached describe() |
| [#2007](https://github.com/larpcity/larp/pull/2007) | [`ecbd66e`](https://github.com/larpcity/larp/commit/ecbd66eb0b5a7c6684629f2d8950623823d8e61c) | Dr.Jumbled | perf(gpu/pipeline): warm manifest, seeded catalog index, cached root signatures, and worker boosts |
| [#2013](https://github.com/larpcity/larp/pull/2013) | [`5eb9796`](https://github.com/larpcity/larp/commit/5eb9796ab66e2b3ec6083ef23da3a6822d45df5b) | Pavan Rikhi | fix(gpu): keep debug frame telemetry from initializing D3D12 |
| [#2023](https://github.com/larpcity/larp/pull/2023) | [`355755b`](https://github.com/larpcity/larp/commit/355755b715e8dbbc3d5e6b3d678a7cc78b3b6ea2) | DanteP | feat(audio): add CPU reverb bypass |
| [#2036](https://github.com/larpcity/larp/pull/2036) | [`01fc661`](https://github.com/larpcity/larp/commit/01fc6614075e13bcb012d3e4d5e573a657b0a3af) | Antoan Peychev | fix(hle/apu): skip Opus decode on empty drain/FLUSH in DECODE_CONVERT_OPUS |
| [#2039](https://github.com/larpcity/larp/pull/2039) | [`3990964`](https://github.com/larpcity/larp/commit/399096496474f22781c0774729ada2a82031f922) | BeegSchmooze | fix(host): the logged fps line is of every second since the last, not the last one alone |
| [#2074](https://github.com/larpcity/larp/pull/2074) | [`1ca23ee`](https://github.com/larpcity/larp/commit/1ca23ee5aaa29e4457ab4833126a3a1ee4b8b8f7) | DanteP | Keep quad pipeline keys separate after an interrupted append (supersedes #575) |
| [#2100](https://github.com/larpcity/larp/pull/2100) | [`feb3edc`](https://github.com/larpcity/larp/commit/feb3edc1ba597e7a7732befa144f31868cd24262) | Dr.Jumbled | perf(app): use mimalloc global allocator composed with diagnostics Counting |
| [#2151](https://github.com/larpcity/larp/pull/2151) | [`56e9807`](https://github.com/larpcity/larp/commit/56e98078542361fdad6ad720027d1f2ce35d0be1) | vanya890 | perf(input): avoid temporary vectors when polling keyboard |
| [#2152](https://github.com/larpcity/larp/pull/2152) | [`ba76d6f`](https://github.com/larpcity/larp/commit/ba76d6f5834b5d01223cb3c6229a29cc643077a3) | vanya890 | perf(input): reuse PlayStation pad state buffer |
| [#2158](https://github.com/larpcity/larp/pull/2158) | [`09f9439`](https://github.com/larpcity/larp/commit/09f9439590009464a3c537d03f5f523364d00abb) | vanya890 | perf(gpu): retain command allocator list capacity |
| [#2159](https://github.com/larpcity/larp/pull/2159) | [`13e71fe`](https://github.com/larpcity/larp/commit/13e71fe84009bd3fe9a8832f9b9776dd4b3195c4) | vanya890 | perf(gpu): retain closed query vector capacity |
| [#2161](https://github.com/larpcity/larp/pull/2161) | [`29ca96b`](https://github.com/larpcity/larp/commit/29ca96b06a568d3c6504ad3fedaea9e4fdb925b9) | turnip | fix(pipeline): retry with fresh name on stale .tmp cache file |
| [#2166](https://github.com/larpcity/larp/pull/2166) | [`d4e012a`](https://github.com/larpcity/larp/commit/d4e012ab58a32daa0affcc1708e2ba9441d6ddbd) | vanya890 | perf(gpu): reuse HUD scissor buffer |
| [#2167](https://github.com/larpcity/larp/pull/2167) | [`d30dae3`](https://github.com/larpcity/larp/commit/d30dae38b128e4db6eca88af7ffeb300f1513630) | vanya890 | perf(gpu/rt): scan instance tables with sorted cursor |
| [#2197](https://github.com/larpcity/larp/pull/2197) | [`555f453`](https://github.com/larpcity/larp/commit/555f453167d550a2a0eeac8b683fda6920b2c91f) | vanya890 | fix(gpu): saturate sparse buffer range arithmetic |
| [#2215](https://github.com/larpcity/larp/pull/2215) | [`1a28577`](https://github.com/larpcity/larp/commit/1a285779067b182b4b155840e0353e1409c2f390) | Mert Bak | fix(gpu/fence): block on ID3D12Fence::SetEventOnCompletion(NULL) |
| [#2217](https://github.com/larpcity/larp/pull/2217) | [`0d5e92c`](https://github.com/larpcity/larp/commit/0d5e92c06a7fc1be570585f40814d51d4bb549f2) | Mert Bak | fix(hle/xasync): track per-queue work and honor XTaskQueueTerminate wait |
| [#2219](https://github.com/larpcity/larp/pull/2219) | [`1cfbb4d`](https://github.com/larpcity/larp/commit/1cfbb4d7e598a9d048fa44682ae316611537e0ee) | turnip | fix(pipeline): treat concurrent publisher's cache file as a hit |
| [#2226](https://github.com/larpcity/larp/pull/2226) | [`3e6c00c`](https://github.com/larpcity/larp/commit/3e6c00c0ac806d8a910014dff6cb6ad297faf969) | vanya890 | perf(gpu): deduplicate copyback sources without scratch Vec |
| [#2231](https://github.com/larpcity/larp/pull/2231) | [`21c1c03`](https://github.com/larpcity/larp/commit/21c1c03eba13fa2514150ebb7df4517da8ee613c) | Mert Bak | fix(hle/dstorage): notify mips::landed(false) when dropping unrun mip reads |
| [#2248](https://github.com/larpcity/larp/pull/2248) | [`371c2af`](https://github.com/larpcity/larp/commit/371c2afc494554425a1ffbfdae38da6c24828836) | vanya890 | fix(larp): stop quiet title watchdog before image unload |
| [#2251](https://github.com/larpcity/larp/pull/2251) | [`f243a15`](https://github.com/larpcity/larp/commit/f243a15a8f955f5ee025acf6683884f8bec4553b) | turnip | fix(gpu): refuse rectangles draws whose scratch size overflows u64 |
| [#2282](https://github.com/larpcity/larp/pull/2282) | [`e94d3ce`](https://github.com/larpcity/larp/commit/e94d3ce225ec4f49c756bb160a4a725690b8263e) | turnip | fix(gpu/rt): scan all block records when sizing packed index buffers |
| [#2287](https://github.com/larpcity/larp/pull/2287) | [`87e3ce9`](https://github.com/larpcity/larp/commit/87e3ce90aac62cb9198c3c36441c8e66d8aab754) | Mert Bak | fix(hle/xasync): eliminate XAsyncGetStatus(wait=true) TOCTOU race in complete_call |
| [#2288](https://github.com/larpcity/larp/pull/2288) | [`709f863`](https://github.com/larpcity/larp/commit/709f863988276ba1878ed32be9fdfd1c7dcf6eba) | eaglescoutmaster | fix(loader/crash): use wrapping_mul in clwb_loop emulation |
| [#2338](https://github.com/larpcity/larp/pull/2338) | [`fdb35be`](https://github.com/larpcity/larp/commit/fdb35be7c1f42c9f47eaa3ba692e26111404b129) | vanya890 | perf(gpu): reuse buffer object range scratch |
| [#2378](https://github.com/larpcity/larp/pull/2378) | [`0cf2a35`](https://github.com/larpcity/larp/commit/0cf2a35fb573cf9fec587e3827f52be911403a97) | vanya890 | fix(gpu): order sparse unmaps after copy queue writes |
| [#2389](https://github.com/larpcity/larp/pull/2389) | [`365b248`](https://github.com/larpcity/larp/commit/365b2487c9cb95b8ae49d216f0550e5b7ccb26cd) | vanya890 | fix(gpu): normalize invalid enhanced barrier scopes |
| [#2392](https://github.com/larpcity/larp/pull/2392) | [`6e5e678`](https://github.com/larpcity/larp/commit/6e5e67854f600d4c2bf67c6790b7f786eb1a04e1) | Thiago Diogo | perf(xmem): join placeholders without splitting an end known to be one |
| [#2428](https://github.com/larpcity/larp/pull/2428) | [`4869b47`](https://github.com/larpcity/larp/commit/4869b47564f9271f5a85c5ac80cf4bee22b39dbb) | RedactedMule | fix(xma): stop next_frame scan on 0x7fff end sentinel |
| [#2493](https://github.com/larpcity/larp/pull/2493) | [`4c16968`](https://github.com/larpcity/larp/commit/4c169683d0beece62e50dea161f34630344b3a93) | BeegSchmooze | fix(gpu): leave a buffer view the title made with no elements null without a warning |
| [#2537](https://github.com/larpcity/larp/pull/2537) | [`7d92e86`](https://github.com/larpcity/larp/commit/7d92e8633f23851015d5bb102698ec1d22e0b702) | Pavan Rikhi | fix(gpu): drop a reallocated big block's entry before the inner realloc frees it |
| [#2667](https://github.com/larpcity/larp/pull/2667) | [`bf4bcef`](https://github.com/larpcity/larp/commit/bf4bcefcaa892c4966ddc4e6b78c6f7585d8bb08) | 0nezer0 | gpu: keep the warm manifest when Tracy settings change |
| [#3033](https://github.com/larpcity/larp/pull/3033) | [`6e1c82a`](https://github.com/larpcity/larp/commit/6e1c82a249eb1ccbfc7827e426aa54cdb86d12d6) | egemego | fix(gpu/queue): held queue waits and signals retain a reference to their fence |
| [#3179](https://github.com/larpcity/larp/pull/3179) | [`fd0e1aa`](https://github.com/larpcity/larp/commit/fd0e1aacc9c9d51a583e1fc6406117824519f2a7) | Logan | fix(audio): diagnose SpatialInitFn COM failures and fall back to a working spatial endpoint |
| [#3196](https://github.com/larpcity/larp/pull/3196) | [`c5afd02`](https://github.com/larpcity/larp/commit/c5afd02d7601963fae1d01bc31e0920f953189d7) | Jeff Mitchell | Descriptors: a sampler's record in a heap of views becomes a null view (supersedes #665) |
| [#3245](https://github.com/larpcity/larp/pull/3245) | [`9adc437`](https://github.com/larpcity/larp/commit/9adc437fafd7c30a9ca7401fad47661eb5a17086) | turnip | fix(larp-gpu): saturate the input element running offset in elements() |
| [#3565](https://github.com/larpcity/larp/pull/3565) | [`7e48417`](https://github.com/larpcity/larp/commit/7e484178ec24da37b356003503a1a73b6405e6aa) | Pavan Rikhi | test(gpu/readbacks): wait for an uncontested Equal in the seqlock concurrency test |
| [#3951](https://github.com/larpcity/larp/pull/3951) | [`447b9cb`](https://github.com/larpcity/larp/commit/447b9cb12d82df989f1f4181709ff635d5ddc605) | Dr.Jumbled | perf(dstorage): read archives about 4x faster by giving each worker a file handle of its own |
| [#3986](https://github.com/larpcity/larp/pull/3986) | [`e33e369`](https://github.com/larpcity/larp/commit/e33e3692b13d3ae0d64a56a85693dbfaa747dc45) | Zeref | perf(gpu): sweep descriptor stage tables incrementally outside submit lock |
|  | [`adeaab5`](https://github.com/larpcity/larp/commit/adeaab51ddad62aedc5e7986df6c4bee81237954) | jfm1894 | fix(gpu/draw): build a table's list whole when the list before is short of records |
|  | [`fab4a9d`](https://github.com/larpcity/larp/commit/fab4a9d7075bf4a44bd4f47987697f9efc361297) | amazedturnip | fix(gpu): bound rectangles() vertex range in u64 |
|  | [`fe21e45`](https://github.com/larpcity/larp/commit/fe21e45c26159c16ba22befc151ea59c7ca0d318) | jfm1894 | fix(gpu/draw): build a table's list whole when the list before has words or places of another size |


## VODKA

Patch `0012` in [`patches/larp`](../patches/larp) carries work selected from
[skuza-oss/vodka](https://github.com/skuza-oss/vodka) (VODKA), a downstream of larp, as of v0.5.4
([`901ec6c`](https://github.com/skuza-oss/vodka/commit/901ec6ca149c3440dbd732abfc98f64d00438ffe)).
**The work is that of skuza-oss**, licensed GPL-3.0. Several of these commits are themselves ports of larp
pull requests; their numbers are kept in brackets. The patch bears this project's name as committer
because the code was adapted: to unified memory, to Apple Silicon (which lacks AVX and CLZERO), and to the
command list lifetimes and audio paths of this branch. Nothing was taken that is specific to discrete GPUs,
NVIDIA, DLSS, XeSS or the Windows launcher, and nothing from VODKA touches VIne.

| VODKA commit (2026) | Author | What was taken |
|---|---|---|
| [`225e47f`](https://github.com/skuza-oss/vodka/commit/225e47f8ad50dae9cbc37cb2e0bc9956072f5c7a) (Dec 10) | skuza-oss | Live draw distance, pedestrian and traffic density settings (#2563); lock-free waiting length |
| [`a6ec222`](https://github.com/skuza-oss/vodka/commit/a6ec2224bf3268a44305d62939ee0afccbf0660e) (Dec 10) | skuza-oss | Deferred multithreaded command lists (#3863) |
| [`bcda79b`](https://github.com/skuza-oss/vodka/commit/bcda79bda6e29e756bcb60dd17c4a03e30eb623a) (Dec 9) | skuza-oss | Sharded heap feed (#3859), pager backoff (#3746), CLZERO load-time patch (#4648), multithreaded detiling (#3635) |
| [`9b6eecb`](https://github.com/skuza-oss/vodka/commit/9b6eecb2712b05f70f436561fdf84c13edd81531) (Dec 9) | skuza-oss | Detiling fix |
| [`6afd6b4`](https://github.com/skuza-oss/vodka/commit/6afd6b4ce32133a530f03e6863389b401fe58f40) (Dec 9) | skuza-oss | Asynchronous Opus/DSP audio (#3858), O(1) XMA cursor (#3828) |
| [`8d16ed3`](https://github.com/skuza-oss/vodka/commit/8d16ed318529dd5a9f2bbe4fd8048b3b99f48f2f) (Dec 10) | skuza-oss | Wave 1: span MRU, direct persistent tables, tagged shape index, thread-local thin list pool |
| [`45c0aaf`](https://github.com/skuza-oss/vodka/commit/45c0aaf97ced56fd249a11e8dcd5c3e3f04e466b) (Dec 10) | skuza-oss | Wave 2: sharded heap feed coalescer, sharded draw counters, list dirty masks |
| [`6ccc959`](https://github.com/skuza-oss/vodka/commit/6ccc959a94cf775cbf70cd5a79c69ec232a123ea) (Dec 10) | skuza-oss | Wave 3: standing table fast path, list use MRU cache |
| [`abd2817`](https://github.com/skuza-oss/vodka/commit/abd2817bf8491463417ae187a838944ce23ecca9) (Dec 10) | skuza-oss | Wave 5: lock-free paths in recording |
| [`2d1dc51`](https://github.com/skuza-oss/vodka/commit/2d1dc514a7b579da8930c9c19357d4967f47db0d) (Dec 10) | skuza-oss | Waves 6 and 7: fewer syscalls and locks on fast paths |
| [`9ac7af7`](https://github.com/skuza-oss/vodka/commit/9ac7af7ca49d88aaa62e64c9991a6f92f14892d4) (Dec 10) | skuza-oss | Wave 8: batch-aware submission drain, allocation-free send preparation |
| [`a89d025`](https://github.com/skuza-oss/vodka/commit/a89d025b3f7fccf3d2a0b4e256272c6720c162b2) (Dec 10) | skuza-oss | Phase 1: lock-free heaps |
| [`0208882`](https://github.com/skuza-oss/vodka/commit/0208882fda7bc255d4723daf8fc0a516fb95af52) (Dec 10) | skuza-oss | Phase 2: send coalescing, batched mip sends, adaptive send preparation, four DirectStorage priority classes |
| [`43d60e8`](https://github.com/skuza-oss/vodka/commit/43d60e81d818077dfbbbf09c90184da04ab766d0) (Dec 10) | skuza-oss | Phase 3: lock-free host heap fast path, audio worker priorities |
| [`64253c8`](https://github.com/skuza-oss/vodka/commit/64253c86a4a03652a73f10ede826d9e7931b4165) (Dec 7) | skuza-oss | Round 3.5: send preparation outside the submit lock (credited there to Gimzzy) |
| [`f57e5a4`](https://github.com/skuza-oss/vodka/commit/f57e5a411579db2e26a36be780c8c8ae8c1424bc) (Dec 10) | skuza-oss | v0.5.1: audio and frame pacing fixes |
| [`9ce1d88`](https://github.com/skuza-oss/vodka/commit/9ce1d887eb00ee79cb7f100540f69634b7e74a04) (Dec 10) | skuza-oss | v0.5.2: deferred COM pinning, RT compaction checks |
| [`f12cd37`](https://github.com/skuza-oss/vodka/commit/f12cd372c7b52b3813c2f1d384f1af2175028aaf) (Dec 10) | skuza-oss | Pre-release fixes (the parts that apply here) |
| [`79a6612`](https://github.com/skuza-oss/vodka/commit/79a6612bbd9483e5804c3438342529732dd5f965) (Dec 11) | skuza-oss | v0.5.3: RT build checks, read lock release, file and completion queue lifetimes (#5466, #5490) |
