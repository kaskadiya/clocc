// Source Code Line Counting Utility (cloc)
// Multi-Threaded Directory Traversal, Filtering, and Analysis Orchestration

DEFAULT_EXCLUDED_DIRECTORIES :: string.[
    ".git",
    ".jj",
    ".svn",
    ".hg",
    ".bzr",
    "CVS",
    "_darcs",
];

Sort_Criterion :: enum {
    CODE;
    FILES;
    BLANK;
    COMMENT;
    NAME;
}

Ignored_File_Record :: struct {
    file_path: string;
    reason:    string;
}

File_Analysis_Record :: struct {
    file_path:          string;
    language_name:      string;
    blank_line_count:   s64;
    comment_line_count: s64;
    code_line_count:    s64;
    content_signature:  Content_Signature;
}

Language_Summary_Record :: struct {
    language_name:      string;
    file_count:         s64;
    blank_line_count:   s64;
    comment_line_count: s64;
    code_line_count:    s64;
}

Analysis_Report :: struct {
    total_files_discovered: s64;
    unique_files_analyzed:  s64;
    ignored_file_count:     s64;
    duplicate_file_count:   s64;
    elapsed_seconds:        float64;
    file_records:           [..] File_Analysis_Record;
    language_summaries:     [..] Language_Summary_Record;
    ignored_records:        [..] Ignored_File_Record;
    total_blank_lines:      s64;
    total_comment_lines:    s64;
    total_code_lines:       s64;
}

File_Analysis_Status :: enum {
    PENDING;
    ANALYZED;
    IGNORED;
}

File_Analysis_Work_Item :: struct {
    file_path:         string;
    status:            File_Analysis_Status;
    ignore_reason:     string;
    language_name:     string;
    content_signature: Content_Signature;
    metrics:           Line_Count_Metrics;
}

Traversal_Context :: struct {
    options:                  *Program_Options;
    registry:                 *Language_Registry;
    report:                   *Analysis_Report;
    gitignore_rules:          Gitignore_Rule_Set;
    root_input_path:          string;
    candidate_paths:          [..] string;
    excluded_directory_set:   Table(string, bool);
    excluded_extension_set:   Table(string, bool);
    included_extension_set:   Table(string, bool);
    excluded_language_set:    Table(string, bool);
    included_language_set:    Table(string, bool);
    max_file_size_bytes:      s64;
}

record_ignored_file :: (context_state: *Traversal_Context, file_path: string, reason: string) {
    context_state.report.ignored_file_count += 1;
    if context_state.options.ignored_output_path.count > 0 {
        entry: Ignored_File_Record;
        entry.file_path = copy_string(file_path);
        entry.reason    = copy_string(reason);
        array_add(*context_state.report.ignored_records, entry);
    }
}

compute_relative_subpath :: (root_path: string, full_path: string) -> string {
    if root_path == "." {
        if begins_with(full_path, "./") || begins_with(full_path, ".\\") {
            return advance(full_path, 2);
        }
        return full_path;
    }

    if begins_with(full_path, root_path) && full_path.count > root_path.count {
        remainder := advance(full_path, root_path.count);
        if remainder.count > 0 && (remainder[0] == #char "/" || remainder[0] == #char "\\") {
            return advance(remainder, 1);
        }
        return remainder;
    }

    return full_path;
}

passes_file_pre_filters :: (context_state: *Traversal_Context, file_path: string) -> bool {
    options := context_state.options;

    if options.match_file_pattern.count > 0 {
        if !matches_filter_pattern(options.match_file_pattern, file_path) {
            record_ignored_file(context_state, file_path, "does not match --match-f pattern");
            return false;
        }
    }

    if options.not_match_file_pattern.count > 0 {
        if matches_filter_pattern(options.not_match_file_pattern, file_path) {
            record_ignored_file(context_state, file_path, "excluded by --not-match-f pattern");
            return false;
        }
    }

    extension := extract_file_extension(file_path);
    lowercase_extension := to_lower_copy(extension,, temp);

    if context_state.excluded_extension_set.count > 0 && lowercase_extension.count > 0 {
        if table_contains(*context_state.excluded_extension_set, lowercase_extension) {
            record_ignored_file(context_state, file_path, "excluded by file extension filter");
            return false;
        }
    }

    if context_state.included_extension_set.count > 0 {
        if lowercase_extension.count == 0 || !table_contains(*context_state.included_extension_set, lowercase_extension) {
            record_ignored_file(context_state, file_path, "not in included file extensions");
            return false;
        }
    }

    return true;
}

directory_entry_visitor :: (info: *File_Visit_Info, context_state: *Traversal_Context) {
    if info.had_error {
        record_ignored_file(context_state, info.full_name, "filesystem access error");
        return;
    }

    options := context_state.options;
    relative_path := compute_relative_subpath(context_state.root_input_path, info.full_name);

    if info.is_directory {
        if table_contains(*context_state.excluded_directory_set, info.short_name) {
            info.descend_into_directory = false;
            return;
        }

        if options.not_match_directory_pattern.count > 0 &&
           matches_filter_pattern(options.not_match_directory_pattern, info.full_name) {
            info.descend_into_directory = false;
            return;
        }

        if options.respect_gitignore && is_ignored_by_gitignore(*context_state.gitignore_rules, relative_path, true) {
            info.descend_into_directory = false;
            return;
        }

        if options.respect_gitignore {
            load_gitignore_file(*context_state.gitignore_rules, info.full_name);
        }
        return;
    }

    context_state.report.total_files_discovered += 1;

    if info.is_symlink && !options.follow_symbolic_links {
        record_ignored_file(context_state, info.full_name, "symbolic link skipped");
        return;
    }

    if options.match_directory_pattern.count > 0 {
        if !matches_filter_pattern(options.match_directory_pattern, info.full_name) {
            record_ignored_file(context_state, info.full_name, "does not match --match-d pattern");
            return;
        }
    }

    if options.respect_gitignore && is_ignored_by_gitignore(*context_state.gitignore_rules, relative_path, false) {
        record_ignored_file(context_state, info.full_name, "excluded by .gitignore");
        return;
    }

    if !passes_file_pre_filters(context_state, info.full_name) {
        return;
    }

    array_add(*context_state.candidate_paths, copy_string(info.full_name));
}

analyze_work_item :: (item: *File_Analysis_Work_Item, context_state: *Traversal_Context) {
    file_path := item.file_path;

    modification_time, file_size_bytes, stat_success := file_modtime_and_size(file_path);
    if !stat_success {
        item.status        = .IGNORED;
        item.ignore_reason = "unable to query file metadata";
        return;
    }

    if context_state.max_file_size_bytes > 0 && file_size_bytes > context_state.max_file_size_bytes {
        item.status        = .IGNORED;
        item.ignore_reason = "exceeds maximum file size limit";
        return;
    }

    content, read_success := read_entire_file(file_path, log_errors = false);
    if !read_success {
        item.status        = .IGNORED;
        item.ignore_reason = "unable to read file contents";
        return;
    }
    defer free(content);

    if is_binary_content(content) {
        item.status        = .IGNORED;
        item.ignore_reason = "binary file content detected";
        return;
    }

    language_index, recognized := classify_file_language(
        context_state.registry,
        file_path,
        content,
        *context_state.options.forced_extension_languages,
        context_state.options.global_forced_language_index
    );

    if !recognized {
        item.status        = .IGNORED;
        item.ignore_reason = "unrecognized language";
        return;
    }

    specification := *context_state.registry.specifications[language_index];
    lowercase_language := to_lower_copy(specification.canonical_name,, temp);

    if context_state.excluded_language_set.count > 0 {
        if table_contains(*context_state.excluded_language_set, lowercase_language) {
            item.status        = .IGNORED;
            item.ignore_reason = "excluded by language filter";
            return;
        }
    }

    if context_state.included_language_set.count > 0 {
        if !table_contains(*context_state.included_language_set, lowercase_language) {
            item.status        = .IGNORED;
            item.ignore_reason = "not in included languages";
            return;
        }
    }

    item.content_signature = compute_content_signature(content);
    item.metrics           = analyze_source_content(content, specification);
    item.language_name     = specification.canonical_name;
    item.status            = .ANALYZED;
}

worker_thread_procedure :: (group: *Thread_Group, thread: *Thread, work: *void) -> Thread_Continue_Status {
    context_state := cast(*Traversal_Context) group.data;
    item := cast(*File_Analysis_Work_Item) work;

    analyze_work_item(item, context_state);
    reset_temporary_storage();

    return .CONTINUE;
}

compare_language_summaries_by_code :: (left: Language_Summary_Record, right: Language_Summary_Record) -> s64 {
    if left.code_line_count != right.code_line_count return right.code_line_count - left.code_line_count;
    return compare_strings(left.language_name, right.language_name);
}

compare_language_summaries_by_files :: (left: Language_Summary_Record, right: Language_Summary_Record) -> s64 {
    if left.file_count != right.file_count return right.file_count - left.file_count;
    return compare_strings(left.language_name, right.language_name);
}

compare_language_summaries_by_blank :: (left: Language_Summary_Record, right: Language_Summary_Record) -> s64 {
    if left.blank_line_count != right.blank_line_count return right.blank_line_count - left.blank_line_count;
    return compare_strings(left.language_name, right.language_name);
}

compare_language_summaries_by_comment :: (left: Language_Summary_Record, right: Language_Summary_Record) -> s64 {
    if left.comment_line_count != right.comment_line_count return right.comment_line_count - left.comment_line_count;
    return compare_strings(left.language_name, right.language_name);
}

compare_language_summaries_by_name :: (left: Language_Summary_Record, right: Language_Summary_Record) -> s64 {
    return compare_strings(left.language_name, right.language_name);
}

compare_file_records :: (left: File_Analysis_Record, right: File_Analysis_Record) -> s64 {
    if left.code_line_count != right.code_line_count {
        return right.code_line_count - left.code_line_count;
    }
    return compare_strings(left.file_path, right.file_path);
}

populate_lowercase_set :: (target_table: *Table(string, bool), values: [] string) {
    for value: values {
        if value.count > 0 {
            table_set(target_table, to_lower_copy(value), true);
        }
    }
}

sort_language_summaries :: (summaries: [] Language_Summary_Record, criterion: Sort_Criterion) {
    if criterion == {
        case .CODE;    quick_sort(summaries, compare_language_summaries_by_code);
        case .FILES;   quick_sort(summaries, compare_language_summaries_by_files);
        case .BLANK;   quick_sort(summaries, compare_language_summaries_by_blank);
        case .COMMENT; quick_sort(summaries, compare_language_summaries_by_comment);
        case .NAME;    quick_sort(summaries, compare_language_summaries_by_name);
    }
}

analyze_input_paths :: (options: *Program_Options, registry: *Language_Registry, retain_file_records := false) -> Analysis_Report {
    start_time := current_time_monotonic();

    report: Analysis_Report;
    detector: Duplicate_Detector;
    initialize_duplicate_detector(*detector);
    defer deinitialize_duplicate_detector(*detector);

    context_state: Traversal_Context;
    context_state.options             = options;
    context_state.registry            = registry;
    context_state.report              = *report;
    context_state.max_file_size_bytes = options.maximum_file_size_megabytes * 1024 * 1024;

    init(*context_state.excluded_directory_set, 32);
    init(*context_state.excluded_extension_set, 32);
    init(*context_state.included_extension_set, 32);
    init(*context_state.excluded_language_set, 32);
    init(*context_state.included_language_set, 32);

    defer deinit(*context_state.excluded_directory_set);
    defer deinit(*context_state.excluded_extension_set);
    defer deinit(*context_state.included_extension_set);
    defer deinit(*context_state.excluded_language_set);
    defer deinit(*context_state.included_language_set);

    for default_directory: DEFAULT_EXCLUDED_DIRECTORIES {
        table_set(*context_state.excluded_directory_set, default_directory, true);
    }
    for user_directory: options.excluded_directories {
        if user_directory.count > 0 {
            table_set(*context_state.excluded_directory_set, user_directory, true);
        }
    }

    populate_lowercase_set(*context_state.excluded_extension_set, options.excluded_extensions);
    populate_lowercase_set(*context_state.included_extension_set, options.included_extensions);
    populate_lowercase_set(*context_state.excluded_language_set, options.excluded_languages);
    populate_lowercase_set(*context_state.included_language_set, options.included_languages);

    // Phase 1: Candidate file discovery
    for input_path: options.input_paths {
        normalized_path := trim_right(input_path, "/\\");
        if normalized_path.count == 0 {
            normalized_path = input_path;
        }

        path_is_directory, path_exists := is_directory(normalized_path);
        if !path_exists {
            record_ignored_file(*context_state, input_path, "path does not exist");
            continue;
        }

        if path_is_directory {
            if options.vcs_mode == "git" {
                tracked_files, git_ok := enumerate_git_tracked_files(normalized_path);
                if git_ok {
                    for tracked_path: tracked_files {
                        report.total_files_discovered += 1;
                        if passes_file_pre_filters(*context_state, tracked_path) {
                            array_add(*context_state.candidate_paths, tracked_path);
                        }
                    }
                    continue;
                }
            }

            context_state.root_input_path = normalized_path;
            if options.respect_gitignore {
                load_gitignore_file(*context_state.gitignore_rules, normalized_path);
            }

            visit_files(
                normalized_path,
                recursive = true,
                user_data = *context_state,
                proc = directory_entry_visitor,
                visit_files = true,
                visit_directories = true,
                visit_symlinks = true,
                follow_directory_symlinks = options.follow_symbolic_links
            );
        } else {
            report.total_files_discovered += 1;
            if passes_file_pre_filters(*context_state, normalized_path) {
                array_add(*context_state.candidate_paths, copy_string(normalized_path));
            }
        }
    }

    // Sort candidate paths deterministically before parallel analysis and deduplication.
    quick_sort(context_state.candidate_paths, compare_strings);

    // Phase 2: Parallel or sequential file analysis
    work_items: [..] File_Analysis_Work_Item;
    array_resize(*work_items, context_state.candidate_paths.count);
    for candidate_path, index: context_state.candidate_paths {
        work_items[index].file_path = candidate_path;
    }

    worker_count := options.worker_thread_count;
    if worker_count <= 0 {
        detected_cores := get_number_of_processors(.ALL_LOGICAL);
        if detected_cores < 1 detected_cores = 1;
        worker_count = min(cast(s64) detected_cores, 8);
    }

    if worker_count > 1 && work_items.count >= 16 {
        thread_group: Thread_Group;
        init(*thread_group, cast(s32) worker_count, worker_thread_procedure, enable_work_stealing = true);
        thread_group.name    = "Source Analysis Worker Pool";
        thread_group.data    = *context_state;
        thread_group.logging = false;

        start(*thread_group);

        for index: 0..work_items.count - 1 {
            add_work(*thread_group, *work_items[index]);
        }

        completed_count: s64 = 0;
        while completed_count < work_items.count {
            completed_items := get_completed_work(*thread_group);
            completed_count += completed_items.count;
            if completed_count < work_items.count {
                sleep_milliseconds(1);
            }
        }

        shutdown(*thread_group);
    } else {
        for index: 0..work_items.count - 1 {
            analyze_work_item(*work_items[index], *context_state);
        }
    }

    // Phase 3: Deterministic aggregation and deduplication
    language_summary_indices: Table(string, s64);
    init(*language_summary_indices, 64);
    defer deinit(*language_summary_indices);

    store_file_records := retain_file_records || options.report_by_file || options.report_by_file_and_language;

    for item: work_items {
        if item.status != .ANALYZED {
            record_ignored_file(*context_state, item.file_path, item.ignore_reason);
            continue;
        }

        if !options.skip_uniqueness {
            existing_path, is_duplicate := table_find(*detector.seen_signatures, item.content_signature);
            if is_duplicate {
                report.duplicate_file_count += 1;
                reason := tprint("duplicate of %", existing_path);
                record_ignored_file(*context_state, item.file_path, reason);
                continue;
            }
            table_set(*detector.seen_signatures, item.content_signature, copy_string(item.file_path));
        }

        report.unique_files_analyzed += 1;
        report.total_blank_lines     += item.metrics.blank_line_count;
        report.total_comment_lines   += item.metrics.comment_line_count;
        report.total_code_lines      += item.metrics.code_line_count;

        if store_file_records {
            file_record: File_Analysis_Record;
            file_record.file_path          = copy_string(item.file_path);
            file_record.language_name      = item.language_name;
            file_record.blank_line_count   = item.metrics.blank_line_count;
            file_record.comment_line_count = item.metrics.comment_line_count;
            file_record.code_line_count    = item.metrics.code_line_count;
            file_record.content_signature  = item.content_signature;
            array_add(*report.file_records, file_record);
        }

        summary_index, summary_found := table_find(*language_summary_indices, item.language_name);
        if !summary_found {
            summary_index = report.language_summaries.count;
            summary: Language_Summary_Record;
            summary.language_name      = item.language_name;
            summary.file_count         = 1;
            summary.blank_line_count   = item.metrics.blank_line_count;
            summary.comment_line_count = item.metrics.comment_line_count;
            summary.code_line_count    = item.metrics.code_line_count;
            array_add(*report.language_summaries, summary);
            table_set(*language_summary_indices, item.language_name, summary_index);
        } else {
            summary := *report.language_summaries[summary_index];
            summary.file_count         += 1;
            summary.blank_line_count   += item.metrics.blank_line_count;
            summary.comment_line_count += item.metrics.comment_line_count;
            summary.code_line_count    += item.metrics.code_line_count;
        }
    }

    sort_language_summaries(report.language_summaries, options.sort_criterion);
    quick_sort(report.file_records, compare_file_records);

    elapsed_apollo := current_time_monotonic() - start_time;
    report.elapsed_seconds = to_float64_seconds(elapsed_apollo);

    return report;
}

#scope_file

#import "Basic";
#import "File";
#import "File_Utilities";
#import "String";
#import "Hash_Table";
#import "Sort";
#import "System";
#import "Thread";
