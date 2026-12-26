// Source Code Line Counting Utility (cloc)
// Differential Source Code Line Counting Engine (--diff)

Difference_Metrics :: struct {
    same_files:     s64;
    modified_files: s64;
    added_files:    s64;
    removed_files:  s64;

    same_blank:     s64;
    modified_blank: s64;
    added_blank:    s64;
    removed_blank:  s64;

    same_comment:     s64;
    modified_comment: s64;
    added_comment:    s64;
    removed_comment:  s64;

    same_code:     s64;
    modified_code: s64;
    added_code:    s64;
    removed_code:  s64;
}

Language_Difference_Record :: struct {
    language_name: string;
    metrics:       Difference_Metrics;
}

File_Difference_Record :: struct {
    relative_path: string;
    language_name: string;
    metrics:       Difference_Metrics;
}

Difference_Report :: struct {
    source_path_a:        string;
    source_path_b:        string;
    elapsed_seconds:      float64;
    language_differences: [..] Language_Difference_Record;
    file_differences:     [..] File_Difference_Record;
    total_metrics:        Difference_Metrics;
}

accumulate_difference_metrics :: (destination: *Difference_Metrics, addition: Difference_Metrics) {
    destination.same_files     += addition.same_files;
    destination.modified_files += addition.modified_files;
    destination.added_files    += addition.added_files;
    destination.removed_files  += addition.removed_files;

    destination.same_blank     += addition.same_blank;
    destination.modified_blank += addition.modified_blank;
    destination.added_blank    += addition.added_blank;
    destination.removed_blank  += addition.removed_blank;

    destination.same_comment     += addition.same_comment;
    destination.modified_comment += addition.modified_comment;
    destination.added_comment    += addition.added_comment;
    destination.removed_comment  += addition.removed_comment;

    destination.same_code     += addition.same_code;
    destination.modified_code += addition.modified_code;
    destination.added_code    += addition.added_code;
    destination.removed_code  += addition.removed_code;
}

get_or_create_language_difference :: (
    report: *Difference_Report,
    index_table: *Table(string, s64),
    language_name: string
) -> *Difference_Metrics {
    existing_index, found := table_find(index_table, language_name);
    if found {
        return *report.language_differences[existing_index].metrics;
    }

    new_index := report.language_differences.count;
    record: Language_Difference_Record;
    record.language_name = language_name;
    array_add(*report.language_differences, record);
    table_set(index_table, language_name, new_index);
    return *report.language_differences[new_index].metrics;
}

derive_comparison_key :: (root_path: string, file_path: string, root_is_directory: bool) -> string {
    if !root_is_directory {
        return extract_file_basename(file_path);
    }
    relative := compute_relative_subpath(root_path, file_path);
    return normalize_path_separators(relative);
}

compare_line_metric_deltas :: (
    record_a: File_Analysis_Record,
    record_b: File_Analysis_Record
) -> Difference_Metrics {
    delta: Difference_Metrics;

    if compare_content_signatures(record_a.content_signature, record_b.content_signature) {
        delta.same_files   = 1;
        delta.same_blank   = record_a.blank_line_count;
        delta.same_comment = record_a.comment_line_count;
        delta.same_code    = record_a.code_line_count;
        return delta;
    }

    delta.modified_files = 1;

    // Blank lines
    if record_b.blank_line_count >= record_a.blank_line_count {
        delta.same_blank  = record_a.blank_line_count;
        delta.added_blank = record_b.blank_line_count - record_a.blank_line_count;
    } else {
        delta.same_blank    = record_b.blank_line_count;
        delta.removed_blank = record_a.blank_line_count - record_b.blank_line_count;
    }

    // Comment lines
    if record_b.comment_line_count >= record_a.comment_line_count {
        delta.same_comment  = record_a.comment_line_count;
        delta.added_comment = record_b.comment_line_count - record_a.comment_line_count;
    } else {
        delta.same_comment    = record_b.comment_line_count;
        delta.removed_comment = record_a.comment_line_count - record_b.comment_line_count;
    }

    // Code lines: compute line-level intersection using file contents when readable
    content_a, ok_a := read_entire_file(record_a.file_path, log_errors = false);
    content_b, ok_b := read_entire_file(record_b.file_path, log_errors = false);
    if ok_a && ok_b {
        defer free(content_a);
        defer free(content_b);

        line_frequencies: Table(u64, s64);
        init(*line_frequencies, 256);
        defer deinit(*line_frequencies);

        total_nonblank_a: s64 = 0;
        cursor_a: s64 = 0;
        while cursor_a < content_a.count {
            start := cursor_a;
            while cursor_a < content_a.count && content_a[cursor_a] != #char "\n" && content_a[cursor_a] != #char "\r" {
                cursor_a += 1;
            }
            line := slice(content_a, start, cursor_a - start);
            if cursor_a < content_a.count && content_a[cursor_a] == #char "\r" cursor_a += 1;
            if cursor_a < content_a.count && content_a[cursor_a] == #char "\n" cursor_a += 1;

            if !is_blank_line(line) {
                total_nonblank_a += 1;
                line_hash := compute_content_signature(line).fnv1a_digest;
                current_count, found := table_find(*line_frequencies, line_hash);
                table_set(*line_frequencies, line_hash, ifx found then current_count + 1 else 1);
            }
        }

        matched_nonblank: s64 = 0;
        total_nonblank_b: s64 = 0;
        cursor_b: s64 = 0;
        while cursor_b < content_b.count {
            start := cursor_b;
            while cursor_b < content_b.count && content_b[cursor_b] != #char "\n" && content_b[cursor_b] != #char "\r" {
                cursor_b += 1;
            }
            line := slice(content_b, start, cursor_b - start);
            if cursor_b < content_b.count && content_b[cursor_b] == #char "\r" cursor_b += 1;
            if cursor_b < content_b.count && content_b[cursor_b] == #char "\n" cursor_b += 1;

            if !is_blank_line(line) {
                total_nonblank_b += 1;
                line_hash := compute_content_signature(line).fnv1a_digest;
                remaining_count, found := table_find(*line_frequencies, line_hash);
                if found && remaining_count > 0 {
                    matched_nonblank += 1;
                    table_set(*line_frequencies, line_hash, remaining_count - 1);
                }
            }
        }

        same_code_estimate := min(matched_nonblank, min(record_a.code_line_count, record_b.code_line_count));
        unmatched_a := max(cast(s64) 0, record_a.code_line_count - same_code_estimate);
        unmatched_b := max(cast(s64) 0, record_b.code_line_count - same_code_estimate);
        modified_estimate := min(unmatched_a, unmatched_b);

        delta.same_code     = same_code_estimate;
        delta.modified_code = modified_estimate;
        delta.removed_code  = unmatched_a - modified_estimate;
        delta.added_code    = unmatched_b - modified_estimate;
        return delta;
    }

    if ok_a free(content_a);
    if ok_b free(content_b);

    // Fallback delta if content could not be re-read
    if record_b.code_line_count >= record_a.code_line_count {
        delta.same_code  = record_a.code_line_count;
        delta.added_code = record_b.code_line_count - record_a.code_line_count;
    } else {
        delta.same_code    = record_b.code_line_count;
        delta.removed_code = record_a.code_line_count - record_b.code_line_count;
    }

    return delta;
}

compare_language_differences :: (left: Language_Difference_Record, right: Language_Difference_Record) -> s64 {
    left_activity  := left.metrics.added_code + left.metrics.removed_code + left.metrics.modified_code;
    right_activity := right.metrics.added_code + right.metrics.removed_code + right.metrics.modified_code;
    if left_activity != right_activity return right_activity - left_activity;
    return compare_strings(left.language_name, right.language_name);
}

compare_file_differences :: (left: File_Difference_Record, right: File_Difference_Record) -> s64 {
    left_activity  := left.metrics.added_code + left.metrics.removed_code + left.metrics.modified_code;
    right_activity := right.metrics.added_code + right.metrics.removed_code + right.metrics.modified_code;
    if left_activity != right_activity return right_activity - left_activity;
    return compare_strings(left.relative_path, right.relative_path);
}

compute_difference_report :: (options: *Program_Options, registry: *Language_Registry) -> Difference_Report {
    start_time := current_time_monotonic();

    diff_report: Difference_Report;
    diff_report.source_path_a = options.diff_source_a;
    diff_report.source_path_b = options.diff_source_b;

    options_a := options.*;
    paths_a: [..] string;
    array_add(*paths_a, options.diff_source_a);
    options_a.input_paths = paths_a;

    options_b := options.*;
    paths_b: [..] string;
    array_add(*paths_b, options.diff_source_b);
    options_b.input_paths = paths_b;

    report_a := analyze_input_paths(*options_a, registry, retain_file_records = true);
    report_b := analyze_input_paths(*options_b, registry, retain_file_records = true);

    a_is_dir, _ := is_directory(options.diff_source_a);
    b_is_dir, _ := is_directory(options.diff_source_b);

    records_a_by_key: Table(string, File_Analysis_Record);
    records_b_by_key: Table(string, File_Analysis_Record);
    init(*records_a_by_key, max(cast(s64) 32, report_a.file_records.count * 2));
    init(*records_b_by_key, max(cast(s64) 32, report_b.file_records.count * 2));
    defer deinit(*records_a_by_key);
    defer deinit(*records_b_by_key);

    for record: report_a.file_records {
        key := ifx (!a_is_dir && !b_is_dir)
            then "SINGLE_FILE_COMPARISON"
            else copy_string(derive_comparison_key(options.diff_source_a, record.file_path, a_is_dir));
        table_set(*records_a_by_key, key, record);
    }

    for record: report_b.file_records {
        key := ifx (!a_is_dir && !b_is_dir)
            then "SINGLE_FILE_COMPARISON"
            else copy_string(derive_comparison_key(options.diff_source_b, record.file_path, b_is_dir));
        table_set(*records_b_by_key, key, record);
    }

    language_index_table: Table(string, s64);
    init(*language_index_table, 64);
    defer deinit(*language_index_table);

    retain_file_diffs := options.report_by_file || options.report_by_file_and_language;

    // Process all files present in A (either removed or matched in B)
    for record_a, key: records_a_by_key {
        record_b, found_in_b := table_find(*records_b_by_key, key);
        if !found_in_b {
            delta: Difference_Metrics;
            delta.removed_files   = 1;
            delta.removed_blank   = record_a.blank_line_count;
            delta.removed_comment = record_a.comment_line_count;
            delta.removed_code    = record_a.code_line_count;

            lang_metrics := get_or_create_language_difference(*diff_report, *language_index_table, record_a.language_name);
            accumulate_difference_metrics(lang_metrics, delta);
            accumulate_difference_metrics(*diff_report.total_metrics, delta);

            if retain_file_diffs {
                file_diff: File_Difference_Record;
                file_diff.relative_path = copy_string(key);
                file_diff.language_name = record_a.language_name;
                file_diff.metrics       = delta;
                array_add(*diff_report.file_differences, file_diff);
            }
        } else {
            delta := compare_line_metric_deltas(record_a, record_b);
            lang_metrics := get_or_create_language_difference(*diff_report, *language_index_table, record_b.language_name);
            accumulate_difference_metrics(lang_metrics, delta);
            accumulate_difference_metrics(*diff_report.total_metrics, delta);

            if retain_file_diffs {
                file_diff: File_Difference_Record;
                file_diff.relative_path = copy_string(key);
                file_diff.language_name = record_b.language_name;
                file_diff.metrics       = delta;
                array_add(*diff_report.file_differences, file_diff);
            }
        }
    }

    // Process files present only in B (added)
    for record_b, key: records_b_by_key {
        if !table_contains(*records_a_by_key, key) {
            delta: Difference_Metrics;
            delta.added_files   = 1;
            delta.added_blank   = record_b.blank_line_count;
            delta.added_comment = record_b.comment_line_count;
            delta.added_code    = record_b.code_line_count;

            lang_metrics := get_or_create_language_difference(*diff_report, *language_index_table, record_b.language_name);
            accumulate_difference_metrics(lang_metrics, delta);
            accumulate_difference_metrics(*diff_report.total_metrics, delta);

            if retain_file_diffs {
                file_diff: File_Difference_Record;
                file_diff.relative_path = copy_string(key);
                file_diff.language_name = record_b.language_name;
                file_diff.metrics       = delta;
                array_add(*diff_report.file_differences, file_diff);
            }
        }
    }

    quick_sort(diff_report.language_differences, compare_language_differences);
    quick_sort(diff_report.file_differences, compare_file_differences);

    elapsed_apollo := current_time_monotonic() - start_time;
    diff_report.elapsed_seconds = to_float64_seconds(elapsed_apollo);

    return diff_report;
}

#scope_file

#import "Basic";
#import "File";
#import "File_Utilities";
#import "Hash_Table";
#import "Sort";
#import "String";
