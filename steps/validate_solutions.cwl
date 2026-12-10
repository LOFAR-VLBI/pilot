cwlVersion: v1.2
class: CommandLineTool
id: validate_solutions
doc: Validate calibration solution quality

baseCommand: validate_lofar_solutions.py

inputs:
    - id: solutions
      type:
        - File
        - File[]
      doc: Calibration solutions
      inputBinding:
        position: 2
        separate: true

    - id: flag_solutions
      type: boolean
      default: false
      doc: Flag phase outliers within the limits and recalculate validation scores.
      inputBinding:
        position: 3
        prefix: --flag-solutions

outputs:
    - id: validation_csv
      type: File
      doc: CSV with calibration solution validation information
      outputBinding:
        glob: "validation_solutions.csv"
    - id: selected_h5
      type: File[]
      doc: H5 copies when flagging is enabled, or the input H5 files when it is disabled.
      outputBinding:
        glob: "validated_solutions/*.h5"
        outputEval: "$(self.length ? self : [].concat(inputs.solutions))"
    - id: logfile
      type: File[]
      doc: Log files corresponding to this step
      outputBinding:
        glob: validate_solutions*.log

requirements:
  - class: InlineJavascriptRequirement

hints:
  - class: DockerRequirement
    dockerPull: vlbi-cwl

stdout: validate_solutions.log
stderr: validate_solutions_err.log
