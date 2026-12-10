cwlVersion: v1.2
class: CommandLineTool
id: gather_dds3_precorrections
doc: Convert the final fast and slow DDS3 solutions into one multi-direction H5Parm.

baseCommand: convert_DDS3_to_h5parm.sh

inputs:
  dds3_rundir:
    type: Directory
    doc: DDF run directory with the final smoothed fast and merged slow DDS3 files.
    inputBinding:
      position: 1

outputs:
  h5parm:
    type: File
    outputBinding:
      glob: DDS3_full.h5

requirements:
  ResourceRequirement:
    ramMin: 45000

hints:
  DockerRequirement:
    dockerPull: vlbi-cwl

stdout: gather_dds3_precorrections.log
stderr: gather_dds3_precorrections_err.log
