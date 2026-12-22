#!/usr/bin/env bash
# Linux build of one of the core's bitstreams, run inside an ubuntu:22.04
# container by .github/workflows/build.yml. The argument names the source
# folder under src/ (cave or beestorm) and the bitstream it produces. Like Build.ps1: map,
# then fit and a fresh quartus_sta per timing corner (<core>/tools/
# Check-Corner.tcl), retrying the fit with the next seed in FIT_SEEDS if timing
# fails, then asm, and the final checks and bit-reversal in tools/finish_build.py.
#
# Local use (Docker, from the repository root):
#   docker run --rm -v "$PWD":/work -v /path/to/intelFPGA_lite:/opt/intelFPGA_lite \
#       -w /work ubuntu:22.04 bash tools/ci-build.sh cave
set -euo pipefail

QUARTUS_ROOT="${QUARTUS_ROOT:-/opt/intelFPGA_lite/23.1std/quartus}"
export PATH="$QUARTUS_ROOT/bin:$PATH"
export LANG=C.UTF-8 LC_ALL=C.UTF-8

if ! command -v python3 >/dev/null || [ ! -e /usr/lib/x86_64-linux-gnu/libtinfo.so.5 ]; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq --no-install-recommends python3 locales libtinfo5 libncurses5 \
        libglib2.0-0 libfontconfig1 libfreetype6 libx11-6 libxext6 libxrender1 libxtst6 \
        libxi6 libsm6 libice6 libxft2 libpng16-16 zlib1g libstdc++6 >/dev/null
fi

command -v quartus_map >/dev/null || { echo "Quartus not found in $QUARTUS_ROOT/bin" >&2; exit 1; }
quartus_sh --version | head -n 3

# Fitter seeds to try, in order. The device is ~95% full, so a fit can miss
# timing by a few hundredths of a nanosecond on whichever path it happened to
# place worst; another seed places differently. The fit is deterministic, so
# the seed that met timing last time (saved in .fit-seed, which the workflow
# keeps in the Actions cache) is tried first: after a small change it usually
# passes again, which saves a whole fit. Then the rest of 1 2 3 in order.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CORE="${1:?usage: ci-build.sh cave|beestorm}"
[ -d "$ROOT/src/$CORE/src/fpga" ] || { echo "No source folder src/$CORE/src/fpga" >&2; exit 1; }
SEED_FILE="$ROOT/src/$CORE/.fit-seed"
if [ -z "${FIT_SEEDS:-}" ]; then
    FIT_SEEDS="1 2 3"
    last=$(tr -dc '0-9' < "$SEED_FILE" 2>/dev/null || true)
    if [ -n "$last" ]; then
        FIT_SEEDS="$last"
        for seed in 1 2 3; do [ "$seed" = "$last" ] || FIT_SEEDS="$FIT_SEEDS $seed"; done
        echo "Last passing fitter seed: $last (trying seeds in order: $FIT_SEEDS)"
    fi
fi

cd "$ROOT/src/$CORE/src/fpga"
echo "::group::quartus_map"
quartus_map ap_core
echo "::endgroup::"

# A fresh STA process per corner avoids a Quartus 23.1 internal error when it
# changes delay models on this design (same as Build.ps1). Check-Corner.tcl
# fails on the first violation, so a failed seed is found quickly.
check_timing() {
    for model in fast slow; do
        for temperature in 0 85; do
            echo "::group::timing $model ${temperature}C (seed $1)"
            if ! quartus_sta -t ../../tools/Check-Corner.tcl "$model" "$temperature"; then
                echo "::endgroup::"
                echo "::warning::Seed $1 missed timing at $model ${temperature}C"
                return 1
            fi
            echo "::endgroup::"
        done
    done
}

met=""
for seed in $FIT_SEEDS; do
    echo "::group::quartus_fit (seed $seed)"
    quartus_fit ap_core --seed="$seed"
    echo "::endgroup::"
    if check_timing "$seed"; then
        met="$seed"
        break
    fi
done
if [ -z "$met" ]; then
    echo "::error::Timing was not met with any fitter seed ($FIT_SEEDS); the reports are from the last one"
    exit 1
fi
echo "::notice::Timing met with fitter seed $met"
echo "$met" > "$SEED_FILE"

echo "::group::quartus_asm"
quartus_asm ap_core
echo "::endgroup::"
cd "$ROOT"
python3 tools/finish_build.py "$CORE"
