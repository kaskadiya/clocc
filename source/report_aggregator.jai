// Source Code Line Counting Utility (cloc)
// Saved Report Aggregation Engine (--sum-reports)

skip_json_whitespace :: (text: string, cursor: *s64) {
    while cursor.* < text.count {
        character := text[cursor.*];
        if character == #char " " || character == #char "\t" || character == #char "\n" || character == #char "\r" {
            cursor.* += 1;
        } else {
            break;
        }
    }
}

parse_json_string_literal :: (text: string, cursor: *s64) -> (value: string, success: bool) {
    skip_json_whitespace(text, cursor);
    if cursor.* >= text.count || text[cursor.*] != #char "\"" {
        return "", false;
    }
    cursor.* += 1;

    builder: String_Builder;
    while cursor.* < text.count {
        character := text[cursor.*];
        if character == #char "\"" {
            cursor.* += 1;
            return builder_to_string(*builder), true;
        }
        if character == #char "\\" && cursor.* + 1 < text.count {
            cursor.* += 1;
            escaped := text[cursor.*];
            if escaped == {
                case #char "\""; append(*builder, "\"");
                case #char "\\"; append(*builder, "\\");
                case #char "/";  append(*builder, "/");
                case #char "n";  append(*builder, "\n");
                case #char "r";  append(*builder, "\r");
                case #char "t";  append(*builder, "\t");
                case;            append(*builder, escaped);
            }
            cursor.* += 1;
            continue;
        }
        append(*builder, character);
        cursor.* += 1;
    }

    reset(*builder);
    return "", false;
}

parse_json_integer_value :: (text: string, cursor: *s64) -> (value: s64, success: bool) {
    skip_json_whitespace(text, cursor);
    start := cursor.*;
    if cursor.* < text.count && text[cursor.*] == #char "-" {
        cursor.* += 1;
    }
    while cursor.* < text.count && text[cursor.*] >= #char "0" && text[cursor.*] <= #char "9" {
        cursor.* += 1;
    }
    if cursor.* == start {
        return 0, false;
    }
    numeric_slice := slice(text, start, cursor.* - start);
    parsed_value, ok := string_to_int(numeric_slice);
    return parsed_value, ok;
}

skip_json_value :: (text: string, cursor: *s64) -> bool {
    skip_json_whitespace(text, cursor);
    if cursor.* >= text.count return false;

    character := text[cursor.*];
    if character == #char "\"" {
        value, ok := parse_json_string_literal(text, cursor);
        free(value);
        return ok;
    }

    if character == #char "{" {
        depth := 0;
        in_string := false;
        while cursor.* < text.count {
            current := text[cursor.*];
            if in_string {
                if current == #char "\\" {
                    cursor.* += 2;
                    continue;
                }
                if current == #char "\"" in_string = false;
            } else {
                if current == #char "\"" {
                    in_string = true;
                } else if current == #char "{" {
                    depth += 1;
                } else if current == #char "}" {
                    depth -= 1;
                    if depth == 0 {
                        cursor.* += 1;
                        return true;
                    }
                }
            }
            cursor.* += 1;
        }
        return false;
    }

    if character == #char "[" {
        depth := 0;
        in_string := false;
        while cursor.* < text.count {
            current := text[cursor.*];
            if in_string {
                if current == #char "\\" {
                    cursor.* += 2;
                    continue;
                }
                if current == #char "\"" in_string = false;
            } else {
                if current == #char "\"" {
                    in_string = true;
                } else if current == #char "[" {
                    depth += 1;
                } else if current == #char "]" {
                    depth -= 1;
                    if depth == 0 {
                        cursor.* += 1;
                        return true;
                    }
                }
            }
            cursor.* += 1;
        }
        return false;
    }

    while cursor.* < text.count {
        current := text[cursor.*];
        if current == #char "," || current == #char "}" || current == #char "]" ||
           current == #char " " || current == #char "\n" || current == #char "\r" || current == #char "\t" {
            break;
        }
        cursor.* += 1;
    }
    return true;
}

parse_language_summary_object :: (text: string, cursor: *s64) -> (summary: Language_Summary_Record, valid: bool) {
    summary: Language_Summary_Record;
    skip_json_whitespace(text, cursor);
    if cursor.* >= text.count || text[cursor.*] != #char "{" {
        return summary, false;
    }
    cursor.* += 1;

    saw_metrics := false;
    while cursor.* < text.count {
        skip_json_whitespace(text, cursor);
        if cursor.* < text.count && text[cursor.*] == #char "}" {
            cursor.* += 1;
            return summary, saw_metrics;
        }

        field_name, key_ok := parse_json_string_literal(text, cursor);
        if !key_ok return summary, false;
        defer free(field_name);

        skip_json_whitespace(text, cursor);
        if cursor.* >= text.count || text[cursor.*] != #char ":" return summary, false;
        cursor.* += 1;

        if field_name == "nFiles" {
            value, num_ok := parse_json_integer_value(text, cursor);
            if !num_ok return summary, false;
            summary.file_count = value;
            saw_metrics = true;
        } else if field_name == "blank" {
            value, num_ok := parse_json_integer_value(text, cursor);
            if !num_ok return summary, false;
            summary.blank_line_count = value;
            saw_metrics = true;
        } else if field_name == "comment" {
            value, num_ok := parse_json_integer_value(text, cursor);
            if !num_ok return summary, false;
            summary.comment_line_count = value;
            saw_metrics = true;
        } else if field_name == "code" {
            value, num_ok := parse_json_integer_value(text, cursor);
            if !num_ok return summary, false;
            summary.code_line_count = value;
            saw_metrics = true;
        } else {
            if !skip_json_value(text, cursor) return summary, false;
        }

        skip_json_whitespace(text, cursor);
        if cursor.* < text.count && text[cursor.*] == #char "," {
            cursor.* += 1;
        }
    }

    return summary, false;
}

accumulate_json_report_content :: (
    content: string,
    aggregated: *Analysis_Report,
    language_index_table: *Table(string, s64)
) -> bool {
    cursor: s64 = 0;
    skip_json_whitespace(content, *cursor);
    if cursor >= content.count || content[cursor] != #char "{" {
        return false;
    }
    cursor += 1;

    while cursor < content.count {
        skip_json_whitespace(content, *cursor);
        if cursor < content.count && content[cursor] == #char "}" {
            return true;
        }

        top_level_key, key_ok := parse_json_string_literal(content, *cursor);
        if !key_ok return false;

        skip_json_whitespace(content, *cursor);
        if cursor >= content.count || content[cursor] != #char ":" {
            free(top_level_key);
            return false;
        }
        cursor += 1;

        if top_level_key == "header" || top_level_key == "SUM" {
            free(top_level_key);
            if !skip_json_value(content, *cursor) return false;
        } else {
            parsed_summary, obj_ok := parse_language_summary_object(content, *cursor);
            if !obj_ok {
                free(top_level_key);
                return false;
            }

            existing_index, found := table_find(language_index_table, top_level_key);
            if !found {
                new_index := aggregated.language_summaries.count;
                parsed_summary.language_name = top_level_key;
                array_add(*aggregated.language_summaries, parsed_summary);
                table_set(language_index_table, top_level_key, new_index);
            } else {
                free(top_level_key);
                existing := *aggregated.language_summaries[existing_index];
                existing.file_count         += parsed_summary.file_count;
                existing.blank_line_count   += parsed_summary.blank_line_count;
                existing.comment_line_count += parsed_summary.comment_line_count;
                existing.code_line_count    += parsed_summary.code_line_count;
            }

            aggregated.unique_files_analyzed += parsed_summary.file_count;
            aggregated.total_blank_lines     += parsed_summary.blank_line_count;
            aggregated.total_comment_lines   += parsed_summary.comment_line_count;
            aggregated.total_code_lines      += parsed_summary.code_line_count;
        }

        skip_json_whitespace(content, *cursor);
        if cursor < content.count && content[cursor] == #char "," {
            cursor += 1;
        }
    }

    return true;
}

aggregate_saved_json_reports :: (report_paths: [] string, sort_criterion: Sort_Criterion) -> (Analysis_Report, bool) {
    start_time := current_time_monotonic();

    aggregated: Analysis_Report;
    language_index_table: Table(string, s64);
    init(*language_index_table, 64);
    defer deinit(*language_index_table);

    for report_path: report_paths {
        content, read_ok := read_entire_file(report_path, log_errors = false);
        if !read_ok {
            log_error("Unable to read saved report file '%'.\n", report_path);
            return aggregated, false;
        }
        defer free(content);

        if !accumulate_json_report_content(content, *aggregated, *language_index_table) {
            log_error("Failed to parse JSON report structure in '%'.\n", report_path);
            return aggregated, false;
        }
    }

    sort_language_summaries(aggregated.language_summaries, sort_criterion);
    aggregated.elapsed_seconds = to_float64_seconds(current_time_monotonic() - start_time);
    return aggregated, true;
}

#scope_file

#import "Basic";
#import "File";
#import "Hash_Table";
#import "String";
