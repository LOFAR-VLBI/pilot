class: Workflow
cwlVersion: v1.2
id: delay-calibration
label: VLBI delay calibration
doc: |
    The delay calibration pipeline does the following:
    * [If a DDF pipeline SOLSDIR directory is supplied]
      corrects direction-independent effects for the Dutch stations and
      optionally subtracts the LoTSS model outside a user-specifiable region.
    * creates a MeasurementSet with data phase-shifted
      to delay calibrator candidates (one or multiple),
      calibrated for direction-independent effects.
    * [if apply_delay_solutions is enabled]
      applies the delay calibration solutions to the input MeasurementSets.

requirements:
  - class: SubworkflowFeatureRequirement
  - class: MultipleInputFeatureRequirement
  - class: StepInputExpressionRequirement
  - class: InlineJavascriptRequirement
  - class: ScatterFeatureRequirement

inputs:
    - id: msin
      type: Directory[]
      doc: MeasurementSet subbands from LINC at full data resolution (1sec/12.21kHz)

    - id: delay_calibrator
      type: File?
      doc: |
        A delay calibrator catalogue in CSV format.
        The input CSV should contain the following columns: Observation,Source_id,RA,DEC,Total_flux,Peak_flux
        If not provided, lofar-vlbi-plot will be run to generate the CSV (requires internet access).

    - id: image_catalogue
      type: File?
      doc: An image catalogue file in CSV format.

    - id: number_cores
      type: int?
      default: 12
      doc: |
        Number of cores to use per job for tasks with
        high I/O or memory.

    - id: max_dp3_threads
      type: int?
      default: 5
      doc: The number of threads per DP3 process.

    - id: ddf_solsdir
      type: Directory?
      doc: |
        [Required if subtracting LoTSS] Path to the SOLSDIR directory
        of the DDF-pipeline run, where most of the calibration solutions
        are stored.

    - id: ddf_rundir
      type: Directory?
      doc: |
        [Required if subtracting LoTSS] Path to the directory of the
        DDF-pipeline run where files required for the subtract can be found.

    - id: box_size
      type: float?
      default: 2.5
      doc: |
        [Required if subtracting LoTSS] Box size, in degrees, outside of which to subtract
        the LoTSS model from the data.

    - id: subtract_chunk_hours
      type: float?
      default: 0.5
      doc: |
        The range of time to predict the LoTSS model for at once. Lowering this value reduces
        memory footprint at the (possible) cost of increased runtime and vice versa.

    - id: do_subtraction
      type: boolean?
      default: false
      doc: When set to true, the LoTSS model will be subtracted from the DDF corrected data.

    - id: model_image
      type: File?
      doc: Image to generate an initial delay calibration model from.

    - id: apply_delay_solutions
      type: boolean?
      default: true
      doc: When set to true, the delay calibration solutions will be applied on the full MS.

    - id: do_validation
      type: boolean?
      default: true
      doc: Validate DI calibration, using merged output calibration solutions.

    - id: flag_solutions
      type: boolean
      default: true
      doc: Flag phase outliers within the limits when the initial phase score fails.

    - id: select_best_n_delay_calibrators
      type: int?
      default: 1
      doc: Select this number of top-scoring delay calibrator candidates to attempt to calibrate.

    - id: starting_skymodel
      type:
        - File[]?
      doc: |
        Optional starting model(s) in FITS format used to kickstart the delay calibration when automatic selection from multiple delay candidates is used.
        If given and `do_auto_delay_selection` is enabled, the number of skymodels must be equal to `select_best_n_delay_calibrators`.
        Additionally, they should be named in such a way that when sorted by name, the delay calibrator MSes and skymodels end up in the same order.

    - id: do_auto_delay_selection
      type: boolean?
      default: false
      doc: |
        Automatically select the best delay calibrator based on phasediff scores.

    - id: calibrate_leakage
      type: boolean
      default: false
      doc: Add leakage calibration to the DI configuration file.

    - id: model_cache
      type: string?
      doc: Neural network cache directory.

steps:
    - id: lofar_vlbi_plot
      in:
        - id: msin
          source: msin
          valueFrom: $(self[0])
        - id: delay_calibrator
          source: delay_calibrator
      out:
        - id: delay_calibrator_pf
        - id: image_catalogue_pf
      run: ../steps/lofar_vlbi_plot.cwl
      when: $(inputs.delay_calibrator == null)

    - id: process_ddf
      in:
        - id: msin
          source: msin
          valueFrom: $(self)
        - id: solsdir
          source: ddf_solsdir
          valueFrom: $(self)
        - id: ddf_rundir
          source: ddf_rundir
          valueFrom: $(self)
        - id: box_size
          source: box_size
        - id: ncpu
          source: number_cores
        - id: chunkhours
          source: subtract_chunk_hours
        - id: do_subtraction
          source: do_subtraction
      out:
        - id: msout
      run: ./process-ddf.cwl
      when: $(inputs.ddf_rundir != null && inputs.solsdir != null)

    - id: phaseup
      in:
        - id: msin
          source:
            - process_ddf/msout
            - msin
          linkMerge: merge_nested
          pickValue: first_non_null
          valueFrom: $(self)
        - id: delay_calibrator
          source:
            - delay_calibrator
            - lofar_vlbi_plot/delay_calibrator_pf
          pickValue: first_non_null
          valueFrom: $(self)
        - id: image_catalogue
          source: image_catalogue
        - id: max_dp3_threads
          source: max_dp3_threads
        - id: model_image
          source: model_image
        - id: number_cores
          source: number_cores
        - id: do_auto_delay_selection
          source: do_auto_delay_selection
        - id: calibrate_leakage
          source: calibrate_leakage
        - id: model_cache
          source: model_cache
      out:
        - id: msout
        - id: solutions
        - id: selfcal_images
        - id: solution_plots
        - id: fits_images
        - id: facetselfcal_config
        - id: starting_skymodel
        - id: logdir
        - id: best_fits_image
        - id: best_h5parm
        - id: summary_file
      run: ./phaseup-concat.cwl
      label: phaseup
      when: $(!inputs.do_auto_delay_selection)

    - id: validation
      in:
        - id: h5parm
          source:
            - select_best_delay_cal/solutions
            - phaseup/solutions
          linkMerge: merge_flattened
          pickValue: all_non_null
          valueFrom: $(self)
        - id: do_validation
          source: do_validation
        - id: flag_solutions
          source: flag_solutions
      out:
        - validate_csv
        - selected_h5
      run: ./subworkflows/dical_validation.cwl
      when: $(inputs.do_validation)

    - id: select_best_delay_cal
      in:
        - id: msin
          source:
            - process_ddf/msout
            - msin
          linkMerge: merge_nested
          pickValue: first_non_null
          valueFrom: $(self)
        - id: delay_calibrator
          source:
            - delay_calibrator
            - lofar_vlbi_plot/delay_calibrator_pf
          pickValue: first_non_null
          valueFrom: $(self)
        - id: image_catalogue
          source:
            - image_catalogue
            - lofar_vlbi_plot/image_catalogue_pf
          pickValue: first_non_null
          valueFrom: $(self)
        - id: select_best_n_delay_calibrators
          source: select_best_n_delay_calibrators
        - id: do_auto_delay_selection
          source: do_auto_delay_selection
        - id: starting_skymodel
          source: starting_skymodel
          # This valueFrom suppresses CWL's warning about potentially incompatible types.
          # There can technically be a single skymodel, but that means there is one source
          # and thus nothing to automatically select the best from.
          # Practically, we should never be in a situation of having File here.
          valueFrom: $(self)
        - id: model_cache
          source: model_cache
      out:
        - id: msout
        - id: starting_skymodels
        - id: selfcal_images
        - id: solution_plots
        - id: fits_images
        - id: phasediff_score_csv
        - id: solutions
        - id: best_fits_image
        - id: best_h5parm
        - id: configs
      run: ./subworkflows/find-best-delay-calibrator.cwl
      when: $(inputs.do_auto_delay_selection)

    - id: apply_delay_allms
      in:
        - id: ms
          source:
            - process_ddf/msout
            - msin
          pickValue: first_non_null
        - id: h5parm
          source:
            - validation/selected_h5
            - phaseup/solutions
            - select_best_delay_cal/solutions
          pickValue: first_non_null
          linkMerge: merge_flattened
          # This valueFrom suppresses CWL's warning about potentially incompatible types.
          # select_best_delay_cal can technically return either File or File[], but the when
          # clause for this step prevents from running if we have more than 1 candidate, so
          # we should never be in a situation of having File[] here.
          valueFrom: $(self)
        - id: infix
          default: ".delay_corrected"
        - id: apply_delay_solutions
          source: apply_delay_solutions
        - id: select_best_n_delay_calibrators
          source: select_best_n_delay_calibrators
      out:
        - id: ms_out
      run: ../steps/applycal.cwl
      scatter: ms
      label: apply_delay_allms
      when: $(inputs.apply_delay_solutions && (inputs.select_best_n_delay_calibrators == 1))

    - id: select_solution_files
      in:
        - id: originals
          source: [select_best_delay_cal/solutions, phaseup/solutions]
          pickValue: all_non_null
        - id: validated
          source: validation/selected_h5
      out: [solutions]
      run:
        class: ExpressionTool
        requirements:
          InlineJavascriptRequirement: {}
        inputs:
          originals: Any
          validated: File[]?
        outputs:
          solutions: Any
        expression: |
          ${
            var copies = Object.create(null);
            (inputs.validated || []).forEach(function (file) {
              copies[file.basename] = file;
            });
            function selected(file) {
              return copies[file.basename] || file;
            }
            // Each solver returns either one file or a list of files.
            return {solutions: inputs.originals.map(function (entry) {
              return Array.isArray(entry) ? entry.map(selected) : selected(entry);
            })};
          }

outputs:
  - id: msout
    outputSource: 
      - select_best_delay_cal/msout
      - phaseup/msout
    pickValue: all_non_null
    linkMerge: merge_flattened
    type: Directory[]
    doc: |
        The fully concatenated data in MeasurementSet
        format, phase-shifted to the delay calibrator.

  - id: msouts
    outputSource:
      - apply_delay_allms/ms_out
      - process_ddf/msout
    pickValue: first_non_null
    type: Directory[]?
    doc: |
        The concatenated unaveraged MeasurementSets format with optionally DDF solutions applied
        and sources subtracted outside 2.5x2.5 deg2 FoV and/or delay solutions applied.

  - id: selfcal_images
    outputSource:
      - select_best_delay_cal/selfcal_images
      - phaseup/selfcal_images
    type: Directory[]
    pickValue: all_non_null
    linkMerge: merge_flattened
    doc: Self-calibration inspection images generated by lofar_facet_selfcal.

  - id: solution_plots
    outputSource:
      - select_best_delay_cal/solution_plots
      - phaseup/solution_plots
    type: Directory[]
    pickValue: all_non_null
    linkMerge: merge_flattened
    doc: LoSoTo solution plots generated by lofar_facet_selfcal.

  - id: fits_images
    outputSource:
      - select_best_delay_cal/fits_images
      - phaseup/fits_images
    type: Directory[]
    pickValue: all_non_null
    linkMerge: merge_flattened
    doc: FITS images generated by lofar_facet_selfcal.

  - id: facetselfcal_config
    outputSource: 
      - phaseup/facetselfcal_config
      - select_best_delay_cal/configs
    type:
      - File
      - File[]
    pickValue: the_only_non_null
    doc: Config file with settings used for the delay calibration.

  - id: facetselfcal_starting_model
    outputSource: 
      - phaseup/starting_skymodel
      - select_best_delay_cal/starting_skymodels
    type: File[]
    pickValue: first_non_null
    doc: |
        The starting model(s) that were used to kick start the delay calibration.

  - id: solutions
    outputSource: select_solution_files/solutions
    type:
      - File?
      - File[]?
    doc: |
        The calibrated data solutions generated by lofar_facet_selfcal
        in HDF5 format.

  - id: validation_csv
    outputSource: validation/validate_csv
    type: File?
    doc: CSV with validation scores

  - id: phasediff_score_csv
    outputSource:
      - select_best_delay_cal/phasediff_score_csv
    type:
      - File?
    pickValue: the_only_non_null
    doc: |
        A CSV file containing the phasediff scores for each of the calibrators that were split out.

  - id: best_fits_image
    type:
      - File?
      - File[]?
    outputSource:
      - phaseup/best_fits_image
      - select_best_delay_cal/best_fits_image
    pickValue: first_non_null
    doc: Best calibration FITS image

  - id: best_h5parm
    type:
      - File?
      - File[]?
    outputSource:
      - phaseup/best_h5parm
      - select_best_delay_cal/best_h5parm
    pickValue: first_non_null
    doc: Best calibration HDF5 solutions

  - id: summary_files
    outputSource:
      - phaseup/summary_file
    type: File?
    doc: Pipeline summary statistics in JSON format.
