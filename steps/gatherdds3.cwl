class: CommandLineTool
cwlVersion: v1.2
id: gatherdds3
doc: |-
  Gathers the final direction dependent solutions from the DDF-pipeline
  and other files required for the subtraction: the clean component model,
  the facet layout and the clean mask.
  In solutions-only mode, gathers the final fast and slow DDS3 files for DD calibration.

baseCommand: [cp, -t]

arguments:
  - $(runtime.outdir)
  - valueFrom: |
      ${
        var dir = inputs.ddf_rundir.path;
        return inputs.solutions_only ? [] : [
          dir + "/image_full_ampphase_di_m.NS.mask01.fits",
          dir + "/image_full_ampphase_di_m.NS.DicoModel",
          dir + "/image_dirin_SSD_m.npy.ClusterCat.npy"
        ];
      }
  - valueFrom: |
      ${
        var dir = inputs.ddf_rundir.path;
        return inputs.solutions_only ? [
          dir + "/DDS3_full_*_smoothed.npz",
          dir + "/DDS3_full_slow_*_merged.npz"
        ] : [dir + "/DDS3*.npz"];
      }
    shellQuote: false # Keep the wildcards for the shell.

inputs:
  - id: ddf_rundir
    type: Directory
    doc: |-
      Directory containing the output of the DDF-pipeline run
      or at the very least the required files for the subtract.

  - id: solutions_only
    type: boolean
    default: false
    doc: Gather only the final smoothed fast and merged slow DDS3 files.

outputs:
  - id: dds3sols
    type: File[]
    doc: The final direction dependent solutions from DDF-pipeline.
    outputBinding:
      glob: DDS3*.npz
  - id: dds3_fast
    type: File?
    doc: Final smoothed fast DDS3 solution in solutions-only mode.
    outputBinding:
      glob: '$(inputs.solutions_only ? "DDS3_full_*_smoothed.npz" : [])'
  - id: dds3_slow
    type: File?
    doc: Final merged slow DDS3 solution in solutions-only mode.
    outputBinding:
      glob: '$(inputs.solutions_only ? "DDS3_full_slow_*_merged.npz" : [])'
  - id: fitsfiles
    type: File?
    doc: FITS files required for the subtract. This is the clean mask.
    outputBinding:
      glob: image*.fits
  - id: dicomodels
    type: File?
    doc: Clean component model required for the subtract.
    outputBinding:
      glob: image*.DicoModel
  - id: facet_layout
    type: File?
    doc: Numpy data containing the facet layout used during imaging.
    outputBinding:
      glob: image*.npy

requirements:
  - class: InlineJavascriptRequirement
  - class: ShellCommandRequirement

hints:
  - class: DockerRequirement
    dockerPull: vlbi-cwl
