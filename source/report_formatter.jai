// Source Code Line Counting Utility (cloc)
// Report Formatting Engine (ASCII Table, JSON, CSV, XML, Markdown)

TABLE_HORIZONTAL_RULE :: "-------------------------------------------------------------------------------";

append_repeated_character :: (builder: *String_Builder, character: u8, count: s64) {
    for 0..count - 1 {
        append(builder, character);
    }
}

append_left_aligned :: (builder: *String_Builder, text: string, width: s64) {
    append(builder, text);
    if text.count < width {
        append_repeated_character(builder, #char " ", width - text.count);
    }
}

append_right_aligned_integer :: (builder: *String_Builder, value: s64, width: s64) {
    formatted := tprint("%", value);
    if formatted.count < width {
        append_repeated_character(builder, #char " ", width - formatted.count);
    }
    append(builder, formatted);
}

append_right_aligned_text :: (builder: *String_Builder, text: string, width: s64) {
    if text.count < width {
        append_repeated_character(builder, #char " ", width - text.count);
    }
    append(builder, text);
}

append_json_escaped_string :: (builder: *String_Builder, text: string) {
    append(builder, "\"");
    for index: 0..text.count - 1 {
        character := text[index];
        if character == {
            case #char "\""; append(builder, "\\\"");
            case #char "\\"; append(builder, "\\\\");
            case #char "\n"; append(builder, "\\n");
            case #char "\r"; append(builder, "\\r");
            case #char "\t"; append(builder, "\\t");
            case;
                if character < 0x20 {
                    print_to_builder(builder, "\\u%", formatInt(character, base = 16, minimum_digits = 4));
                } else {
                    append(builder, character);
                }
        }
    }
    append(builder, "\"");
}

append_csv_escaped_field :: (builder: *String_Builder, text: string) {
    requires_quoting := false;
    for index: 0..text.count - 1 {
        character := text[index];
        if character == #char "," || character == #char "\"" || character == #char "\n" || character == #char "\r" {
            requires_quoting = true;
            break;
        }
    }

    if !requires_quoting {
        append(builder, text);
        return;
    }

    append(builder, "\"");
    for index: 0..text.count - 1 {
        character := text[index];
        if character == #char "\"" {
            append(builder, "\"\"");
        } else {
            append(builder, character);
        }
    }
    append(builder, "\"");
}

append_xml_escaped_string :: (builder: *String_Builder, text: string) {
    for index: 0..text.count - 1 {
        character := text[index];
        if character == {
            case #char "&";  append(builder, "&amp;");
            case #char "<";  append(builder, "&lt;");
            case #char ">";  append(builder, "&gt;");
            case #char "\""; append(builder, "&quot;");
            case #char "'";  append(builder, "&apos;");
            case;            append(builder, character);
        }
    }
}

compute_percentage_metric :: (blank: s64, comment: s64, code: s64, basis: Percentage_Basis) -> s64 {
    if basis == {
        case .CODE;              return code;
        case .CODE_AND_COMMENTS; return code + comment;
        case .CODE_AND_BLANK;    return code + blank;
        case .ALL_LINES;         return code + comment + blank;
        case;                    return code;
    }
}

append_language_summary_table :: (builder: *String_Builder, report: *Analysis_Report, options: *Program_Options) {
    name_column_width: s64 = 27;
    for summary: report.language_summaries {
        if summary.language_name.count + 2 > name_column_width {
            name_column_width = summary.language_name.count + 2;
        }
    }

    include_percent := options.percentage_basis != .NONE;
    numeric_column_width: s64 = 13;
    total_width := name_column_width + numeric_column_width * (ifx include_percent then 5 else 4);

    total_basis := compute_percentage_metric(
        report.total_blank_lines,
        report.total_comment_lines,
        report.total_code_lines,
        options.percentage_basis
    );

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    append_left_aligned(builder, "Language", name_column_width);
    append_right_aligned_text(builder, "files", numeric_column_width);
    append_right_aligned_text(builder, "blank", numeric_column_width);
    append_right_aligned_text(builder, "comment", numeric_column_width);
    append_right_aligned_text(builder, "code", numeric_column_width);
    if include_percent {
        append_right_aligned_text(builder, "percent", numeric_column_width);
    }
    append(builder, "\n");

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    for summary: report.language_summaries {
        append_left_aligned(builder, summary.language_name, name_column_width);
        append_right_aligned_integer(builder, summary.file_count, numeric_column_width);
        append_right_aligned_integer(builder, summary.blank_line_count, numeric_column_width);
        append_right_aligned_integer(builder, summary.comment_line_count, numeric_column_width);
        append_right_aligned_integer(builder, summary.code_line_count, numeric_column_width);
        if include_percent {
            summary_basis := compute_percentage_metric(
                summary.blank_line_count,
                summary.comment_line_count,
                summary.code_line_count,
                options.percentage_basis
            );
            percentage: float64 = ifx total_basis > 0
                then (cast(float64) summary_basis * 100.0) / cast(float64) total_basis
                else 0.0;
            percent_text := tprint("%\%", formatFloat(percentage, trailing_width = 2, zero_removal = .NO));
            append_right_aligned_text(builder, percent_text, numeric_column_width);
        }
        append(builder, "\n");
    }

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    append_left_aligned(builder, "SUM:", name_column_width);
    append_right_aligned_integer(builder, report.unique_files_analyzed, numeric_column_width);
    append_right_aligned_integer(builder, report.total_blank_lines, numeric_column_width);
    append_right_aligned_integer(builder, report.total_comment_lines, numeric_column_width);
    append_right_aligned_integer(builder, report.total_code_lines, numeric_column_width);
    if include_percent {
        append_right_aligned_text(builder, "100.00%", numeric_column_width);
    }
    append(builder, "\n");

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");
}

append_file_detail_table :: (builder: *String_Builder, report: *Analysis_Report) {
    path_column_width: s64 = 40;
    for record: report.file_records {
        if record.file_path.count + 2 > path_column_width {
            path_column_width = record.file_path.count + 2;
        }
    }

    numeric_column_width: s64 = 13;
    total_width := path_column_width + numeric_column_width * 3;

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    append_left_aligned(builder, "File", path_column_width);
    append_right_aligned_text(builder, "blank", numeric_column_width);
    append_right_aligned_text(builder, "comment", numeric_column_width);
    append_right_aligned_text(builder, "code", numeric_column_width);
    append(builder, "\n");

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    for record: report.file_records {
        append_left_aligned(builder, record.file_path, path_column_width);
        append_right_aligned_integer(builder, record.blank_line_count, numeric_column_width);
        append_right_aligned_integer(builder, record.comment_line_count, numeric_column_width);
        append_right_aligned_integer(builder, record.code_line_count, numeric_column_width);
        append(builder, "\n");
    }

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");

    append_left_aligned(builder, "SUM:", path_column_width);
    append_right_aligned_integer(builder, report.total_blank_lines, numeric_column_width);
    append_right_aligned_integer(builder, report.total_comment_lines, numeric_column_width);
    append_right_aligned_integer(builder, report.total_code_lines, numeric_column_width);
    append(builder, "\n");

    append_repeated_character(builder, #char "-", total_width);
    append(builder, "\n");
}

format_table_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;

    if !options.quiet_mode {
        files_per_second: float64 = 0.0;
        lines_per_second: float64 = 0.0;
        total_lines := report.total_blank_lines + report.total_comment_lines + report.total_code_lines;
        if report.elapsed_seconds > 0.000001 {
            files_per_second = cast(float64) report.unique_files_analyzed / report.elapsed_seconds;
            lines_per_second = cast(float64) total_lines / report.elapsed_seconds;
        }

        print_to_builder(*builder, "% v%  T=% s (% files/s, % lines/s)\n",
            PROGRAM_NAME,
            PROGRAM_VERSION,
            formatFloat(report.elapsed_seconds, trailing_width = 2, zero_removal = .NO),
            formatFloat(files_per_second, trailing_width = 1, zero_removal = .NO),
            formatFloat(lines_per_second, trailing_width = 1, zero_removal = .NO)
        );
    }

    if options.report_by_file_and_language {
        append_language_summary_table(*builder, report, options);
        append(*builder, "\n");
        append_file_detail_table(*builder, report);
    } else if options.report_by_file {
        append_file_detail_table(*builder, report);
    } else {
        append_language_summary_table(*builder, report, options);
    }

    return builder_to_string(*builder);
}

format_json_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;
    total_lines := report.total_blank_lines + report.total_comment_lines + report.total_code_lines;

    append(*builder, "{\n");
    append(*builder, "  \"header\": {\n");
    append(*builder, "    \"program\": ");
    append_json_escaped_string(*builder, PROGRAM_NAME);
    append(*builder, ",\n");
    append(*builder, "    \"version\": ");
    append_json_escaped_string(*builder, PROGRAM_VERSION);
    append(*builder, ",\n");
    print_to_builder(*builder, "    \"elapsed_seconds\": %,\n", formatFloat(report.elapsed_seconds, trailing_width = 6, zero_removal = .NO));
    print_to_builder(*builder, "    \"n_files\": %,\n", report.unique_files_analyzed);
    print_to_builder(*builder, "    \"n_lines\": %\n", total_lines);
    append(*builder, "  },\n");

    if options.report_by_file && !options.report_by_file_and_language {
        for record: report.file_records {
            append(*builder, "  ");
            append_json_escaped_string(*builder, record.file_path);
            append(*builder, ": {\n");
            print_to_builder(*builder, "    \"blank\": %,\n", record.blank_line_count);
            print_to_builder(*builder, "    \"comment\": %,\n", record.comment_line_count);
            print_to_builder(*builder, "    \"code\": %,\n", record.code_line_count);
            append(*builder, "    \"language\": ");
            append_json_escaped_string(*builder, record.language_name);
            append(*builder, "\n  },\n");
        }
    } else {
        for summary: report.language_summaries {
            append(*builder, "  ");
            append_json_escaped_string(*builder, summary.language_name);
            append(*builder, ": {\n");
            print_to_builder(*builder, "    \"nFiles\": %,\n", summary.file_count);
            print_to_builder(*builder, "    \"blank\": %,\n", summary.blank_line_count);
            print_to_builder(*builder, "    \"comment\": %,\n", summary.comment_line_count);
            print_to_builder(*builder, "    \"code\": %\n", summary.code_line_count);
            append(*builder, "  },\n");
        }
    }

    append(*builder, "  \"SUM\": {\n");
    print_to_builder(*builder, "    \"nFiles\": %,\n", report.unique_files_analyzed);
    print_to_builder(*builder, "    \"blank\": %,\n", report.total_blank_lines);
    print_to_builder(*builder, "    \"comment\": %,\n", report.total_comment_lines);
    print_to_builder(*builder, "    \"code\": %\n", report.total_code_lines);
    append(*builder, "  }\n");
    append(*builder, "}\n");

    return builder_to_string(*builder);
}

format_csv_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;

    if options.report_by_file && !options.report_by_file_and_language {
        append(*builder, "language,filename,blank,comment,code\n");
        for record: report.file_records {
            append_csv_escaped_field(*builder, record.language_name);
            append(*builder, ",");
            append_csv_escaped_field(*builder, record.file_path);
            print_to_builder(*builder, ",%,%,%\n", record.blank_line_count, record.comment_line_count, record.code_line_count);
        }
        print_to_builder(*builder, "SUM,,%,%,%\n", report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
    } else {
        append(*builder, "files,language,blank,comment,code\n");
        for summary: report.language_summaries {
            print_to_builder(*builder, "%,", summary.file_count);
            append_csv_escaped_field(*builder, summary.language_name);
            print_to_builder(*builder, ",%,%,%\n", summary.blank_line_count, summary.comment_line_count, summary.code_line_count);
        }
        print_to_builder(*builder, "%,SUM,%,%,%\n", report.unique_files_analyzed, report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
    }

    return builder_to_string(*builder);
}

format_xml_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;
    total_lines := report.total_blank_lines + report.total_comment_lines + report.total_code_lines;

    append(*builder, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
    append(*builder, "<results>\n");
    append(*builder, "  <header>\n");
    append(*builder, "    <program>");
    append_xml_escaped_string(*builder, PROGRAM_NAME);
    append(*builder, "</program>\n");
    append(*builder, "    <version>");
    append_xml_escaped_string(*builder, PROGRAM_VERSION);
    append(*builder, "</version>\n");
    print_to_builder(*builder, "    <elapsed_seconds>%</elapsed_seconds>\n", formatFloat(report.elapsed_seconds, trailing_width = 6, zero_removal = .NO));
    print_to_builder(*builder, "    <n_files>%</n_files>\n", report.unique_files_analyzed);
    print_to_builder(*builder, "    <n_lines>%</n_lines>\n", total_lines);
    append(*builder, "  </header>\n");

    if options.report_by_file && !options.report_by_file_and_language {
        append(*builder, "  <files>\n");
        for record: report.file_records {
            append(*builder, "    <file name=\"");
            append_xml_escaped_string(*builder, record.file_path);
            append(*builder, "\" blank=\"");
            print_to_builder(*builder, "%\" comment=\"%\" code=\"%\" language=\"",
                record.blank_line_count, record.comment_line_count, record.code_line_count);
            append_xml_escaped_string(*builder, record.language_name);
            append(*builder, "\" />\n");
        }
        print_to_builder(*builder, "    <total blank=\"%\" comment=\"%\" code=\"%\" />\n",
            report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
        append(*builder, "  </files>\n");
    } else {
        append(*builder, "  <languages>\n");
        for summary: report.language_summaries {
            append(*builder, "    <language name=\"");
            append_xml_escaped_string(*builder, summary.language_name);
            print_to_builder(*builder, "\" files_count=\"%\" blank=\"%\" comment=\"%\" code=\"%\" />\n",
                summary.file_count, summary.blank_line_count, summary.comment_line_count, summary.code_line_count);
        }
        print_to_builder(*builder, "    <total sum_files=\"%\" blank=\"%\" comment=\"%\" code=\"%\" />\n",
            report.unique_files_analyzed, report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
        append(*builder, "  </languages>\n");
    }

    append(*builder, "</results>\n");
    return builder_to_string(*builder);
}

format_markdown_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;

    if options.report_by_file && !options.report_by_file_and_language {
        append(*builder, "| File | blank | comment | code |\n");
        append(*builder, "| :--- | ---: | ---: | ---: |\n");
        for record: report.file_records {
            print_to_builder(*builder, "| % | % | % | % |\n",
                record.file_path, record.blank_line_count, record.comment_line_count, record.code_line_count);
        }
        print_to_builder(*builder, "| **SUM:** | **%** | **%** | **%** |\n",
            report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
    } else {
        append(*builder, "| Language | files | blank | comment | code |\n");
        append(*builder, "| :--- | ---: | ---: | ---: | ---: |\n");
        for summary: report.language_summaries {
            print_to_builder(*builder, "| % | % | % | % | % |\n",
                summary.language_name, summary.file_count, summary.blank_line_count, summary.comment_line_count, summary.code_line_count);
        }
        print_to_builder(*builder, "| **SUM:** | **%** | **%** | **%** | **%** |\n",
            report.unique_files_analyzed, report.total_blank_lines, report.total_comment_lines, report.total_code_lines);
    }

    return builder_to_string(*builder);
}

format_yaml_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;
    total_lines := report.total_blank_lines + report.total_comment_lines + report.total_code_lines;

    append(*builder, "---\n");
    append(*builder, "header:\n");
    print_to_builder(*builder, "  program: %\n", PROGRAM_NAME);
    print_to_builder(*builder, "  version: %\n", PROGRAM_VERSION);
    print_to_builder(*builder, "  elapsed_seconds: %\n", formatFloat(report.elapsed_seconds, trailing_width = 6, zero_removal = .NO));
    print_to_builder(*builder, "  n_files: %\n", report.unique_files_analyzed);
    print_to_builder(*builder, "  n_lines: %\n", total_lines);

    if options.report_by_file && !options.report_by_file_and_language {
        for record: report.file_records {
            print_to_builder(*builder, "'%':\n", record.file_path);
            print_to_builder(*builder, "  blank: %\n", record.blank_line_count);
            print_to_builder(*builder, "  comment: %\n", record.comment_line_count);
            print_to_builder(*builder, "  code: %\n", record.code_line_count);
            print_to_builder(*builder, "  language: %\n", record.language_name);
        }
    } else {
        for summary: report.language_summaries {
            print_to_builder(*builder, "'%':\n", summary.language_name);
            print_to_builder(*builder, "  nFiles: %\n", summary.file_count);
            print_to_builder(*builder, "  blank: %\n", summary.blank_line_count);
            print_to_builder(*builder, "  comment: %\n", summary.comment_line_count);
            print_to_builder(*builder, "  code: %\n", summary.code_line_count);
        }
    }

    append(*builder, "SUM:\n");
    print_to_builder(*builder, "  nFiles: %\n", report.unique_files_analyzed);
    print_to_builder(*builder, "  blank: %\n", report.total_blank_lines);
    print_to_builder(*builder, "  comment: %\n", report.total_comment_lines);
    print_to_builder(*builder, "  code: %\n", report.total_code_lines);

    return builder_to_string(*builder);
}

append_sql_escaped_string :: (builder: *String_Builder, text: string) {
    append(builder, "'");
    for index: 0..text.count - 1 {
        character := text[index];
        if character == #char "'" {
            append(builder, "''");
        } else {
            append(builder, character);
        }
    }
    append(builder, "'");
}

format_sql_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    builder: String_Builder;
    append(*builder, "-- Source Code Line Counting Utility SQL Export\n");
    append(*builder, "CREATE TABLE language_summary (\n");
    append(*builder, "  language TEXT NOT NULL,\n");
    append(*builder, "  files    INTEGER NOT NULL,\n");
    append(*builder, "  blank    INTEGER NOT NULL,\n");
    append(*builder, "  comment  INTEGER NOT NULL,\n");
    append(*builder, "  code     INTEGER NOT NULL\n");
    append(*builder, ");\n");

    for summary: report.language_summaries {
        append(*builder, "INSERT INTO language_summary (language, files, blank, comment, code) VALUES (");
        append_sql_escaped_string(*builder, summary.language_name);
        print_to_builder(*builder, ", %, %, %, %);\n",
            summary.file_count, summary.blank_line_count, summary.comment_line_count, summary.code_line_count);
    }

    return builder_to_string(*builder);
}

format_analysis_report :: (report: *Analysis_Report, options: *Program_Options) -> string {
    if options.output_format == {
        case .TABLE;    return format_table_report(report, options);
        case .JSON;     return format_json_report(report, options);
        case .CSV;      return format_csv_report(report, options);
        case .XML;      return format_xml_report(report, options);
        case .MARKDOWN; return format_markdown_report(report, options);
        case .YAML;     return format_yaml_report(report, options);
        case .SQL;      return format_sql_report(report, options);
    }
    return format_table_report(report, options);
}

append_difference_block_rows :: (builder: *String_Builder, label: string, metrics: Difference_Metrics, name_width: s64, num_width: s64) {
    append_left_aligned(builder, label, name_width);
    append(builder, "\n");

    append_left_aligned(builder, "  same", name_width);
    append_right_aligned_integer(builder, metrics.same_files, num_width);
    append_right_aligned_integer(builder, metrics.same_blank, num_width);
    append_right_aligned_integer(builder, metrics.same_comment, num_width);
    append_right_aligned_integer(builder, metrics.same_code, num_width);
    append(builder, "\n");

    append_left_aligned(builder, "  modified", name_width);
    append_right_aligned_integer(builder, metrics.modified_files, num_width);
    append_right_aligned_integer(builder, metrics.modified_blank, num_width);
    append_right_aligned_integer(builder, metrics.modified_comment, num_width);
    append_right_aligned_integer(builder, metrics.modified_code, num_width);
    append(builder, "\n");

    append_left_aligned(builder, "  added", name_width);
    append_right_aligned_integer(builder, metrics.added_files, num_width);
    append_right_aligned_integer(builder, metrics.added_blank, num_width);
    append_right_aligned_integer(builder, metrics.added_comment, num_width);
    append_right_aligned_integer(builder, metrics.added_code, num_width);
    append(builder, "\n");

    append_left_aligned(builder, "  removed", name_width);
    append_right_aligned_integer(builder, metrics.removed_files, num_width);
    append_right_aligned_integer(builder, metrics.removed_blank, num_width);
    append_right_aligned_integer(builder, metrics.removed_comment, num_width);
    append_right_aligned_integer(builder, metrics.removed_code, num_width);
    append(builder, "\n");
}

format_difference_report :: (report: *Difference_Report, options: *Program_Options) -> string {
    builder: String_Builder;

    if options.output_format == .JSON {
        append(*builder, "{\n");
        append(*builder, "  \"header\": {\n");
        append(*builder, "    \"program\": ");
        append_json_escaped_string(*builder, PROGRAM_NAME);
        append(*builder, ",\n");
        append(*builder, "    \"source_a\": ");
        append_json_escaped_string(*builder, report.source_path_a);
        append(*builder, ",\n");
        append(*builder, "    \"source_b\": ");
        append_json_escaped_string(*builder, report.source_path_b);
        append(*builder, ",\n");
        print_to_builder(*builder, "    \"elapsed_seconds\": %\n", formatFloat(report.elapsed_seconds, trailing_width = 6, zero_removal = .NO));
        append(*builder, "  },\n");

        for entry: report.language_differences {
            append(*builder, "  ");
            append_json_escaped_string(*builder, entry.language_name);
            append(*builder, ": {\n");
            print_to_builder(*builder, "    \"same\":     {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
                entry.metrics.same_files, entry.metrics.same_blank, entry.metrics.same_comment, entry.metrics.same_code);
            print_to_builder(*builder, "    \"modified\": {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
                entry.metrics.modified_files, entry.metrics.modified_blank, entry.metrics.modified_comment, entry.metrics.modified_code);
            print_to_builder(*builder, "    \"added\":    {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
                entry.metrics.added_files, entry.metrics.added_blank, entry.metrics.added_comment, entry.metrics.added_code);
            print_to_builder(*builder, "    \"removed\":  {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %}\n",
                entry.metrics.removed_files, entry.metrics.removed_blank, entry.metrics.removed_comment, entry.metrics.removed_code);
            append(*builder, "  },\n");
        }

        append(*builder, "  \"SUM\": {\n");
        print_to_builder(*builder, "    \"same\":     {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
            report.total_metrics.same_files, report.total_metrics.same_blank, report.total_metrics.same_comment, report.total_metrics.same_code);
        print_to_builder(*builder, "    \"modified\": {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
            report.total_metrics.modified_files, report.total_metrics.modified_blank, report.total_metrics.modified_comment, report.total_metrics.modified_code);
        print_to_builder(*builder, "    \"added\":    {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %},\n",
            report.total_metrics.added_files, report.total_metrics.added_blank, report.total_metrics.added_comment, report.total_metrics.added_code);
        print_to_builder(*builder, "    \"removed\":  {\"nFiles\": %, \"blank\": %, \"comment\": %, \"code\": %}\n",
            report.total_metrics.removed_files, report.total_metrics.removed_blank, report.total_metrics.removed_comment, report.total_metrics.removed_code);
        append(*builder, "  }\n}\n");
        return builder_to_string(*builder);
    }

    if !options.quiet_mode {
        print_to_builder(*builder, "% v% --diff (% vs %)  T=% s\n",
            PROGRAM_NAME,
            PROGRAM_VERSION,
            report.source_path_a,
            report.source_path_b,
            formatFloat(report.elapsed_seconds, trailing_width = 2, zero_removal = .NO)
        );
    }

    name_width: s64 = 27;
    if options.report_by_file {
        name_width = 40;
        for entry: report.file_differences {
            if entry.relative_path.count + 2 > name_width {
                name_width = entry.relative_path.count + 2;
            }
        }
    }
    num_width:  s64 = 13;
    total_width := name_width + num_width * 4;

    append_repeated_character(*builder, #char "-", total_width);
    append(*builder, "\n");
    append_left_aligned(*builder, ifx options.report_by_file then "File" else "Language", name_width);
    append_right_aligned_text(*builder, "files", num_width);
    append_right_aligned_text(*builder, "blank", num_width);
    append_right_aligned_text(*builder, "comment", num_width);
    append_right_aligned_text(*builder, "code", num_width);
    append(*builder, "\n");
    append_repeated_character(*builder, #char "-", total_width);
    append(*builder, "\n");

    if options.report_by_file {
        for entry: report.file_differences {
            append_difference_block_rows(*builder, entry.relative_path, entry.metrics, name_width, num_width);
        }
    } else {
        for entry: report.language_differences {
            append_difference_block_rows(*builder, entry.language_name, entry.metrics, name_width, num_width);
        }
    }

    append_repeated_character(*builder, #char "-", total_width);
    append(*builder, "\n");
    append_difference_block_rows(*builder, "SUM:", report.total_metrics, name_width, num_width);
    append_repeated_character(*builder, #char "-", total_width);
    append(*builder, "\n");

    return builder_to_string(*builder);
}

format_supported_languages_table :: (registry: *Language_Registry) -> string {
    builder: String_Builder;
    print_to_builder(*builder, "% — Supported Language Specifications (% languages)\n\n",
        PROGRAM_NAME, registry.specifications.count);

    for specification: registry.specifications {
        append_left_aligned(*builder, specification.canonical_name, 26);
        append(*builder, "(");
        first_item := true;
        for extension: specification.file_extensions {
            if !first_item append(*builder, ", ");
            print_to_builder(*builder, ".%", extension);
            first_item = false;
        }
        for filename: specification.exact_filenames {
            if !first_item append(*builder, ", ");
            append(*builder, filename);
            first_item = false;
        }
        append(*builder, ")\n");
    }

    return builder_to_string(*builder);
}

format_ignored_files_report :: (report: *Analysis_Report) -> string {
    builder: String_Builder;
    for entry: report.ignored_records {
        print_to_builder(*builder, "%: %\n", entry.file_path, entry.reason);
    }
    return builder_to_string(*builder);
}

#scope_file

#import "Basic";
#import "String";
