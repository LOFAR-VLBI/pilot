#!/usr/bin/env bash
# Combine the two final DDF corrections while retaining every facet direction.
set -euo pipefail

fast=$1
slow=$2
case "${fast##*/}" in
    DDS3_full_*_smoothed.npz) ;;
    *) printf 'Expected final smoothed fast DDS3 file, got %s\n' "$fast" >&2; exit 1 ;;
esac
case "${slow##*/}" in
    DDS3_full_slow_*_merged.npz) ;;
    *) printf 'Expected final merged slow DDS3 file, got %s\n' "$slow" >&2; exit 1 ;;
esac

# SolsTEC makes LoSoTo export TEC instead of the smoothed Jones gains from Sols.
python3 - "$fast" <<'PY'
import sys
from shutil import copyfileobj
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as source, ZipFile("fast-gains.npz", "w") as output:
    for member in ("Sols.npy", "FreqDomains.npy", "ClusterCat.npy", "StationNames.npy"):
        with (
            source.open(member) as original,
            output.open(member, "w", force_zip64=True) as copied,
        ):
            copyfileobj(original, copied)
PY
killMS2H5parm.py --solset sol000 --nofulljones fast.h5 fast-gains.npz
rm fast-gains.npz
killMS2H5parm.py --solset sol000 --nofulljones slow.h5 "$slow"
h5_merger --h5_tables fast.h5 slow.h5 --h5_out DDS3_full.h5 --h5_time_freq fast.h5
