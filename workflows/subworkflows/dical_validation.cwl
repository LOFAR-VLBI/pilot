cwlVersion: v1.2
class: Workflow
id: dical_val
doc: |
    Performing validation on direction-independent calibration solutions.
    Validation is based on phase and amplitude noise statistics.

inputs:
  - id: h5parm
    type:
      - File
      - File[]
    doc: h5parm calibration solution files

  - id: flag_solutions
    type: boolean
    default: false

steps:

  - id: validate_solutions
    in:
       - id: solutions
         source: h5parm
       - id: flag_solutions
         source: flag_solutions
    out:
       - validation_csv
       - selected_h5
    run: ../../steps/validate_solutions.cwl

  - id: final_validation
    in:
       - id: validation_solutions_csv
         source: validate_solutions/validation_csv
       - id: solutions
         source: h5parm
    out:
       - logfile
    run: ../../steps/inspect_di_validated_sols.cwl

outputs:

  - id: validate_csv
    type: File
    outputSource: validate_solutions/validation_csv
    doc: Validation CSV file

  - id: selected_h5
    type: File[]
    outputSource: validate_solutions/selected_h5
    doc: H5 copies when flagging is enabled, or the input H5 files when it is disabled.
