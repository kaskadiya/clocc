// Source Code Line Counting Utility (cloc)
// Program Identity and Version Metadata

PROGRAM_NAME    :: "cloc";
PROGRAM_TITLE   :: "Source Code Line Counting Utility";
PROGRAM_VERSION :: "1.0.0";

print_program_banner :: () {
    print("% — % (Version %)\n", PROGRAM_NAME, PROGRAM_TITLE, PROGRAM_VERSION);
}

print_version_information :: () {
    print_program_banner();
}

#scope_file

#import "Basic";
