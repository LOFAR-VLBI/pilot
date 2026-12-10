#!/usr/bin/env python3
# -*- coding: utf-8 -*-

__author__ = "Jurjen de Jong (jurjendejong@strw.leidenuniv.nl)"

import os
import shutil
from argparse import ArgumentParser, Namespace

import pandas as pd
from make_config_international import parse_source_id


def merge_csv(validation_images_csv: str, validation_solutions_csv: str) -> pd.DataFrame:
    """
    Merge validation CSVs into one CSV

    Args:
        validation_images_csv: CSV with image validation information
        validation_solutions_csv: CSV with calibration solutions validation information

    Returns: The merged validation CSV
    """

    df1 = pd.read_csv(validation_images_csv)
    df2 = pd.read_csv(validation_solutions_csv)
    # Validate required column
    for name, df, path in [("validation_images_csv", df1, validation_images_csv),
                           ("validation_solutions_csv", df2, validation_solutions_csv)]:
        if "source_id" not in df.columns:
            raise ValueError(f"'source_id' column missing in {name} ({path})")
    merged_csv = pd.merge(df1, df2, on='source_id', how='inner')
    merged_csv.to_csv('validate.csv', index=False)
    return merged_csv


def copy_to_local_directory(
    df_val: pd.DataFrame,
    images: list[str],
    h5parms: list[str],
    skymodels: list[str],
):
    """
    Copy validated images, solutions, and sky models to the current working directory.
    Good quality means that both accept_image and accept_solutions are set to True.
    Note: this overwrites any potential files in the current working directory with the same name.

    Args:
        df_val: CSV with validation information
        images: FITS images
        h5parms: Calibration solutions
        skymodels: Self-calibration sky models
    """

    for n, source in df_val.iterrows():
        for image in images:
            if source['source_id'] in image and source['accept_image'] and source['accept_solutions']:
                os.system(f'cp {image} select_{os.path.basename(image)}')
        for h5parm in h5parms:
            if source['source_id'] in h5parm and source['accept_image'] and source['accept_solutions']:
                os.system(f'cp {h5parm} select_{os.path.basename(h5parm)}')

    accepted_sources = set(
        df_val.loc[df_val['accept_image'] & df_val['accept_solutions'], 'source_id']
    )
    for skymodel in skymodels:
        if parse_source_id(skymodel) in accepted_sources:
            shutil.copy2(skymodel, f'select_{os.path.basename(skymodel)}')


def parse_args() -> Namespace:
    """
    Command line argument parser

    Return: parsed arguments
    """

    parser = ArgumentParser("Copy final images and calibration solutions after direction-dependent calibration.")
    parser.add_argument('--images', nargs='+', help='FITS images', default=None)
    parser.add_argument('--h5parms', nargs='+', help='Calibration solutions')
    parser.add_argument('--skymodels', nargs='+', help='Self-calibration sky models', default=[])
    parser.add_argument('--validation_images_csv', help='CSV with image validation information', default='validation_images.csv')
    parser.add_argument('--validation_solutions_csv', help='CSV with calibration solutions validation information', default='validation_solutions.csv')
    parser.add_argument('--copy_selected', action='store_true', help='Copy selected images to local directory')
    parser.add_argument('--max_rejected_fraction', type=float, help='Maximum fraction of bad solutions. Lower value is stricter.', default=0.3)

    return parser.parse_args()


def main():
    args = parse_args()
    validation_csv = merge_csv(args.validation_images_csv, args.validation_solutions_csv)
    if args.copy_selected:
        copy_to_local_directory(validation_csv, args.images, args.h5parms, args.skymodels)

    # Continue with only selected directions based on image quality, since this selection includes S/N selection
    validation_csv = validation_csv[validation_csv['accept_image']]
    sources_with_bad_solutions = validation_csv[~validation_csv['accept_solutions']]
    # Cases where images are accepted but bad solutions. This may indicate unstable calibration for good high S/N calibrators
    print(f"Warning: Following directions are rejected and should be inspected: \n{'\n'.join(list(sources_with_bad_solutions.source_id))}")

    if validation_csv.empty:
        if args.max_rejected_fraction < 1:
            raise ValueError("No directions left whose images passed validation.")
        return

    if len(sources_with_bad_solutions) / len(validation_csv) > args.max_rejected_fraction:
        exit(f"ERROR: {int(len(sources_with_bad_solutions)/len(validation_csv)*100)}% directions are rejected, which exceeds the "
             f"provided --max_rejected_fraction={args.max_rejected_fraction} value.")


if __name__ == '__main__':
    main()
