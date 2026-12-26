// Source Code Line Counting Utility (cloc)
// Cross-Platform Standard Input Stream Reader

read_standard_input :: () -> (content: string, success: bool) {
    builder: String_Builder;
    init_string_builder(*builder);

    buffer: [16384] u8 = ---;

    #if OS == .WINDOWS {
        input_handle := GetStdHandle(STD_INPUT_HANDLE);
        if input_handle == null || input_handle == INVALID_HANDLE_VALUE {
            return "", false;
        }

        while true {
            bytes_read: u32 = 0;
            read_ok := ReadFile(input_handle, buffer.data, cast(u32) buffer.count, *bytes_read, null);
            if !read_ok {
                error_code := GetLastError();
                if error_code == ERROR_BROKEN_PIPE {
                    break;
                }
                reset(*builder);
                return "", false;
            }
            if bytes_read == 0 {
                break;
            }
            append(*builder, buffer.data, cast(s64) bytes_read);
        }
    } else {
        while true {
            bytes_read := read(0, buffer.data, cast(u64) buffer.count);
            if bytes_read < 0 {
                reset(*builder);
                return "", false;
            }
            if bytes_read == 0 {
                break;
            }
            append(*builder, buffer.data, cast(s64) bytes_read);
        }
    }

    return builder_to_string(*builder), true;
}

analyze_standard_input :: (
    options: *Program_Options,
    registry: *Language_Registry,
    virtual_filename: string,
    content: string
) -> Analysis_Report {
    start_time := current_time_monotonic();

    report: Analysis_Report;
    report.total_files_discovered = 1;

    if is_binary_content(content) {
        report.ignored_file_count = 1;
        report.elapsed_seconds = to_float64_seconds(current_time_monotonic() - start_time);
        return report;
    }

    language_index, recognized := classify_file_language(
        registry,
        virtual_filename,
        content,
        *options.forced_extension_languages,
        options.global_forced_language_index
    );

    if !recognized {
        report.ignored_file_count = 1;
        report.elapsed_seconds = to_float64_seconds(current_time_monotonic() - start_time);
        return report;
    }

    specification := *registry.specifications[language_index];
    metrics := analyze_source_content(content, specification);

    report.unique_files_analyzed = 1;
    report.total_blank_lines     = metrics.blank_line_count;
    report.total_comment_lines   = metrics.comment_line_count;
    report.total_code_lines      = metrics.code_line_count;

    summary: Language_Summary_Record;
    summary.language_name      = specification.canonical_name;
    summary.file_count         = 1;
    summary.blank_line_count   = metrics.blank_line_count;
    summary.comment_line_count = metrics.comment_line_count;
    summary.code_line_count    = metrics.code_line_count;
    array_add(*report.language_summaries, summary);

    if options.report_by_file || options.report_by_file_and_language {
        file_record: File_Analysis_Record;
        file_record.file_path          = copy_string(virtual_filename);
        file_record.language_name      = specification.canonical_name;
        file_record.blank_line_count   = metrics.blank_line_count;
        file_record.comment_line_count = metrics.comment_line_count;
        file_record.code_line_count    = metrics.code_line_count;
        file_record.content_signature  = compute_content_signature(content);
        array_add(*report.file_records, file_record);
    }

    report.elapsed_seconds = to_float64_seconds(current_time_monotonic() - start_time);
    return report;
}

#scope_file

#import "Basic";

#if OS == .WINDOWS {
    #import "Windows";
} else {
    #import "POSIX";
}
