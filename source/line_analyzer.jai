// Source Code Line Counting Utility (cloc)
// Physical Source Line and Comment Analysis Engine

Line_Count_Metrics :: struct {
    blank_line_count:   s64;
    comment_line_count: s64;
    code_line_count:    s64;
}

is_horizontal_whitespace :: inline (character: u8) -> bool {
    return character == #char " " || character == #char "\t" || character == 0x0B || character == 0x0C;
}

is_identifier_character :: inline (character: u8) -> bool {
    return (character >= #char "a" && character <= #char "z") ||
           (character >= #char "A" && character <= #char "Z") ||
           (character >= #char "0" && character <= #char "9") ||
           character == #char "_";
}

ascii_to_lower :: inline (character: u8) -> u8 {
    if character >= #char "A" && character <= #char "Z" {
        return character + (#char "a" - #char "A");
    }
    return character;
}

matches_sequence_at :: (line: string, start_index: s64, sequence: string, ignore_case: bool) -> bool {
    if sequence.count == 0 || start_index + sequence.count > line.count {
        return false;
    }

    if !ignore_case {
        for offset: 0..sequence.count - 1 {
            if line[start_index + offset] != sequence[offset] {
                return false;
            }
        }
        return true;
    }

    for offset: 0..sequence.count - 1 {
        if ascii_to_lower(line[start_index + offset]) != ascii_to_lower(sequence[offset]) {
            return false;
        }
    }
    return true;
}

is_blank_line :: (line: string) -> bool {
    for index: 0..line.count - 1 {
        if !is_horizontal_whitespace(line[index]) {
            return false;
        }
    }
    return true;
}

parse_jai_heredoc_delimiter :: (line: string, start_column: s64) -> (delimiter_name: string, next_column: s64, matched: bool) {
    if !matches_sequence_at(line, start_column, "#string", false) {
        return "", start_column, false;
    }

    cursor := start_column + 7;
    // Ensure "#string" is followed by whitespace or a comma modifier (e.g. #string,cr)
    if cursor < line.count && is_identifier_character(line[cursor]) {
        return "", start_column, false;
    }

    // Skip optional comma-separated modifiers such as ,cr or ,%
    while cursor < line.count && line[cursor] == #char "," {
        cursor += 1;
        while cursor < line.count && !is_horizontal_whitespace(line[cursor]) && line[cursor] != #char "," {
            cursor += 1;
        }
    }

    while cursor < line.count && is_horizontal_whitespace(line[cursor]) {
        cursor += 1;
    }

    identifier_start := cursor;
    while cursor < line.count && is_identifier_character(line[cursor]) {
        cursor += 1;
    }

    if cursor == identifier_start {
        return "", start_column, false;
    }

    return slice(line, identifier_start, cursor - identifier_start), cursor, true;
}

try_match_rust_raw_string_opening :: (line: string, start_column: s64) -> (hash_count: s64, next_column: s64, matched: bool) {
    if start_column >= line.count || line[start_column] != #char "r" {
        return 0, start_column, false;
    }

    // Avoid matching 'r' at the end of an identifier such as "var"
    if start_column > 0 && is_identifier_character(line[start_column - 1]) {
        return 0, start_column, false;
    }

    cursor := start_column + 1;
    hash_count: s64 = 0;
    while cursor < line.count && line[cursor] == #char "#" {
        hash_count += 1;
        cursor += 1;
    }

    if cursor < line.count && line[cursor] == #char "\"" {
        return hash_count, cursor + 1, true;
    }

    return 0, start_column, false;
}

is_fortran_fixed_column_comment :: (line: string) -> bool {
    if line.count == 0 return false;
    first_character := line[0];
    return first_character == #char "C" || first_character == #char "c" ||
           first_character == #char "*" || first_character == #char "d" || first_character == #char "D";
}

is_cobol_column_seven_comment :: (line: string) -> bool {
    if line.count <= 6 return false;
    indicator := line[6];
    return indicator == #char "*" || indicator == #char "/";
}

analyze_source_content :: (content: string, specification: *Language_Specification) -> Line_Count_Metrics {
    metrics: Line_Count_Metrics;
    if content.count == 0 {
        return metrics;
    }

    cursor: s64 = 0;

    // Skip UTF-8 Byte Order Mark if present.
    if content.count >= 3 && content[0] == 0xEF && content[1] == 0xBB && content[2] == 0xBF {
        cursor = 3;
    }

    active_block_comment_index:    s64 = -1;
    block_comment_nesting_depth:   s64 = 0;
    active_string_delimiter_index: s64 = -1;

    // Extended multi-line raw string states
    in_jai_heredoc:                bool = false;
    jai_heredoc_terminator:        string;
    in_rust_raw_string:            bool = false;
    rust_raw_string_hashes:        s64 = 0;
    in_csharp_verbatim_string:     bool = false;

    supports_jai_heredoc     := (specification.syntax_flags & .JAI_HEREDOC_STRINGS) != 0;
    supports_rust_raw        := (specification.syntax_flags & .RUST_RAW_STRINGS) != 0;
    supports_csharp_verbatim := (specification.syntax_flags & .CSHARP_VERBATIM_STRINGS) != 0;
    supports_fortran_column  := (specification.syntax_flags & .FORTRAN_FIXED_COLUMN_COMMENTS) != 0;
    supports_cobol_column    := (specification.syntax_flags & .COBOL_COLUMN_SEVEN_COMMENTS) != 0;

    while cursor < content.count {
        line_start := cursor;
        while cursor < content.count && content[cursor] != #char "\n" && content[cursor] != #char "\r" {
            cursor += 1;
        }

        line := slice(content, line_start, cursor - line_start);

        // Consume line ending sequence (\r\n, \n, or \r).
        if cursor < content.count {
            if content[cursor] == #char "\r" {
                cursor += 1;
                if cursor < content.count && content[cursor] == #char "\n" {
                    cursor += 1;
                }
            } else if content[cursor] == #char "\n" {
                cursor += 1;
            }
        }

        if is_blank_line(line) {
            metrics.blank_line_count += 1;
            continue;
        }

        // Handle Jai #string heredoc body lines.
        if in_jai_heredoc {
            trimmed_leading := trim_left(line);
            if begins_with(trimmed_leading, jai_heredoc_terminator) {
                after_index := jai_heredoc_terminator.count;
                if after_index == trimmed_leading.count || !is_identifier_character(trimmed_leading[after_index]) {
                    in_jai_heredoc = false;
                }
            }
            metrics.code_line_count += 1;
            continue;
        }

        // Column-sensitive legacy comment checks when outside block comments and raw strings.
        if block_comment_nesting_depth == 0 && !in_rust_raw_string && !in_csharp_verbatim_string {
            if supports_fortran_column && is_fortran_fixed_column_comment(line) {
                metrics.comment_line_count += 1;
                continue;
            }
            if supports_cobol_column && is_cobol_column_seven_comment(line) {
                metrics.comment_line_count += 1;
                continue;
            }
        }

        line_has_code    := false;
        line_has_comment := false;
        column: s64      = 0;

        while column < line.count {
            character := line[column];

            if in_rust_raw_string {
                line_has_code = true;
                if character == #char "\"" {
                    closing_hashes: s64 = 0;
                    probe := column + 1;
                    while closing_hashes < rust_raw_string_hashes && probe < line.count && line[probe] == #char "#" {
                        closing_hashes += 1;
                        probe += 1;
                    }
                    if closing_hashes == rust_raw_string_hashes {
                        in_rust_raw_string = false;
                        column = probe;
                        continue;
                    }
                }
                column += 1;
                continue;
            }

            if in_csharp_verbatim_string {
                line_has_code = true;
                if character == #char "\"" {
                    if column + 1 < line.count && line[column + 1] == #char "\"" {
                        // Escaped double quote inside C# verbatim string
                        column += 2;
                        continue;
                    }
                    in_csharp_verbatim_string = false;
                }
                column += 1;
                continue;
            }

            if block_comment_nesting_depth > 0 {
                line_has_comment = true;
                delimiter := specification.block_comments[active_block_comment_index];

                if delimiter.supports_nesting &&
                   matches_sequence_at(line, column, delimiter.opening_sequence, specification.ignore_case_in_comments) {
                    block_comment_nesting_depth += 1;
                    column += delimiter.opening_sequence.count;
                    continue;
                }

                if matches_sequence_at(line, column, delimiter.closing_sequence, specification.ignore_case_in_comments) {
                    block_comment_nesting_depth -= 1;
                    column += delimiter.closing_sequence.count;
                    if block_comment_nesting_depth == 0 {
                        active_block_comment_index = -1;
                    }
                    continue;
                }

                column += 1;
                continue;
            }

            if active_string_delimiter_index >= 0 {
                line_has_code = true;
                string_delimiter := specification.string_delimiters[active_string_delimiter_index];

                if string_delimiter.escape_character != 0 && character == string_delimiter.escape_character {
                    column += 2;
                    continue;
                }

                if character == string_delimiter.delimiter_character {
                    active_string_delimiter_index = -1;
                }

                column += 1;
                continue;
            }

            if is_horizontal_whitespace(character) {
                column += 1;
                continue;
            }

            // Check block comment opening sequences before string literals
            // so multi-character delimiters such as triple quotes are recognized properly.
            matched_block_comment := false;
            for block_delimiter, block_index: specification.block_comments {
                is_symmetric := block_delimiter.opening_sequence == block_delimiter.closing_sequence;
                if is_symmetric && line_has_code {
                    continue;
                }
                if matches_sequence_at(line, column, block_delimiter.opening_sequence, specification.ignore_case_in_comments) {
                    active_block_comment_index  = block_index;
                    block_comment_nesting_depth = 1;
                    line_has_comment            = true;
                    column                     += block_delimiter.opening_sequence.count;
                    matched_block_comment       = true;
                    break;
                }
            }
            if matched_block_comment {
                continue;
            }

            // Check single-line comment prefixes.
            matched_single_line := false;
            for single_prefix: specification.single_line_comments {
                if matches_sequence_at(line, column, single_prefix, specification.ignore_case_in_comments) {
                    line_has_comment    = true;
                    matched_single_line = true;
                    break;
                }
            }
            if matched_single_line {
                break;
            }

            // Check language-specific raw/heredoc string constructs.
            if supports_jai_heredoc && character == #char "#" {
                delimiter_name, next_column, matched := parse_jai_heredoc_delimiter(line, column);
                if matched {
                    in_jai_heredoc         = true;
                    jai_heredoc_terminator = delimiter_name;
                    line_has_code          = true;
                    column                 = next_column;
                    break; // Remainder of #string directive line concludes at newline
                }
            }

            if supports_rust_raw && character == #char "r" {
                hash_count, next_column, matched := try_match_rust_raw_string_opening(line, column);
                if matched {
                    in_rust_raw_string     = true;
                    rust_raw_string_hashes = hash_count;
                    line_has_code          = true;
                    column                 = next_column;
                    continue;
                }
            }

            if supports_csharp_verbatim && character == #char "@" && column + 1 < line.count && line[column + 1] == #char "\"" {
                in_csharp_verbatim_string = true;
                line_has_code             = true;
                column                   += 2;
                continue;
            }

            // Check standard string literal opening characters.
            matched_string_delimiter := false;
            for string_delimiter, string_index: specification.string_delimiters {
                if character == string_delimiter.delimiter_character {
                    active_string_delimiter_index = string_index;
                    line_has_code                 = true;
                    column                       += 1;
                    matched_string_delimiter      = true;
                    break;
                }
            }
            if matched_string_delimiter {
                continue;
            }

            line_has_code = true;
            column += 1;
        }

        // Standard single-line string delimiters do not persist across lines unless they are
        // raw backtick literals.
        if active_string_delimiter_index >= 0 {
            active_character := specification.string_delimiters[active_string_delimiter_index].delimiter_character;
            if active_character != #char "`" {
                active_string_delimiter_index = -1;
            }
        }

        if line_has_code {
            metrics.code_line_count += 1;
        } else if line_has_comment {
            metrics.comment_line_count += 1;
        } else {
            metrics.blank_line_count += 1;
        }
    }

    return metrics;
}

#scope_file

#import "Basic";
#import "String";
