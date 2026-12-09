#!/bin/zsh
# Run larp.exe (default: our UMA-optimized + MetalFX build; pass --official for
# stock MSVC v1.2.3) under CrossOver Wine using VIne's upgraded victory_d3d12.dll
# (ID3D12Device10 + CommandList7 Enhanced Barriers + OpenExistingHeapFromAddress +
# async triple-buffered Present + TBDR pass optimizations) + victoryfx MetalFX
# directly on Apple Silicon Metal.
set -euo pipefail
source "${0:A:h}/env.sh"

VINE="$LARP_MAC_ROOT/repos/VIne"
WINE_DIR="$VINE/target/wine-cx"
WINE="$WINE_DIR/bin/wine"
[[ -x "$WINE" ]] || { print -u2 "CrossOver Wine not built yet. Run $LARP_MAC_ROOT/build-wine.sh first."; exit 1; }

USE_BUILT=1
USE_BOOST=0
while (( $# > 0 )); do
  case "$1" in
    --official)
      USE_BUILT=0
      shift
      ;;
    --built)
      USE_BUILT=1
      shift
      ;;
    --boost)
      USE_BOOST=1
      shift
      ;;
    *)
      break
      ;;
  esac
done

STAGE="$LARP_MAC_ROOT/runtime/larp-metal-bin"
OVERLAY="$LARP_MAC_ROOT/runtime/metal-overlay"
mkdir -p \
  "$STAGE" \
  "$STAGE/x86_64-windows" \
  "$STAGE/x86_64-unix" \
  "$LARP_MAC_ROOT/runtime/larp-cache" \
  "$LARP_MAC_ROOT/runtime/larp-data" \
  "$LARP_MAC_ROOT/cache/victory/metal-archives"

# Stage larp.exe + runtime DLLs + our upgraded d3d12.dll / dxgi.dll + victoryfx builtin tree
# (keep stock runtime/larp/Larp/bin/larp.exe untouched; NO Microsoft D3D12Core.dll!)
if (( USE_BUILT )); then
  cp "$LARP_MAC_ROOT/repos/larp/target/x86_64-pc-windows-gnullvm/release/larp.exe" "$STAGE/larp.exe"
else
  cp "$LARP_MAC_ROOT/runtime/larp/Larp/bin/larp.exe" "$STAGE/larp.exe"
fi
for f in SDL3.dll msvcp140.dll vcruntime140.dll vcruntime140_1.dll; do
  [[ -f "$LARP_MAC_ROOT/runtime/larp/Larp/bin/$f" ]] && cp "$LARP_MAC_ROOT/runtime/larp/Larp/bin/$f" "$STAGE/$f"
done
cp "$OVERLAY/d3d12.dll" "$STAGE/d3d12.dll"
cp "$OVERLAY/dxgi.dll" "$STAGE/dxgi.dll"
for f in libunwind.dll libc++.dll; do
  if [[ -f "$OVERLAY/$f" ]]; then
    cp "$OVERLAY/$f" "$STAGE/$f"
  elif [[ -f "$LLVM_MINGW_HOME/x86_64-w64-mingw32/bin/$f" ]]; then
    cp "$LLVM_MINGW_HOME/x86_64-w64-mingw32/bin/$f" "$STAGE/$f"
  fi
done
if [[ -f "$OVERLAY/x86_64-windows/victoryfx.dll" ]]; then
  cp "$OVERLAY/x86_64-windows/victoryfx.dll" "$STAGE/x86_64-windows/victoryfx.dll"
  cp "$OVERLAY/x86_64-windows/victoryfx.dll" "$STAGE/victoryfx.dll"
fi
if [[ -f "$OVERLAY/x86_64-unix/victoryfx.so" ]]; then
  cp "$OVERLAY/x86_64-unix/victoryfx.so" "$STAGE/x86_64-unix/victoryfx.so"
  cp "$OVERLAY/x86_64-unix/victoryfx.so" "$STAGE/victoryfx.so"
fi

# Convert POSIX path to Wine Z:\ path
to_win() { printf 'Z:%s' "${1//\//\\}"; }

export XDG_CACHE_HOME="$LARP_MAC_ROOT/cache"
export WINEPREFIX="${WINEPREFIX:-$LARP_MAC_ROOT/runtime/wineprefix-larp}"
export WINEDLLPATH="$OVERLAY"
export WINEDLLOVERRIDES="d3d12,dxgi=n;d3d12core=b;nvapi64=;nvapi=;d3d12sdklayers="
export WINEMSYNC="${WINEMSYNC:-1}"
export WINEDEBUG="${WINEDEBUG:--all}"

# Optional high-FPS / low-RAM boost profile (--boost). Does not touch settings.ini.
if (( USE_BOOST )); then
  export LARP_UNCAPPED_FPS="${LARP_UNCAPPED_FPS:-1}"
  export LARP_FRAME_RATE="${LARP_FRAME_RATE:-240}"
  export LARP_UPSCALER="${LARP_UPSCALER:-metalfx}"
  export LARP_UPSCALER_SCALE="${LARP_UPSCALER_SCALE:-ultra performance}"
  export LARP_FRAME_GENERATOR="${LARP_FRAME_GENERATOR:-mvfg}"
  export LARP_FRAME_GENERATION="${LARP_FRAME_GENERATION:-6x}"
  export LARP_TEXTURE_DETAIL="${LARP_TEXTURE_DETAIL:-2}"
  export LARP_KEPT_MIPS_MB="${LARP_KEPT_MIPS_MB:-16}"
  export VICTORY_D3D12_BUFFER_POOL_MB="${VICTORY_D3D12_BUFFER_POOL_MB:-16}"
fi

# VIne direct-Metal host switches (tuned for Apple Silicon M6 / 16 GB UMA / TBDR):
export VICTORY_HOST=metal
export VICTORY_D3D12_WRITABLE_ALIAS="${VICTORY_D3D12_WRITABLE_ALIAS:-1}"
export VICTORY_D3D12_COPY_ENCODERS="${VICTORY_D3D12_COPY_ENCODERS:-merge}"
export VICTORY_D3D12_BUFFER_POOL="${VICTORY_D3D12_BUFFER_POOL:-1}"
export VICTORY_D3D12_BUFFER_POOL_MB="${VICTORY_D3D12_BUFFER_POOL_MB:-32}"
export VICTORY_D3D12_PLACEMENT_HEAPS="${VICTORY_D3D12_PLACEMENT_HEAPS:-1}"
export VICTORY_D3D12_ENCODER_ORDER="${VICTORY_D3D12_ENCODER_ORDER:-chain}"
export VICTORY_D3D12_DISPATCH_BARRIERS="${VICTORY_D3D12_DISPATCH_BARRIERS:-d3d12}"
export VICTORY_D3D12_INDIRECT_ENCODERS="${VICTORY_D3D12_INDIRECT_ENCODERS:-0}"
export VICTORY_D3D12_LEAN="${VICTORY_D3D12_LEAN:-2}"
export VICTORY_D3D12_GPU_DEBUG="${VICTORY_D3D12_GPU_DEBUG:-0}"
export VICTORY_MSC_FAST_IR="${VICTORY_MSC_FAST_IR:-1}"
export VICTORY_METAL_COMPILER_JOBS="${VICTORY_METAL_COMPILER_JOBS:-4}"
export VICTORY_D3D12_COMMIT_FIRST="${VICTORY_D3D12_COMMIT_FIRST:-64}"
export VICTORY_D3D12_COMMIT_EVERY="${VICTORY_D3D12_COMMIT_EVERY:-512}"
export VICTORY_D3D12_MAX_INFLIGHT_CMDBUFS="${VICTORY_D3D12_MAX_INFLIGHT_CMDBUFS:-24}"
export VICTORY_D3D12_RT="${VICTORY_D3D12_RT:-1}"
export VICTORY_D3D12_PIPELINE_ARCHIVE="$LARP_MAC_ROOT/cache/victory/metal-archives"

# LARP switches:
export LARP_AGILITY=0
export LARP_WINE_NO_SPARSE="${LARP_WINE_NO_SPARSE:-1}"
export LARP_UMA_RAM_HEADROOM_MB="${LARP_UMA_RAM_HEADROOM_MB:-2560}"
export LARP_KEPT_MIPS_MB="${LARP_KEPT_MIPS_MB:-16}"
export LARP_RT_POSITIONS_MB="${LARP_RT_POSITIONS_MB:-192}"
# Only enable the sky-dome ambient stand-in by default when hardware RT is off;
# with VICTORY_D3D12_RT=1, leave LARP_AMBIENT unset (or treat "auto" as unset)
# so real Apple Silicon hardware RTGI / RT shadows / RT reflections run.
if [[ "${LARP_AMBIENT:-}" == "auto" ]]; then
  unset LARP_AMBIENT
elif [[ -z "${LARP_AMBIENT:-}" && "${VICTORY_D3D12_RT}" == "0" ]]; then
  export LARP_AMBIENT=1
fi
export LARP_CACHE_DIR="$(to_win "$LARP_MAC_ROOT/runtime/larp-cache")"
export LARP_DATA_DIR="$(to_win "$LARP_MAC_ROOT/runtime/larp-data")"
export LARP_SHADER_REPLACE="$(to_win "$LARP_MAC_ROOT/runtime/larp/Larp/bin/shader-replace")"

typeset -a FORWARD_ARGS
FORWARD_ARGS=("$@")
# On <= 18 GiB Apple Silicon UMA Macs (e.g. 16 GB M6), always enforce safe
# streaming & card budgets for UMA builds unless caller already specified them
# so macOS never spills into multi-GB swap and 1-2s residency stalls.
HOST_MEM_BYTES=$(sysctl -n hw.memsize 2>/dev/null || echo 0)
if (( USE_BUILT )) && [[ "${FORWARD_ARGS[1]:-}" == "run" ]] && (( USE_BOOST || (HOST_MEM_BYTES > 0 && HOST_MEM_BYTES <= 19327352832) )); then
  has_stream=0
  has_card=0
  for arg in "${FORWARD_ARGS[@]:1}"; do
    [[ "$arg" == "--" ]] && break
    case "$arg" in
      --stream-budget|--stream-budget=*) has_stream=1 ;;
      --card-budget|--card-budget=*) has_card=1 ;;
    esac
  done
  typeset -a BUDGET_ARGS
  BUDGET_ARGS=()
  if (( ! has_stream )); then
    if (( USE_BOOST )); then
      BUDGET_ARGS+=(--stream-budget 2560)
    elif [[ "${LARP_TEXTURE_DETAIL:-1}" == "0" ]]; then
      BUDGET_ARGS+=(--stream-budget 3584)
    else
      BUDGET_ARGS+=(--stream-budget 2560)
    fi
  fi
  if (( ! has_card )); then
    if (( USE_BOOST )); then
      BUDGET_ARGS+=(--card-budget 3072)
    elif [[ "${VICTORY_D3D12_RT:-1}" == "0" ]]; then
      BUDGET_ARGS+=(--card-budget 4096)
    else
      BUDGET_ARGS+=(--card-budget 4608)
    fi
  fi
  if (( ${#BUDGET_ARGS[@]} > 0 )); then
    FORWARD_ARGS+=("${BUDGET_ARGS[@]}")
  fi
fi

cd "$STAGE"
exec "$WINE" "$STAGE/larp.exe" "${FORWARD_ARGS[@]}"
