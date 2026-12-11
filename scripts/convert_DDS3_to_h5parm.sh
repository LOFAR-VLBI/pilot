#!/usr/bin/env bash
# Combine the two final DDF corrections while retaining every facet direction.
set -euo pipefail

ddf_rundir=$1
shopt -s nullglob
fast=("$ddf_rundir"/DDS3_full_*_smoothed.npz)
slow=("$ddf_rundir"/DDS3_full_slow_*_merged.npz)
if [[ ${#fast[@]} -ne 1 || ${#slow[@]} -ne 1 ]]; then
    printf 'Expected one final smoothed fast and one merged slow DDS3 file in %s; found %s fast and %s slow\n' \
        "$ddf_rundir" "${#fast[@]}" "${#slow[@]}" >&2
    exit 1
fi

# The final fast archive stores the smoothed Jones gains in Sols alongside TEC
# fitting metadata. If LoSoTo sees SolsTEC, it writes TEC and phase-offset
# tables. Pass only the Jones gains and their axes to get amplitude and phase.
python3 - "${fast[0]}" <<'PY'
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
killMS2H5parm.py --solset sol000 --nofulljones slow.h5 "${slow[0]}"
# Before merging, divide each facet's valid Dutch XX/YY amplitudes by one
# median across stations, times, frequencies and both polarisations, separately
# for fast and slow. The shared divisor preserves relative station amplitudes.
if [[ ${2:-} == --normalise-dds3 ]]; then
    python3 - fast.h5 slow.h5 <<'PY'
import sys

import numpy as np
from losoto.h5parm import h5parm

for path in sys.argv[1:]:
    with h5parm(path, readonly=False) as handle:
        amplitudes = handle.getSolset("sol000").getSoltab("amplitude000")
        dutch = [
            name
            for name in amplitudes.getAxisValues("ant")
            if name.startswith(("CS", "RS"))
        ]
        if not dutch:
            raise ValueError(f"{path}: no Dutch stations to normalise")
        for facet in amplitudes.getAxisValues("dir"):
            amplitudes.setSelection(dir=[facet], ant=dutch)
            values = amplitudes.getValues(retAxesVals=False)
            weights = amplitudes.getValues(retAxesVals=False, weight=True)
            valid = (weights > 0) & np.isfinite(values) & (values > 0)
            if not valid.any():
                raise ValueError(f"{path}: {facet} has no valid Dutch amplitudes")
            median = np.median(values[valid])
            values[valid] /= median
            amplitudes.setValues(values)
            print(f"{path}: divided {facet} Dutch amplitudes by {median:.6g}")
PY
fi
h5_merger --h5_tables fast.h5 slow.h5 --h5_out DDS3_full.h5 --h5_time_freq fast.h5
