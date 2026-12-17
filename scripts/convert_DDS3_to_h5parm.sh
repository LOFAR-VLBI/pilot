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

dds3_gains.py prepare "${fast[0]}" fast-gains.npz
killMS2H5parm.py --solset sol000 --nofulljones fast.h5 fast-gains.npz
rm fast-gains.npz
killMS2H5parm.py --solset sol000 --nofulljones slow.h5 "${slow[0]}"

if [[ ${2:-} == --normalise-dds3 ]]; then
    dds3_gains.py normalise fast.h5 slow.h5
fi

h5_merger --h5_tables fast.h5 slow.h5 --h5_out DDS3_full.h5 --h5_time_freq fast.h5
