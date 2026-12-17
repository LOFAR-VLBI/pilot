#!/usr/bin/env python3
"""Prepare DDS3 gains from the DDF pipeline for DD calibration.

The Bash converter calls prepare before converting the fast gains with LoSoTo.
It can then call normalise on the fast and slow H5Parms before merging them.
"""

import argparse

import numpy as np
from losoto.h5parm import h5parm


def prepare_fast_gains(path: str, output: str):
    """Write a temporary NPZ containing the smoothed Jones gains used by DDFacet.

    The smoothed fast DDS3 file contains both the phase fit and the resulting
    gains. SolsTEC stores the ionospheric total electron content (TEC) fitted
    by killMS for each time, facet and station. Its contribution to the phase
    varies inversely with frequency. SolsCPhase stores the frequency-independent
    phase offset. The complex gains in Sols["G"] already include both terms.

    When LoSoTo's killMS2H5parm.py finds SolsTEC, it exports TEC and phase
    offset tables. Copying only Sols and its axes makes LoSoTo export the
    gain amplitudes and phases that PILOT merges with the slow solutions.
    """
    with np.load(path) as source:
        np.savez(
            output,
            Sols=source["Sols"],
            FreqDomains=source["FreqDomains"],
            ClusterCat=source["ClusterCat"],
            StationNames=source["StationNames"],
        )


def normalise_amplitudes(path: str):
    """Normalise Dutch amplitudes in place for one fast or slow H5Parm.

    For each facet, divide the finite, positive amplitudes with positive
    weights by their median across all Dutch core and remote stations,
    times, frequencies and both polarisations (XX and YY). This sets the
    median to unity while preserving relative station gains. Phases, weights
    and international station gains are unchanged.
    """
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


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    prepare = commands.add_parser("prepare", help="Extract the fast Jones gains")
    prepare.add_argument("source")
    prepare.add_argument("output")
    normalise = commands.add_parser("normalise", help="Normalise each H5Parm in place")
    normalise.add_argument("h5parms", nargs="+")
    args = parser.parse_args()

    if args.command == "prepare":
        prepare_fast_gains(path=args.source, output=args.output)
    else:
        for path in args.h5parms:
            normalise_amplitudes(path)
