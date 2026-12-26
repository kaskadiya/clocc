// Source Code Line Counting Utility (cloc)
// Main Program Entry Point

#load "program_identity.jai";
#load "language_registry.jai";
#load "file_classifier.jai";
#load "line_analyzer.jai";
#load "pattern_matcher.jai";
#load "vcs_integration.jai";
#load "duplicate_detector.jai";
#load "command_line_options.jai";
#load "directory_traversal.jai";
#load "difference_analyzer.jai";
#load "standard_input.jai";
#load "report_aggregator.jai";
#load "report_formatter.jai";

main :: () {
    registry: Language_Registry;
    initialize_default_language_registry(*registry);

    arguments := get_command_line_arguments();
    options, parse_success := parse_command_line_arguments(arguments, *registry);
    if !parse_success {
        exit(1);
    }

    if options.read_language_def_path.count > 0 {
        if !load_language_definitions_file(*registry, options.read_language_def_path) {
            exit(1);
        }
    }

    if options.write_language_def_path.count > 0 {
        definitions_content := format_language_definitions_file(*registry);
        if !write_entire_file(options.write_language_def_path, definitions_content) {
            log_error("Failed to write language definitions to '%'.\n", options.write_language_def_path);
            exit(1);
        }
        return;
    }

    if options.display_help {
        print_usage_specification();
        return;
    }

    if options.display_version {
        print_version_information();
        return;
    }

    if options.display_supported_languages {
        languages_output := format_supported_languages_table(*registry);
        write_string(languages_output);
        return;
    }

    if options.diff_mode {
        diff_report := compute_difference_report(*options, *registry);
        formatted_diff := format_difference_report(*diff_report, *options);
        if options.report_output_path.count > 0 {
            if !write_entire_file(options.report_output_path, formatted_diff) {
                log_error("Failed to write difference report to '%'.\n", options.report_output_path);
                exit(1);
            }
        } else {
            write_string(formatted_diff);
        }
        return;
    }

    if options.sum_reports_mode {
        aggregated_report, sum_ok := aggregate_saved_json_reports(options.input_paths, options.sort_criterion);
        if !sum_ok {
            exit(1);
        }
        formatted_sum := format_analysis_report(*aggregated_report, *options);
        if options.report_output_path.count > 0 {
            if !write_entire_file(options.report_output_path, formatted_sum) {
                log_error("Failed to write aggregated report to '%'.\n", options.report_output_path);
                exit(1);
            }
        } else {
            write_string(formatted_sum);
        }
        return;
    }

    if options.stdin_virtual_filename.count > 0 {
        stdin_content, read_ok := read_standard_input();
        if !read_ok {
            log_error("Failed to read source content from standard input.\n");
            exit(1);
        }
        defer free(stdin_content);

        stdin_report := analyze_standard_input(*options, *registry, options.stdin_virtual_filename, stdin_content);
        formatted_stdin := format_analysis_report(*stdin_report, *options);
        if options.report_output_path.count > 0 {
            if !write_entire_file(options.report_output_path, formatted_stdin) {
                log_error("Failed to write analysis report to '%'.\n", options.report_output_path);
                exit(1);
            }
        } else {
            write_string(formatted_stdin);
        }
        return;
    }

    report := analyze_input_paths(*options, *registry);

    if options.ignored_output_path.count > 0 {
        ignored_text := format_ignored_files_report(*report);
        if !write_entire_file(options.ignored_output_path, ignored_text) {
            log_error("Failed to write ignored files report to '%'.\n", options.ignored_output_path);
            exit(1);
        }
    }

    formatted_report := format_analysis_report(*report, *options);
    if options.report_output_path.count > 0 {
        if !write_entire_file(options.report_output_path, formatted_report) {
            log_error("Failed to write analysis report to '%'.\n", options.report_output_path);
            exit(1);
        }
    } else {
        write_string(formatted_report);
    }
}

#scope_file

#import "Basic";
#import "File";
