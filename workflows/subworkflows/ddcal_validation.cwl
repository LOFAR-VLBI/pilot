cwlVersion: v1.2
class: Workflow
id: ddcal_val
doc: |
    Performing validation on direction-dependent calibration images and solutions.
    Validation is based on phase noise statistics and image inspection using peak flux,
    RMS, and neural network image validation.

requirements:
  - class: ScatterFeatureRequirement

inputs:
  - id: images
    type: File[]
    doc: FITS images of calibrator sources

  - id: h5parm
    type: File[]
    doc: h5parm calibration solution files

  - id: skymodels
    type: File[]
    doc: Self-calibration sky models

  - id: model_cache
    type: string?
    doc: Neural network cache directory

  - id: max_rejected_fraction
    type: float?
    default: 0.3
    doc: |
       Maximum fraction of bad solutions. Lower value is stricter.
       Workflow crashes if fraction is exceeded.

steps:
  - id: validate_images
    in:
       - id: images
         source: images
       - id: model_cache
         source: model_cache
    out:
       - validation_csv
    run: ../../steps/validate_images.cwl

  - id: validate_solutions
    in:
       - id: solutions
         source: h5parm
    out:
       - validation_csv
    run: ../../steps/validate_solutions.cwl
    scatter: solutions

  - id: concat_validation_csvs
    in:
      - id: input_csvs
        source: validate_solutions/validation_csv
      - id: output_csv_name
        default: "validation_solutions.csv"
    out:
      - id: concat_csv
    run: ../../steps/concat_csv.cwl

  - id: final_validation
    in:
      - id: validation_images_csv
        source: validate_images/validation_csv
      - id: validation_solutions_csv
        source: concat_validation_csvs/concat_csv
      - id: solutions
        source: h5parm
      - id: images
        source: images
      - id: skymodels
        source: skymodels
      - id: max_rejected_fraction
        source: max_rejected_fraction
    out:
      - output_images
      - output_solutions
      - output_skymodels
      - validate_csv
    run: ../../steps/copy_dd_validated_ims_sols.cwl

outputs:

  - id: h5parm_selected
    type: File[]
    outputSource: final_validation/output_solutions
    doc: Final selected h5parm calibration solution files

  - id: images_selected
    type: File[]
    outputSource: final_validation/output_images
    doc: Final selected FITS images

  - id: skymodels_selected
    type: File[]
    outputSource: final_validation/output_skymodels
    doc: Sky models whose images and calibration solutions passed validation

  - id: validate_csv
    type: File
    outputSource: final_validation/validate_csv
    doc: Validation CSV file
