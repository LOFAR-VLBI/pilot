#!/usr/bin/env python
from pathlib import Path

import argparse
import casacore.tables as ct
import lsmtool
import numpy as np


def merge_into_one(models: list[str], outname: str = "skymodel_merged.txt"):
    m1 = lsmtool.load(models[0])
    m1.group(algorithm="single")
    for m in models[1:]:
        lsm = lsmtool.load(m)
        lsm.group(algorithm="single")
        m1.concatenate(lsm)
    return m1


def filter_by_distance(sm, ra, dec, max_distance, imsize):
    patches = sm.getPatchPositions()
    sm.setPatchPositions(patches, method="wmean")
    distances = sm.getDistance(ra, dec, byPatch=True, units="arcmin")
    # The DD cal pixels are currently hard coded to be 0.075 arcsec/pixel.
    # Everything farther away than max_distance should be smeared substantially.
    # Everything closer than the image border will be imaged and should not be peeled.
    to_remove = (distances > max_distance) | (
        distances <= np.sqrt(2) * imsize * 0.075 / 120
    )
    if np.all(to_remove):
        return None

    sm.filter(to_remove)
    return sm


def main():
    parser = argparse.ArgumentParser(
        description="Merge provided skymodels into a single file, with each model getting their own patch."
    )
    parser.add_argument(
        "--ms",
        type=Path,
        help="Measurement Set whose phase centre is used for distance calculations.",
    )
    parser.add_argument(
        "--peel-radius",
        type=float,
        default=15,
        help="Radius in arcminutes out to which sources are included for peeling. Sources within the provided skymodels that are further away than this are not peeled.",
    )
    parser.add_argument(
        "--skymodels",
        nargs="+",
        help="FITS images for source finding.",
    )
    parser.add_argument(
        "--imsize",
        type=int,
        default=2048,
        help="Size of the image that will be made in pixels.",
    )
    args = parser.parse_args()
    with ct.table(f"{args.ms}::FIELD", readonly=True, ack=False) as field_table:
        ra, dec = np.degrees(field_table.getcol("PHASE_DIR")[0, 0])

    merged_sm = merge_into_one(args.skymodels)
    filtered_sm = filter_by_distance(merged_sm, ra, dec, args.peel_radius, args.imsize)
    if filtered_sm is not None:
        filtered_sm.write(
            args.ms.with_suffix(".peeling_skymodel.txt").name,
            format="makesourcedb",
        )


if __name__ == "__main__":
    main()
