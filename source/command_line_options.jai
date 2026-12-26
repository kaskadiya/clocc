// Source Code Line Counting Utility (cloc)
// Command-Line Argument Parser and Usage Specification

Output_Format :: enum {
    TABLE;
    JSON;
    CSV;
    XML;
    MARKDOWN;
    YAML;
    SQL;
}

Percentage_Basis :: enum {
    NONE;
    CODE;
    CODE_AND_COMMENTS;
    CODE_AND_BLANK;
    ALL_LINES;
}

Program_Options :: struct {
    input_paths:                  [..] string;
    output_format:                Output_Format    = .TABLE;
    percentage_basis:             Percentage_Basis = .NONE;
    sort_criterion:               Sort_Criterion   = .CODE;
    report_output_path:           string;
    ignored_output_path:          string;
    read_language_def_path:       string;
    write_language_def_path:      string;
    vcs_mode:                     string;
    match_file_pattern:           string;
    not_match_file_pattern:       string;
    match_directory_pattern:      string;
    not_match_directory_pattern:  string;
    excluded_directories:         [..] string;
    excluded_extensions:          [..] string;
    included_extensions:          [..] string;
    excluded_languages:           [..] string;
    included_languages:           [..] string;
    forced_extension_languages:   Table(string, s64);
    global_forced_language_index: s64 = -1;
    maximum_file_size_megabytes:  s64 = 100;
    worker_thread_count:          s64 = 0; // 0 indicates automatic processor count detection
    diff_mode:                    bool;
    diff_source_a:                string;
    diff_source_b:                string;
    sum_reports_mode:             bool;
    stdin_virtual_filename:       string;
    respect_gitignore:            bool;
    report_by_file:               bool;
    report_by_file_and_language:  bool;
    skip_uniqueness:              bool;
    follow_symbolic_links:        bool;
    quiet_mode:                   bool;
    display_help:                 bool;
    display_version:              bool;
    display_supported_languages:  bool;
}

append_comma_separated_values :: (destination: *[..] string, raw_value: string) {
    parts := split(raw_value, ",",, temp);
    for part: parts {
        trimmed := trim(part);
        if trimmed.count > 0 {
            array_add(destination, copy_string(trimmed));
        }
    }
}

extract_option_value :: (arguments: [] string, current_index: *s64, flag_name: string) -> (value: string, success: bool) {
    argument := arguments[current_index.*];
    equals_prefix := tprint("%=", flag_name);
    if begins_with(argument, equals_prefix) {
        return advance(argument, equals_prefix.count), true;
    }

    if argument == flag_name {
        if current_index.* + 1 >= arguments.count {
            log_error("Option '%' requires an argument value.\n", flag_name);
            return "", false;
        }
        current_index.* += 1;
        return arguments[current_index.*], true;
    }

    return "", false;
}

matches_value_option :: (argument: string, flag_name: string) -> bool {
    if argument == flag_name {
        return true;
    }
    equals_prefix := tprint("%=", flag_name);
    return begins_with(argument, equals_prefix);
}

parse_forced_language_option :: (options: *Program_Options, registry: *Language_Registry, raw_value: string) -> bool {
    comma_index := find_index_from_left(raw_value, #char ",");
    if comma_index < 0 {
        language_index, found := find_language_index_by_name(registry, trim(raw_value));
        if !found {
            log_error("Unrecognized language '%' specified for --force-lang.\n", raw_value);
            return false;
        }
        options.global_forced_language_index = language_index;
        return true;
    }

    language_name := trim(slice(raw_value, 0, comma_index));
    extension_name := trim(advance(raw_value, comma_index + 1));
    if language_name.count == 0 || extension_name.count == 0 {
        log_error("Invalid --force-lang syntax '%'. Expected <language> or <language>,<extension>.\n", raw_value);
        return false;
    }

    language_index, found := find_language_index_by_name(registry, language_name);
    if !found {
        log_error("Unrecognized language '%' specified for --force-lang.\n", language_name);
        return false;
    }

    lowercase_extension := to_lower_copy(extension_name);
    table_set(*options.forced_extension_languages, lowercase_extension, language_index);
    return true;
}

parse_command_line_arguments :: (arguments: [] string, registry: *Language_Registry) -> (Program_Options, bool) {
    options: Program_Options;
    init(*options.forced_extension_languages, 16);

    argument_index: s64 = 1; // Skip executable path at index 0
    end_of_options := false;

    while argument_index < arguments.count {
        argument := arguments[argument_index];

        if end_of_options {
            array_add(*options.input_paths, argument);
            argument_index += 1;
            continue;
        }

        if argument == "--" {
            end_of_options = true;
            argument_index += 1;
            continue;
        }

        if argument == "-h" || argument == "--help" {
            options.display_help = true;
        } else if argument == "--version" {
            options.display_version = true;
        } else if argument == "--show-lang" {
            options.display_supported_languages = true;
        } else if argument == "-q" || argument == "--quiet" {
            options.quiet_mode = true;
        } else if argument == "--by-file" {
            options.report_by_file = true;
        } else if argument == "--by-file-by-lang" {
            options.report_by_file_and_language = true;
        } else if argument == "--json" {
            options.output_format = .JSON;
        } else if argument == "--csv" {
            options.output_format = .CSV;
        } else if argument == "--xml" {
            options.output_format = .XML;
        } else if argument == "--md" {
            options.output_format = .MARKDOWN;
        } else if argument == "--yaml" {
            options.output_format = .YAML;
        } else if argument == "--sql" {
            options.output_format = .SQL;
        } else if argument == "--diff" {
            options.diff_mode = true;
        } else if argument == "--sum-reports" {
            options.sum_reports_mode = true;
        } else if matches_value_option(argument, "--stdin-name") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--stdin-name");
            if !option_valid return options, false;
            options.stdin_virtual_filename = value;
        } else if argument == "--respect-gitignore" {
            options.respect_gitignore = true;
        } else if argument == "--skip-uniqueness" {
            options.skip_uniqueness = true;
        } else if argument == "--follow-links" {
            options.follow_symbolic_links = true;
        } else if matches_value_option(argument, "--out") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--out");
            if !option_valid return options, false;
            options.report_output_path = value;
        } else if matches_value_option(argument, "--report-file") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--report-file");
            if !option_valid return options, false;
            options.report_output_path = value;
        } else if matches_value_option(argument, "--ignored") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--ignored");
            if !option_valid return options, false;
            options.ignored_output_path = value;
        } else if matches_value_option(argument, "--vcs") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--vcs");
            if !option_valid return options, false;
            lowercase_vcs := to_lower_copy(value);
            if lowercase_vcs != "git" {
                log_error("Unsupported --vcs value '%'. Supported values: git.\n", value);
                return options, false;
            }
            options.vcs_mode = lowercase_vcs;
        } else if matches_value_option(argument, "--by-percent") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--by-percent");
            if !option_valid return options, false;
            lower := to_lower_copy(value,, temp);
            if lower == "c" {
                options.percentage_basis = .CODE;
            } else if lower == "cm" {
                options.percentage_basis = .CODE_AND_COMMENTS;
            } else if lower == "cb" {
                options.percentage_basis = .CODE_AND_BLANK;
            } else if lower == "cmb" {
                options.percentage_basis = .ALL_LINES;
            } else {
                log_error("Invalid --by-percent value '%'. Expected c, cm, cb, or cmb.\n", value);
                return options, false;
            }
        } else if matches_value_option(argument, "--sort-by") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--sort-by");
            if !option_valid return options, false;
            lower := to_lower_copy(value,, temp);
            if lower == "code" {
                options.sort_criterion = .CODE;
            } else if lower == "files" {
                options.sort_criterion = .FILES;
            } else if lower == "blank" {
                options.sort_criterion = .BLANK;
            } else if lower == "comment" {
                options.sort_criterion = .COMMENT;
            } else if lower == "name" {
                options.sort_criterion = .NAME;
            } else {
                log_error("Invalid --sort-by value '%'. Expected code, files, blank, comment, or name.\n", value);
                return options, false;
            }
        } else if matches_value_option(argument, "--processes") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--processes");
            if !option_valid return options, false;
            parsed_threads, integer_valid := string_to_int(value);
            if !integer_valid || parsed_threads < 0 {
                log_error("Invalid numeric value '%' for --processes.\n", value);
                return options, false;
            }
            options.worker_thread_count = parsed_threads;
        } else if matches_value_option(argument, "--match-f") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--match-f");
            if !option_valid return options, false;
            options.match_file_pattern = value;
        } else if matches_value_option(argument, "--not-match-f") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--not-match-f");
            if !option_valid return options, false;
            options.not_match_file_pattern = value;
        } else if matches_value_option(argument, "--match-d") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--match-d");
            if !option_valid return options, false;
            options.match_directory_pattern = value;
        } else if matches_value_option(argument, "--not-match-d") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--not-match-d");
            if !option_valid return options, false;
            options.not_match_directory_pattern = value;
        } else if matches_value_option(argument, "--read-lang-def") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--read-lang-def");
            if !option_valid return options, false;
            options.read_language_def_path = value;
        } else if matches_value_option(argument, "--write-lang-def") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--write-lang-def");
            if !option_valid return options, false;
            options.write_language_def_path = value;
        } else if matches_value_option(argument, "--exclude-dir") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--exclude-dir");
            if !option_valid return options, false;
            append_comma_separated_values(*options.excluded_directories, value);
        } else if matches_value_option(argument, "--exclude-ext") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--exclude-ext");
            if !option_valid return options, false;
            append_comma_separated_values(*options.excluded_extensions, value);
        } else if matches_value_option(argument, "--include-ext") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--include-ext");
            if !option_valid return options, false;
            append_comma_separated_values(*options.included_extensions, value);
        } else if matches_value_option(argument, "--exclude-lang") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--exclude-lang");
            if !option_valid return options, false;
            append_comma_separated_values(*options.excluded_languages, value);
        } else if matches_value_option(argument, "--include-lang") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--include-lang");
            if !option_valid return options, false;
            append_comma_separated_values(*options.included_languages, value);
        } else if matches_value_option(argument, "--force-lang") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--force-lang");
            if !option_valid return options, false;
            if !parse_forced_language_option(*options, registry, value) return options, false;
        } else if matches_value_option(argument, "--max-file-size") {
            value, option_valid := extract_option_value(arguments, *argument_index, "--max-file-size");
            if !option_valid return options, false;
            parsed_size, integer_valid := string_to_int(value);
            if !integer_valid || parsed_size < 0 {
                log_error("Invalid numeric value '%' for --max-file-size.\n", value);
                return options, false;
            }
            options.maximum_file_size_megabytes = parsed_size;
        } else if begins_with(argument, "-") && argument.count > 1 {
            log_error("Unrecognized command-line option '%'. Use --help for usage specification.\n", argument);
            return options, false;
        } else {
            array_add(*options.input_paths, argument);
        }

        argument_index += 1;
    }

    if options.diff_mode {
        if options.input_paths.count != 2 {
            log_error("Option --diff requires exactly two input paths (<source_a> <source_b>).\n");
            return options, false;
        }
        options.diff_source_a = options.input_paths[0];
        options.diff_source_b = options.input_paths[1];
    } else if options.sum_reports_mode {
        if options.input_paths.count == 0 {
            log_error("Option --sum-reports requires at least one saved JSON report file.\n");
            return options, false;
        }
    } else if options.stdin_virtual_filename.count == 0 &&
              options.input_paths.count == 0 && !options.display_help && !options.display_version &&
              !options.display_supported_languages && options.write_language_def_path.count == 0 {
        array_add(*options.input_paths, ".");
    }

    return options, true;
}

print_usage_specification :: () {
    print_program_banner();
    print("\n");
    print("Usage:\n");
    print("  % [options] <file_or_directory> [...]\n", PROGRAM_NAME);
    print("  % --diff [options] <source_a> <source_b>\n\n", PROGRAM_NAME);
    print("Output Options:\n");
    print("  --by-file                     Report line counts for each individual source file.\n");
    print("  --by-file-by-lang             Report both per-file and per-language summary tables.\n");
    print("  --by-percent=<c|cm|cb|cmb>    Display percentage of total lines per language.\n");
    print("  --sort-by=<criterion>         Sort summary by code, files, blank, comment, or name.\n");
    print("  --json                        Format output as JSON.\n");
    print("  --csv                         Format output as comma-separated values.\n");
    print("  --xml                         Format output as XML.\n");
    print("  --md                          Format output as a Markdown table.\n");
    print("  --yaml                        Format output as YAML.\n");
    print("  --sql                         Format output as SQL DDL and INSERT statements.\n");
    print("  --out=<file>                  Write report output to the specified file.\n");
    print("  --report-file=<file>          Alias for --out=<file>.\n");
    print("  --ignored=<file>              Write skipped files and skip reasons to the specified file.\n");
    print("  -q, --quiet                   Suppress informational headers and banners.\n\n");
    print("Selection, VCS, and Comparison Options:\n");
    print("  --diff                        Compute line differences between two files or directories.\n");
    print("  --sum-reports                 Aggregate two or more saved JSON reports into one summary.\n");
    print("  --stdin-name=<filename>       Read source code from standard input using <filename> for classification.\n");
    print("  --vcs=git                     Enumerate tracked files via Git.\n");
    print("  --respect-gitignore           Honor .gitignore rules during directory traversal.\n");
    print("  --processes=<N>               Set worker thread count (0 = automatic, 1 = single-threaded).\n");
    print("  --match-f=<pattern>           Include only files matching wildcard or substring pattern.\n");
    print("  --not-match-f=<pattern>       Exclude files matching wildcard or substring pattern.\n");
    print("  --match-d=<pattern>           Include only directories matching pattern.\n");
    print("  --not-match-d=<pattern>       Exclude directories matching pattern.\n");
    print("  --exclude-dir=<d1,d2,...>     Exclude directories matching the given names.\n");
    print("  --exclude-ext=<e1,e2,...>     Exclude files matching the given extensions.\n");
    print("  --include-ext=<e1,e2,...>     Process only files matching the given extensions.\n");
    print("  --exclude-lang=<l1,l2,...>    Exclude files classified as the given languages.\n");
    print("  --include-lang=<l1,l2,...>    Process only files classified as the given languages.\n");
    print("  --force-lang=<lang>[,<ext>]   Force classification of files (or an extension) to <lang>.\n");
    print("  --read-lang-def=<file>        Load additional language definitions from <file>.\n");
    print("  --write-lang-def=<file>       Write current language definitions to <file>.\n");
    print("  --max-file-size=<MB>          Skip files larger than <MB> megabytes (default: 100).\n");
    print("  --skip-uniqueness             Do not deduplicate files with identical content.\n");
    print("  --follow-links                Follow symbolic links during directory traversal.\n\n");
    print("Informational Options:\n");
    print("  --show-lang                   Display all supported languages and file extensions.\n");
    print("  --version                     Display program version information.\n");
    print("  -h, --help                    Display this usage specification.\n");
}

#scope_file

#import "Basic";
#import "String";
#import "Hash_Table";
