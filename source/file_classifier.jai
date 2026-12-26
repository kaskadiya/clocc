// Source Code Line Counting Utility (cloc)
// File Language Classification and Binary Detection

BINARY_DETECTION_SAMPLE_LIMIT :: 8192;

extract_file_basename :: (file_path: string) -> string {
    last_separator_index := -1;
    for index: 0..file_path.count - 1 {
        character := file_path[index];
        if character == #char "/" || character == #char "\\" {
            last_separator_index = index;
        }
    }
    if last_separator_index >= 0 {
        return advance(file_path, last_separator_index + 1);
    }
    return file_path;
}

extract_file_extension :: (file_path: string) -> string {
    basename := extract_file_basename(file_path);
    last_period_index := -1;
    for index: 0..basename.count - 1 {
        if basename[index] == #char "." {
            last_period_index = index;
        }
    }
    // Hidden files starting with a leading period (for example, ".gitignore") have no extension.
    if last_period_index <= 0 || last_period_index == basename.count - 1 {
        return "";
    }
    return advance(basename, last_period_index + 1);
}

is_binary_content :: (content: string) -> bool {
    sample_length := min(content.count, BINARY_DETECTION_SAMPLE_LIMIT);
    for index: 0..sample_length - 1 {
        if content[index] == 0 {
            return true;
        }
    }
    return false;
}

extract_shebang_interpreter :: (content: string) -> string, bool {
    if content.count < 2 || content[0] != #char "#" || content[1] != #char "!" {
        return "", false;
    }

    line_end_index := 2;
    while line_end_index < content.count && content[line_end_index] != #char "\n" && content[line_end_index] != #char "\r" {
        line_end_index += 1;
    }

    shebang_line := trim(slice(content, 2, line_end_index - 2));
    if shebang_line.count == 0 {
        return "", false;
    }

    tokens := split(shebang_line, " ",, temp);
    filtered_tokens: [..] string;
    filtered_tokens.allocator = temp;
    for token: tokens {
        trimmed_token := trim(token);
        if trimmed_token.count > 0 {
            array_add(*filtered_tokens, trimmed_token);
        }
    }

    if filtered_tokens.count == 0 {
        return "", false;
    }

    executable_name := extract_file_basename(filtered_tokens[0]);
    if executable_name == "env" {
        for token_index: 1..filtered_tokens.count - 1 {
            candidate := filtered_tokens[token_index];
            // Skip env flags such as -S or -u
            if candidate.count > 0 && candidate[0] == #char "-" {
                continue;
            }
            return extract_file_basename(candidate), true;
        }
        return "", false;
    }

    return executable_name, true;
}

classify_file_language :: (
    registry: *Language_Registry,
    file_path: string,
    file_content: string,
    forced_extension_overrides: *Table(string, s64) = null,
    global_forced_language_index: s64 = -1
) -> s64, bool {
    extension := extract_file_extension(file_path);

    if forced_extension_overrides != null && extension.count > 0 {
        lowercase_extension := to_lower_copy(extension,, temp);
        forced_index, forced_found := table_find(forced_extension_overrides, lowercase_extension);
        if forced_found {
            return forced_index, true;
        }
    }

    if global_forced_language_index >= 0 {
        return global_forced_language_index, true;
    }

    basename := extract_file_basename(file_path);
    filename_index, filename_found := find_language_index_by_filename(registry, basename);
    if filename_found {
        return filename_index, true;
    }

    if extension.count > 0 {
        extension_index, extension_found := find_language_index_by_extension(registry, extension);
        if extension_found {
            return extension_index, true;
        }
    }

    interpreter, has_shebang := extract_shebang_interpreter(file_content);
    if has_shebang {
        interpreter_index, interpreter_found := find_language_index_by_interpreter(registry, interpreter);
        if interpreter_found {
            return interpreter_index, true;
        }
    }

    return -1, false;
}

#scope_file

#import "Basic";
#import "String";
#import "Hash_Table";
