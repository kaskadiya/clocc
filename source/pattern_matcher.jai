// Source Code Line Counting Utility (cloc)
// Wildcard Pattern Matching and Path Filter Evaluation

match_wildcard_pattern :: (pattern: string, text: string, case_insensitive := false) -> bool {
    pattern_index: s64 = 0;
    text_index:    s64 = 0;
    star_pattern_index: s64 = -1;
    star_text_index:    s64 = 0;

    while text_index < text.count {
        if pattern_index < pattern.count {
            pattern_char := pattern[pattern_index];

            if pattern_char == #char "*" {
                // Collapse consecutive asterisks (including **) for wildcard matching.
                while pattern_index < pattern.count && pattern[pattern_index] == #char "*" {
                    pattern_index += 1;
                }
                star_pattern_index = pattern_index;
                star_text_index    = text_index;
                continue;
            }

            if pattern_char == #char "?" {
                pattern_index += 1;
                text_index    += 1;
                continue;
            }

            if pattern_char == #char "[" {
                class_end := find_index_from_left(pattern, #char "]", pattern_index + 1);
                if class_end > pattern_index + 1 {
                    matched_class := match_character_class(
                        slice(pattern, pattern_index + 1, class_end - pattern_index - 1),
                        text[text_index],
                        case_insensitive
                    );
                    if matched_class {
                        pattern_index = class_end + 1;
                        text_index   += 1;
                        continue;
                    }
                }
            }

            text_char := text[text_index];
            chars_equal := ifx case_insensitive
                then ascii_to_lower(pattern_char) == ascii_to_lower(text_char)
                else pattern_char == text_char;

            if chars_equal {
                pattern_index += 1;
                text_index    += 1;
                continue;
            }
        }

        if star_pattern_index >= 0 {
            pattern_index   = star_pattern_index;
            star_text_index += 1;
            text_index      = star_text_index;
            continue;
        }

        return false;
    }

    while pattern_index < pattern.count && pattern[pattern_index] == #char "*" {
        pattern_index += 1;
    }

    return pattern_index == pattern.count;
}

match_character_class :: (class_spec: string, target_character: u8, case_insensitive: bool) -> bool {
    if class_spec.count == 0 return false;

    negated := false;
    cursor: s64 = 0;
    if class_spec[0] == #char "!" || class_spec[0] == #char "^" {
        negated = true;
        cursor = 1;
    }

    normalized_target := ifx case_insensitive then ascii_to_lower(target_character) else target_character;
    matched := false;

    while cursor < class_spec.count {
        if cursor + 2 < class_spec.count && class_spec[cursor + 1] == #char "-" {
            range_start := ifx case_insensitive then ascii_to_lower(class_spec[cursor]) else class_spec[cursor];
            range_end   := ifx case_insensitive then ascii_to_lower(class_spec[cursor + 2]) else class_spec[cursor + 2];
            if normalized_target >= range_start && normalized_target <= range_end {
                matched = true;
            }
            cursor += 3;
        } else {
            candidate := ifx case_insensitive then ascii_to_lower(class_spec[cursor]) else class_spec[cursor];
            if normalized_target == candidate {
                matched = true;
            }
            cursor += 1;
        }
    }

    return ifx negated then !matched else matched;
}

matches_filter_pattern :: (pattern: string, path: string, case_insensitive := false) -> bool {
    if pattern.count == 0 return false;

    has_wildcard := contains(pattern, "*") || contains(pattern, "?") || contains(pattern, "[");
    if has_wildcard {
        if match_wildcard_pattern(pattern, path, case_insensitive) return true;
        basename := extract_file_basename(path);
        return match_wildcard_pattern(pattern, basename, case_insensitive);
    }

    // Without wildcard metacharacters, perform substring matching against the path.
    if !case_insensitive {
        return contains(path, pattern);
    }

    lower_path    := to_lower_copy(path,, temp);
    lower_pattern := to_lower_copy(pattern,, temp);
    return contains(lower_path, lower_pattern);
}

#scope_file

#import "Basic";
#import "String";
