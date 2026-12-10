cwlVersion: v1.2
class: Workflow
id: auto_selfcal
doc: Performs direction-dependent self-calibration with full ILT calibrator data.

inputs:
  - id: msin
    type: Directory
    doc: Input MeasurementSet from calibrator source.

  - id: dd_precorrections
    type: File?
    doc: Multi-directional h5parm with Dutch DD solutions.

  - id: freeze_dutch_solutions
    type: boolean
    doc: Leave the Dutch stations untouched during selfcal. Useful if pre-applying Dutch station corrections.

  - id: phasediff_score_csv
    type: File?
    doc: CSV with DD selection positions and phasediff scores.

  - id: model_cache
    type: string?
    doc: Neural network cache directory.

  - id: imsize
    type: int
    default: 2048
    doc: |
      Image size in pixels to be used during calibration.

steps:
    - id: find_closest_h5
      in:
        - id: h5parm
          source: dd_precorrections
        - id: ms
          source: msin
      out:
        - closest_h5
      when: $(inputs.h5parm != null)
      run: ../../steps/find_closest_h5.cwl

    - id: addCS
      in:
        - id: ms
          source: msin
        - id: h5parm
          source:
            - find_closest_h5/closest_h5
          pickValue: the_only_non_null
      out:
        - addCS_out_h5
      when: $(inputs.h5parm != null)
      run: ../../steps/addCS.cwl

    - id: applycal
      in:
        - id: ms
          source: msin
        - id: h5parm
          source: addCS/addCS_out_h5
      out:
        - ms_out
      when: $(inputs.h5parm != null)
      run: ../../steps/applycal.cwl

    - id: make_dd_config
      in:
        - id: phasediff_output
          source: phasediff_score_csv
        - id: ms
          source: msin
        - id: reset_dutch_solutions
          source: freeze_dutch_solutions
        - id: imsize
          source: imsize
      out:
        - dd_config
      run: ../../steps/make_dd_config.cwl

    - id: run_facetselfcal
      in:
        - id: msin
          source:
            - applycal/ms_out
            - msin
          pickValue: first_non_null
        - id: configfile
          source: make_dd_config/dd_config
        - id: model_cache
          source: model_cache
      out:
        - best_h5parm
        - selfcal_images
        - solution_plots
        - mfs_images
        - best_fits_image
      run: ../../steps/facet_selfcal.cwl

    - id: collect_fits_images
      in:
        - id: files
          source: run_facetselfcal/mfs_images
        - id: sub_directory_name
          source: msin
          valueFrom: $("fits_images_" + outputName(self.basename))
      out:
        - dir
      run: ../../steps/collectfiles.cwl

    - id: addCS_selfcal
      in:
        - id: ms
          source: msin
        - id: h5parm
          source: run_facetselfcal/best_h5parm
      out:
        - addCS_out_h5
      run: ../../steps/addCS.cwl

    - id: merge_all_in_one
      in:
        - id: first_h5
          source: addCS/addCS_out_h5
        - id: second_h5
          source: addCS_selfcal/addCS_out_h5
      out:
        - merged_h5
      when: $(inputs.first_h5 != null)
      run: ../../steps/merge_in_one_dir.cwl


requirements:
  - class: InlineJavascriptRequirement
    expressionLib:
      - |
        function outputName(msName) {
          var id = msName.match(/ILTJ\d{6}\.\d{2}[+\-]\d{6}\.\d{1}/);
          return id ? id[0] : msName.replace(/\.[A-Za-z][^.]*$/, "");
        }
  - class: StepInputExpressionRequirement

outputs:
  - id: merged_h5
    type: File
    outputSource:
      - merge_all_in_one/merged_h5
      - addCS_selfcal/addCS_out_h5
    pickValue: first_non_null

  - id: fits_image
    type: File
    outputSource: run_facetselfcal/best_fits_image

  - id: fits_images
    type: Directory
    outputSource: collect_fits_images/dir
    doc: All MFS FITS images of this source, including primary-beam corrected ones.

  - id: selfcal_inspection_images
    type: Directory
    outputSource: run_facetselfcal/selfcal_images
    doc: Self-calibration inspection images in PNG format.

  - id: solution_inspection_images
    type: Directory
    outputSource: run_facetselfcal/solution_plots
    doc: LoSoTo solution inspection images.

  - id: config_file
    type: File
    outputSource: make_dd_config/dd_config
