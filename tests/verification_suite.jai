// Source Code Line Counting Utility (cloc)
// Automated Verification Test Suite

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

Verification_Counters :: struct {
    passed_count: s64;
    failed_count: s64;
}

verify_condition :: (counters: *Verification_Counters, condition: bool, test_description: string) {
    if condition {
        counters.passed_count += 1;
    } else {
        counters.failed_count += 1;
        print("[FAILED] %\n", test_description);
    }
}

verify_metrics :: (
    counters: *Verification_Counters,
    actual: Line_Count_Metrics,
    expected_blank: s64,
    expected_comment: s64,
    expected_code: s64,
    test_description: string
) {
    matched := actual.blank_line_count == expected_blank &&
               actual.comment_line_count == expected_comment &&
               actual.code_line_count == expected_code;
    if matched {
        counters.passed_count += 1;
    } else {
        counters.failed_count += 1;
        print("[FAILED] % — expected (blank=%, comment=%, code=%), observed (blank=%, comment=%, code=%)\n",
            test_description,
            expected_blank, expected_comment, expected_code,
            actual.blank_line_count, actual.comment_line_count, actual.code_line_count
        );
    }
}

run_language_classification_tests :: (counters: *Verification_Counters, registry: *Language_Registry) {
    jai_index, jai_classified := classify_file_language(registry, "source/main.jai", "");
    verify_condition(counters, jai_classified && registry.specifications[jai_index].canonical_name == "Jai",
        "Classify .jai file as Jai");

    makefile_index, makefile_classified := classify_file_language(registry, "project/Makefile", "");
    verify_condition(counters, makefile_classified && registry.specifications[makefile_index].canonical_name == "Makefile",
        "Classify exact filename Makefile");

    cmake_index, cmake_classified := classify_file_language(registry, "CMakeLists.txt", "");
    verify_condition(counters, cmake_classified && registry.specifications[cmake_index].canonical_name == "CMake",
        "Classify exact filename CMakeLists.txt");

    shebang_index, shebang_classified := classify_file_language(registry, "scripts/deploy_tool", "#!/usr/bin/env python3\nprint('ok')\n");
    verify_condition(counters, shebang_classified && registry.specifications[shebang_index].canonical_name == "Python",
        "Classify extensionless file via env python3 shebang");

    shell_index, shell_classified := classify_file_language(registry, "scripts/configure", "#!/bin/bash\necho ready\n");
    verify_condition(counters, shell_classified && registry.specifications[shell_index].canonical_name == "Bourne Shell",
        "Classify extensionless file via /bin/bash shebang");

    unknown_index, unknown_classified := classify_file_language(registry, "notes/document.unknownext", "plain text");
    verify_condition(counters, !unknown_classified && unknown_index == -1,
        "Reject unrecognized extension without shebang");

    verify_condition(counters, is_binary_content("ELF\x00binary"),
        "Detect binary content containing NUL byte");
    verify_condition(counters, !is_binary_content("int main() { return 0; }\n"),
        "Accept plain ASCII source text as non-binary");
}

run_line_analysis_tests :: (counters: *Verification_Counters, registry: *Language_Registry) {
    // 1. Jai with single-line, nested block comments, strings containing comment markers, and blank lines
    jai_index, _ := find_language_index_by_name(registry, "Jai");
    jai_specification := *registry.specifications[jai_index];

    jai_sample := #string DONE
// Header comment

/* Outer block comment
   /* Nested block comment */
   Still inside outer block comment
*/
main :: () {
    message := "http://example.com /* not a comment */"; // trailing comment
    escaped := "quote \" // still inside string";
    print("%\n", message);
}
DONE;
    verify_metrics(counters, analyze_source_content(jai_sample, jai_specification), 1, 5, 5,
        "Jai nested block comments, strings with comment delimiters, and trailing comments");

    // 2. CRLF line endings and UTF-8 BOM
    c_index, _ := find_language_index_by_name(registry, "C");
    c_specification := *registry.specifications[c_index];
    bom_crlf_sample := "\xEF\xBB\xBF// Comment\r\n\r\nint value = 1;\r\n";
    verify_metrics(counters, analyze_source_content(bom_crlf_sample, c_specification), 1, 1, 1,
        "UTF-8 BOM and CRLF line endings");

    // 3. Blank line inside block comment is counted as blank
    block_with_blank := "/*\nline one\n\nline two\n*/\nint x = 0;\n";
    verify_metrics(counters, analyze_source_content(block_with_blank, c_specification), 1, 4, 1,
        "Blank line inside block comment counted as blank");

    // 4. Python hash comments and triple-quoted docstrings
    python_index, _ := find_language_index_by_name(registry, "Python");
    python_specification := *registry.specifications[python_index];
    python_sample := #string DONE
# Module comment
"""
Module documentation string
"""
def compute(value):
    text = """not a comment"""
    return value + 1
DONE;
    verify_metrics(counters, analyze_source_content(python_sample, python_specification), 0, 4, 3,
        "Python hash comments, docstrings, and inline triple-quoted string literals");

    // 5. HTML block comments
    html_index, _ := find_language_index_by_name(registry, "HTML");
    html_specification := *registry.specifications[html_index];
    html_sample := "<!-- Header -->\n<html>\n  <body>Hello</body>\n</html>\n";
    verify_metrics(counters, analyze_source_content(html_sample, html_specification), 0, 1, 3,
        "HTML block comment and markup lines");

    // 6. SQL single-line and block comments
    sql_index, _ := find_language_index_by_name(registry, "SQL");
    sql_specification := *registry.specifications[sql_index];
    sql_sample := "-- Query\n/* Multi\n   line */\nSELECT '--not comment' FROM records;\n";
    verify_metrics(counters, analyze_source_content(sql_sample, sql_specification), 0, 3, 1,
        "SQL comments and string literal containing comment prefix");

    // 7. Empty content
    verify_metrics(counters, analyze_source_content("", c_specification), 0, 0, 0,
        "Empty file yields zero metrics");

    // 8. Jai #string heredoc containing comment delimiters
    jai_heredoc_sample := #string END_SAMPLE
// Leading comment
template := #string INNER
// This is inside a heredoc string, not a comment
/* Neither is this */
INNER;
return template;
END_SAMPLE;
    verify_metrics(counters, analyze_source_content(jai_heredoc_sample, jai_specification), 0, 1, 5,
        "Jai #string heredoc protects embedded comment delimiters as code");

    // 9. Rust multi-line raw string literal
    rust_index, _ := find_language_index_by_name(registry, "Rust");
    rust_specification := *registry.specifications[rust_index];
    rust_raw_sample := "// Header\nlet text = r#\"\n// not a comment\n/* not a block comment */\n\"#;\n";
    verify_metrics(counters, analyze_source_content(rust_raw_sample, rust_specification), 0, 1, 4,
        "Rust multi-line raw string literal protects embedded comment delimiters as code");

    // 10. C# multi-line verbatim string literal
    csharp_index, _ := find_language_index_by_name(registry, "C#");
    csharp_specification := *registry.specifications[csharp_index];
    csharp_verbatim_sample := "// Header\nvar path = @\"\n// not a comment\n\"\"quoted\"\"\n\";\n";
    verify_metrics(counters, analyze_source_content(csharp_verbatim_sample, csharp_specification), 0, 1, 4,
        "C# multi-line verbatim string literal protects embedded comment delimiters as code");

    // 11. Fortran fixed-form column-1 comments
    fortran_index, _ := find_language_index_by_name(registry, "Fortran");
    fortran_specification := *registry.specifications[fortran_index];
    fortran_sample := "C Fixed column comment\n* Asterisk column comment\n      INTEGER VALUE ! inline comment\n      VALUE = 42\n";
    verify_metrics(counters, analyze_source_content(fortran_sample, fortran_specification), 0, 2, 2,
        "Fortran fixed-form column-1 comments and inline exclamation comments");

    // 12. COBOL column-7 comments
    cobol_index, _ := find_language_index_by_name(registry, "COBOL");
    cobol_specification := *registry.specifications[cobol_index];
    cobol_sample := "000100* Column seven comment\n000200/ Column seven page-eject comment\n000300 DISPLAY 'READY'.\n";
    verify_metrics(counters, analyze_source_content(cobol_sample, cobol_specification), 0, 2, 1,
        "COBOL column-7 asterisk and slash comments");

    // 13. Lean nested block comments
    lean_index, _ := find_language_index_by_name(registry, "Lean");
    lean_specification := *registry.specifications[lean_index];
    lean_sample := "/- outer\n  /- nested -/\n  still outer -/\ndef answer : Nat := 42\n";
    verify_metrics(counters, analyze_source_content(lean_sample, lean_specification), 0, 3, 1,
        "Lean nested block comments");
}

run_pattern_and_gitignore_tests :: (counters: *Verification_Counters) {
    verify_condition(counters, match_wildcard_pattern("*.jai", "main.jai"),
        "Wildcard suffix match");
    verify_condition(counters, match_wildcard_pattern("test_[0-9].c", "test_4.c"),
        "Character class range match");
    verify_condition(counters, !match_wildcard_pattern("test_[0-9].c", "test_a.c"),
        "Character class range rejection");
    verify_condition(counters, matches_filter_pattern("analyzer", "source/line_analyzer.jai"),
        "Substring path filter match");

    rule_set: Gitignore_Rule_Set;
    parse_gitignore_content(*rule_set, "# Comment\n*.log\n!important.log\nbuild/\n");
    verify_condition(counters, is_ignored_by_gitignore(*rule_set, "debug.log", false),
        "Gitignore matches wildcard extension");
    verify_condition(counters, !is_ignored_by_gitignore(*rule_set, "important.log", false),
        "Gitignore negation rule re-includes matching file");
    verify_condition(counters, is_ignored_by_gitignore(*rule_set, "build", true),
        "Gitignore directory-only rule matches directory");
    verify_condition(counters, !is_ignored_by_gitignore(*rule_set, "build", false),
        "Gitignore directory-only rule does not match regular file");
}

run_duplicate_detection_tests :: (counters: *Verification_Counters) {
    detector: Duplicate_Detector;
    initialize_duplicate_detector(*detector);
    defer deinitialize_duplicate_detector(*detector);

    first_is_duplicate, first_original := record_or_detect_duplicate(*detector, "alpha.c", "int main() { return 0; }\n");
    verify_condition(counters, !first_is_duplicate && first_original == "",
        "First occurrence of content is recorded as unique");

    second_is_duplicate, second_original := record_or_detect_duplicate(*detector, "beta.c", "int main() { return 0; }\n");
    verify_condition(counters, second_is_duplicate && second_original == "alpha.c",
        "Identical content is detected as duplicate of original file");

    third_is_duplicate, third_original := record_or_detect_duplicate(*detector, "gamma.c", "int main() { return 1; }\n");
    verify_condition(counters, !third_is_duplicate && third_original == "",
        "Distinct content is recorded as unique");
}

run_report_formatter_tests :: (counters: *Verification_Counters) {
    report: Analysis_Report;
    report.unique_files_analyzed = 2;
    report.total_blank_lines     = 10;
    report.total_comment_lines   = 20;
    report.total_code_lines      = 100;
    report.elapsed_seconds       = 0.05;
    array_add(*report.language_summaries, .{
        language_name      = "Jai",
        file_count         = 2,
        blank_line_count   = 10,
        comment_line_count = 20,
        code_line_count    = 100,
    });

    options: Program_Options;
    options.output_format = .JSON;
    json_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(json_output, "\"program\": \"cloc\"") &&
                               contains(json_output, "\"Jai\"") &&
                               contains(json_output, "\"code\": 100"),
        "JSON report contains program header, language summary, and code count");

    options.output_format = .CSV;
    csv_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(csv_output, "files,language,blank,comment,code") &&
                               contains(csv_output, "2,Jai,10,20,100"),
        "CSV report contains header and language row");

    options.output_format = .XML;
    xml_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(xml_output, "<program>cloc</program>") &&
                               contains(xml_output, "name=\"Jai\""),
        "XML report contains program element and language attribute");

    options.output_format = .MARKDOWN;
    markdown_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(markdown_output, "| Language | files | blank | comment | code |") &&
                               contains(markdown_output, "| Jai | 2 | 10 | 20 | 100 |"),
        "Markdown report contains formatted table header and row");

    options.output_format = .YAML;
    yaml_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(yaml_output, "program: cloc") &&
                               contains(yaml_output, "'Jai':"),
        "YAML report contains program header and language mapping");

    options.output_format = .SQL;
    sql_output := format_analysis_report(*report, *options);
    verify_condition(counters, contains(sql_output, "CREATE TABLE language_summary") &&
                               contains(sql_output, "INSERT INTO language_summary") &&
                               contains(sql_output, "'Jai', 2, 10, 20, 100"),
        "SQL report contains DDL and INSERT statements");

    options.output_format = .TABLE;
    options.percentage_basis = .CODE;
    percent_table := format_analysis_report(*report, *options);
    verify_condition(counters, contains(percent_table, "percent") && contains(percent_table, "100.00%"),
        "Table report includes percentage column when --by-percent is set");
}

main :: () {
    print_program_banner();
    print("Executing Automated Verification Suite...\n\n");

    registry: Language_Registry;
    initialize_default_language_registry(*registry);

    counters: Verification_Counters;
    run_language_classification_tests(*counters, *registry);
    run_line_analysis_tests(*counters, *registry);
    run_pattern_and_gitignore_tests(*counters);
    run_duplicate_detection_tests(*counters);
    run_report_formatter_tests(*counters);

    definitions_text := format_language_definitions_file(*registry);
    verify_condition(*counters, contains(definitions_text, "[Jai]") && contains(definitions_text, "[Lean]"),
        "Language definitions serializer exports built-in specifications");

    // Verify standard input analysis
    stdin_options: Program_Options;
    stdin_report := analyze_standard_input(*stdin_options, *registry, "virtual_module.jai", "// comment\n\nmain :: () {}\n");
    verify_condition(*counters, stdin_report.unique_files_analyzed == 1 &&
                                stdin_report.total_blank_lines == 1 &&
                                stdin_report.total_comment_lines == 1 &&
                                stdin_report.total_code_lines == 1,
        "Standard input virtual filename classification and line counting");

    // Verify JSON report aggregation (--sum-reports core engine)
    json_a := "{\n  \"header\": {\"n_files\": 1},\n  \"Jai\": {\"nFiles\": 2, \"blank\": 5, \"comment\": 10, \"code\": 50},\n  \"SUM\": {\"nFiles\": 2}\n}\n";
    json_b := "{\n  \"header\": {\"n_files\": 1},\n  \"Jai\": {\"nFiles\": 3, \"blank\": 7, \"comment\": 4, \"code\": 80},\n  \"C\": {\"nFiles\": 1, \"blank\": 2, \"comment\": 3, \"code\": 20},\n  \"SUM\": {\"nFiles\": 4}\n}\n";
    aggregated: Analysis_Report;
    lang_table: Table(string, s64);
    init(*lang_table, 16);
    defer deinit(*lang_table);
    ok_a := accumulate_json_report_content(json_a, *aggregated, *lang_table);
    ok_b := accumulate_json_report_content(json_b, *aggregated, *lang_table);
    verify_condition(*counters, ok_a && ok_b &&
                                aggregated.unique_files_analyzed == 6 &&
                                aggregated.total_blank_lines == 14 &&
                                aggregated.total_comment_lines == 17 &&
                                aggregated.total_code_lines == 150 &&
                                aggregated.language_summaries.count == 2,
        "JSON report aggregation sums overlapping and distinct languages accurately");

    print("Verification complete: % passed, % failed.\n", counters.passed_count, counters.failed_count);
    if counters.failed_count > 0 {
        exit(1);
    }
}

#scope_file

#import "Basic";
#import "Hash_Table";
#import "String";
