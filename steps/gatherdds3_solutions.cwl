cwlVersion: v1.2
class: CommandLineTool
id: gatherdds3_solutions
doc: Convert the final fast and slow DDS3 solutions into one multi-direction H5Parm.

baseCommand: convert_DDS3_to_h5parm.sh

inputs:
  dds3_rundir:
    type: Directory
    doc: DDF run directory with the final smoothed fast and merged slow DDS3 files.
    inputBinding:
      position: 1
  normalise_dds3:
    type: boolean
    default: true
    doc: |
      Divide valid Dutch XX/YY amplitudes by one median per facet, separately
      for the fast and slow tables. This keeps differences in amplitude scale
      between facets out of DD calibration while preserving relative station gains.
    inputBinding:
      position: 2
      prefix: --normalise-dds3

outputs:
  h5parm:
    type: File
    outputBinding:
      glob: DDS3_full.h5

requirements:
  ResourceRequirement:
    coresMin: 6
    ramMin: 45000

hints:
  DockerRequirement:
    dockerPull: vlbi-cwl

stdout: convert_dds3_to_h5parm.log
stderr: convert_dds3_to_h5parm_err.log
