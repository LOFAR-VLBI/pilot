cwlVersion: v1.2
class: CommandLineTool
id: validation
doc: Filter images, calibration solutions, and sky models according to validation scores

baseCommand: copy_dd_validated_ims_sols.py

inputs:
    - id: images
      type: File[]
      doc: FITS images
      inputBinding:
        position: 1
        prefix: "--images"
        separate: true
    - id: solutions
      type: File[]
      doc: Calibration solutions
      inputBinding:
        position: 2
        prefix: "--h5parms"
        separate: true
    - id: skymodels
      type: File[]
      doc: Self-calibration sky models
      inputBinding:
        position: 3
        prefix: "--skymodels"
        separate: true
    - id: validation_images_csv
      type: File
      doc: CSV with image validation information
      inputBinding:
        position: 4
        prefix: "--validation_images_csv"
        separate: true
    - id: validation_solutions_csv
      type: File
      doc: CSV with calibration solutions validation information
      inputBinding:
        position: 5
        prefix: "--validation_solutions_csv"
        separate: true
    - id: max_rejected_fraction
      type: float?
      doc: |
         Maximum fraction of bad solutions. Lower value is stricter.
         Workflow crashes if fraction is exceeded.
      inputBinding:
        position: 6
        prefix: "--max_rejected_fraction"
        separate: true

arguments:
  - --copy_selected

outputs:
    - id: output_images
      type: File[]
      doc: Selected FITS images
      outputBinding:
        glob: "select_*.fits"
    - id: output_solutions
      type: File[]
      doc: Selected calibration solutions
      outputBinding:
        glob: "select_*.h5"
    - id: output_skymodels
      type: File[]
      doc: Sky models with both accepted images and solutions
      outputBinding:
        glob: "select_*.txt"
    - id: validate_csv
      type: File
      doc: Validation CSV file
      outputBinding:
        glob: validate.csv
    - id: logfile
      type: File[]
      doc: Log files corresponding to this step
      outputBinding:
        glob: validate*.log

hints:
  - class: DockerRequirement
    dockerPull: vlbi-cwl

stdout: validate.log
stderr: validate_err.log
