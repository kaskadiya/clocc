// Source Code Line Counting Utility (cloc)
// Version Control Integration and Gitignore Rule Evaluation

Gitignore_Rule :: struct {
    pattern:         string;
    is_negated:      bool;
    directory_only:  bool;
    is_anchored:     bool;
}

Gitignore_Rule_Set :: struct {
    rules: [..] Gitignore_Rule;
}

normalize_path_separators :: (path: string) -> string {
    normalized := copy_string(path,, temp);
    for index: 0..normalized.count - 1 {
        if normalized[index] == #char "\\" {
            normalized[index] = #char "/";
        }
    }
    return normalized;
}

parse_gitignore_content :: (rule_set: *Gitignore_Rule_Set, content: string) {
    cursor: s64 = 0;
    while cursor < content.count {
        line_start := cursor;
        while cursor < content.count && content[cursor] != #char "\n" && content[cursor] != #char "\r" {
            cursor += 1;
        }
        raw_line := slice(content, line_start, cursor - line_start);
        if cursor < content.count && content[cursor] == #char "\r" cursor += 1;
        if cursor < content.count && content[cursor] == #char "\n" cursor += 1;

        trimmed_line := trim(raw_line);
        if trimmed_line.count == 0 || trimmed_line[0] == #char "#" {
            continue;
        }

        rule: Gitignore_Rule;
        working := trimmed_line;

        if working[0] == #char "!" {
            rule.is_negated = true;
            working = advance(working, 1);
            if working.count == 0 continue;
        }

        if working[working.count - 1] == #char "/" {
            rule.directory_only = true;
            working.count -= 1;
            if working.count == 0 continue;
        }

        if working[0] == #char "/" {
            rule.is_anchored = true;
            working = advance(working, 1);
            if working.count == 0 continue;
        } else if contains(working, "/") {
            rule.is_anchored = true;
        }

        rule.pattern = copy_string(working);
        array_add(*rule_set.rules, rule);
    }
}

load_gitignore_file :: (rule_set: *Gitignore_Rule_Set, directory_path: string) {
    gitignore_path := tprint("%/.gitignore", directory_path);
    if !file_exists(gitignore_path) return;

    content, read_success := read_entire_file(gitignore_path, log_errors = false);
    if !read_success return;
    defer free(content);

    parse_gitignore_content(rule_set, content);
}

is_ignored_by_gitignore :: (rule_set: *Gitignore_Rule_Set, relative_path: string, is_directory_entry: bool) -> bool {
    if rule_set.rules.count == 0 return false;

    normalized_path := normalize_path_separators(relative_path);
    while begins_with(normalized_path, "./") {
        normalized_path = advance(normalized_path, 2);
    }
    basename := extract_file_basename(normalized_path);

    ignored := false;
    for rule: rule_set.rules {
        if rule.directory_only && !is_directory_entry {
            continue;
        }

        matched := false;
        if rule.is_anchored {
            matched = match_wildcard_pattern(rule.pattern, normalized_path);
        } else {
            matched = match_wildcard_pattern(rule.pattern, basename) ||
                      match_wildcard_pattern(rule.pattern, normalized_path);
        }

        if matched {
            ignored = !rule.is_negated;
        }
    }

    return ignored;
}

enumerate_git_tracked_files :: (repository_path: string) -> ([..] string, bool) {
    file_paths: [..] string;

    process_result, output_string, error_string := run_command(
        "git", "-C", repository_path, "ls-files", "-z",
        capture_and_return_output = true
    );
    defer free(output_string);
    defer free(error_string);

    if process_result.type != .EXITED || process_result.exit_code != 0 {
        return file_paths, false;
    }

    cursor: s64 = 0;
    while cursor < output_string.count {
        entry_start := cursor;
        while cursor < output_string.count && output_string[cursor] != 0 {
            cursor += 1;
        }
        entry := slice(output_string, entry_start, cursor - entry_start);
        cursor += 1;

        if entry.count > 0 {
            full_path := ifx repository_path == "."
                then copy_string(entry)
                else sprint("%/%", trim_right(repository_path, "/\\"), entry);
            array_add(*file_paths, full_path);
        }
    }

    return file_paths, true;
}

#scope_file

#import "Basic";
#import "File";
#import "File_Utilities";
#import "Process";
#import "String";
