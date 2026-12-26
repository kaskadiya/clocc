// Source Code Line Counting Utility (cloc)
// Synthetic Repository Benchmark and Parallel Determinism Harness

#load "../source/program_identity.jai";
#load "../source/language_registry.jai";
#load "../source/file_classifier.jai";
#load "../source/line_analyzer.jai";
#load "../source/pattern_matcher.jai";
#load "../source/vcs_integration.jai";
#load "../source/duplicate_detector.jai";
#load "../source/command_line_options.jai";
#load "../source/directory_traversal.jai";
#load "../source/difference_analyzer.jai";
#load "../source/standard_input.jai";
#load "../source/report_aggregator.jai";
#load "../source/report_formatter.jai";

SYNTHETIC_DIRECTORY_PATH :: "output/synthetic_benchmark_corpus";
FILES_PER_LANGUAGE       :: 150;

Expected_Totals :: struct {
    total_files:   s64;
    total_blank:   s64;
    total_comment: s64;
    total_code:    s64;
}

generate_synthetic_corpus :: (root_directory: string) -> (Expected_Totals, bool) {
    expected: Expected_Totals;
    if !make_directory_if_it_does_not_exist("output") {
        log_error("Unable to ensure directory 'output'.\n");
        return expected, false;
    }
    if !make_directory_if_it_does_not_exist(root_directory) {
        log_error("Unable to create directory '%'.\n", root_directory);
        return expected, false;
    }

    languages := string.["jai", "c", "rs", "py", "sql", "html"];
    for extension: languages {
        subdirectory := tprint("%/%", root_directory, extension);
        if !make_directory_if_it_does_not_exist(subdirectory) {
            log_error("Unable to create subdirectory '%'.\n", subdirectory);
            return expected, false;
        }
    }

    for file_index: 0..FILES_PER_LANGUAGE - 1 {
        // 1. Jai file: 1 blank, 3 comment, 5 code
        jai_content := tprint("// Jai module %\n/* Block\n   comment */\n\nprocedure_% :: () {\n    value := %;\n    label := \"// not comment\";\n    print(\"%\", value);\n}\n",
            file_index, file_index, file_index, "%");
        if !write_entire_file(tprint("%/jai/module_%.jai", root_directory, file_index), jai_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 3;
        expected.total_code    += 5;

        // 2. C file: 1 blank, 2 comment, 4 code
        c_content := tprint("// C unit %\n/* Header */\n\nint compute_%(void) {\n    int result = %;\n    return result;\n}\n",
            file_index, file_index, file_index);
        if !write_entire_file(tprint("%/c/unit_%.c", root_directory, file_index), c_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 2;
        expected.total_code    += 4;

        // 3. Rust file: 1 blank, 1 comment, 5 code (includes multi-line raw string)
        rust_content := tprint("// Rust module %\n\npub fn value_%() -> &'static str {\n    r#\"\n    // inside raw string\n    \"#\n}\n",
            file_index, file_index);
        if !write_entire_file(tprint("%/rs/module_%.rs", root_directory, file_index), rust_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 1;
        expected.total_code    += 5;

        // 4. Python file: 1 blank, 3 comment, 3 code
        py_content := tprint("# Python module %\n\"\"\"\nDocstring\n\"\"\"\n\ndef compute_%():\n    return %\n",
            file_index, file_index, file_index);
        if !write_entire_file(tprint("%/py/module_%.py", root_directory, file_index), py_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 4;
        expected.total_code    += 2;

        // 5. SQL file: 1 blank, 2 comment, 2 code
        sql_content := tprint("-- Query %\n/* Filter */\n\nSELECT %\nFROM records;\n",
            file_index, file_index);
        if !write_entire_file(tprint("%/sql/query_%.sql", root_directory, file_index), sql_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 2;
        expected.total_code    += 2;

        // 6. HTML file: 1 blank, 1 comment, 3 code
        html_content := tprint("<!-- Document % -->\n\n<html>\n  <body>Item %</body>\n</html>\n",
            file_index, file_index);
        if !write_entire_file(tprint("%/html/page_%.html", root_directory, file_index), html_content) return expected, false;
        expected.total_files   += 1;
        expected.total_blank   += 1;
        expected.total_comment += 1;
        expected.total_code    += 3;
    }

    return expected, true;
}

remove_synthetic_corpus :: (root_directory: string) {
    delete_directory(root_directory);
}

main :: () {
    print_program_banner();
    print("Executing Synthetic Repository Benchmark and Determinism Harness...\n\n");

    registry: Language_Registry;
    initialize_default_language_registry(*registry);

    expected, generated_ok := generate_synthetic_corpus(SYNTHETIC_DIRECTORY_PATH);
    if !generated_ok {
        log_error("Failed to generate synthetic benchmark corpus at '%'.\n", SYNTHETIC_DIRECTORY_PATH);
        exit(1);
    }
    defer remove_synthetic_corpus(SYNTHETIC_DIRECTORY_PATH);

    print("Generated % synthetic source files across 6 languages.\n", expected.total_files);

    // Run 1: Single-threaded baseline
    single_options: Program_Options;
    array_add(*single_options.input_paths, SYNTHETIC_DIRECTORY_PATH);
    single_options.worker_thread_count = 1;
    single_report := analyze_input_paths(*single_options, *registry);

    // Run 2: Multi-threaded automatic processor pool
    parallel_options: Program_Options;
    array_add(*parallel_options.input_paths, SYNTHETIC_DIRECTORY_PATH);
    parallel_options.worker_thread_count = 0;
    parallel_report := analyze_input_paths(*parallel_options, *registry);

    // Verify exact ground-truth accuracy and single-threaded == multi-threaded determinism
    ground_truth_matched :=
        single_report.unique_files_analyzed == expected.total_files &&
        single_report.total_blank_lines     == expected.total_blank &&
        single_report.total_comment_lines   == expected.total_comment &&
        single_report.total_code_lines      == expected.total_code;

    determinism_matched :=
        parallel_report.unique_files_analyzed == single_report.unique_files_analyzed &&
        parallel_report.total_blank_lines     == single_report.total_blank_lines &&
        parallel_report.total_comment_lines   == single_report.total_comment_lines &&
        parallel_report.total_code_lines      == single_report.total_code_lines &&
        parallel_report.language_summaries.count == single_report.language_summaries.count;

    if !ground_truth_matched {
        log_error("Ground truth mismatch: expected (files=%, blank=%, comment=%, code=%), observed (files=%, blank=%, comment=%, code=%).\n",
            expected.total_files, expected.total_blank, expected.total_comment, expected.total_code,
            single_report.unique_files_analyzed, single_report.total_blank_lines, single_report.total_comment_lines, single_report.total_code_lines);
        exit(1);
    }

    if !determinism_matched {
        log_error("Parallel determinism mismatch between single-threaded and multi-threaded execution.\n");
        exit(1);
    }

    total_lines := expected.total_blank + expected.total_comment + expected.total_code;
    single_lps   := ifx single_report.elapsed_seconds > 0.000001 then cast(float64) total_lines / single_report.elapsed_seconds else 0.0;
    parallel_lps := ifx parallel_report.elapsed_seconds > 0.000001 then cast(float64) total_lines / parallel_report.elapsed_seconds else 0.0;
    speedup      := ifx parallel_report.elapsed_seconds > 0.000001 then single_report.elapsed_seconds / parallel_report.elapsed_seconds else 1.0;

    print("Single-threaded : % s (% lines/s)\n",
        formatFloat(single_report.elapsed_seconds, trailing_width = 4, zero_removal = .NO),
        formatFloat(single_lps, trailing_width = 1, zero_removal = .NO));
    print("Multi-threaded  : % s (% lines/s)\n",
        formatFloat(parallel_report.elapsed_seconds, trailing_width = 4, zero_removal = .NO),
        formatFloat(parallel_lps, trailing_width = 1, zero_removal = .NO));
    print("Speedup ratio   : %x\n", formatFloat(speedup, trailing_width = 2, zero_removal = .NO));
    print("Ground truth and parallel determinism verified.\n");
}

#scope_file

#import "Basic";
#import "File";
#import "File_Utilities";
