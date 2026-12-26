// Source Code Line Counting Utility (cloc)
// Cross-Platform Build and Release Packaging Metaprogram

#run execute_build_procedure();

execute_build_procedure :: () {
    set_build_options_dc(.{do_output = false});

    build_arguments := get_build_options().compile_time_command_line;
    is_release_build   := false;
    build_verification := false;
    build_benchmark    := false;
    package_release    := false;

    for argument: build_arguments {
        if argument == "-release" {
            is_release_build = true;
        } else if argument == "-verification" {
            build_verification = true;
        } else if argument == "-benchmark" {
            build_benchmark = true;
        } else if argument == "-package" {
            package_release  = true;
            is_release_build = true;
        }
    }

    make_directory_if_it_does_not_exist("output");

    if build_verification {
        build_target("verification_suite", "tests/verification_suite.jai", is_release_build);
    } else if build_benchmark {
        build_target("benchmark_harness", "tests/benchmark_harness.jai", is_release_build);
    } else {
        build_target("cloc", "source/main.jai", is_release_build, package_release);
    }
}

compute_fnv1a_64_digest :: (content: string) -> u64 {
    digest: u64 = 0xCBF29CE484222325;
    for index: 0..content.count - 1 {
        digest ^= cast(u64) content[index];
        digest *= 0x00000100000001B3;
    }
    return digest;
}

write_release_manifest :: (executable_name: string) {
    #if OS == .WINDOWS {
        binary_path := tprint("output/%.exe", executable_name);
        platform_label := "windows-x86_64";
    } else #if OS == .LINUX {
        binary_path := tprint("output/%", executable_name);
        platform_label := "linux-x86_64";
    } else #if OS == .MACOS {
        binary_path := tprint("output/%", executable_name);
        platform_label := "macos-universal";
    } else {
        binary_path := tprint("output/%", executable_name);
        platform_label := "unknown";
    }

    binary_bytes, read_ok := read_entire_file(binary_path, log_errors = false);
    if !read_ok {
        log_error("Release packaging failed: unable to read compiled binary '%'.\n", binary_path);
        return;
    }
    defer free(binary_bytes);

    digest := compute_fnv1a_64_digest(binary_bytes);
    builder: String_Builder;
    append(*builder, "cloc — Release Packaging Manifest\n");
    append(*builder, "=================================\n");
    print_to_builder(*builder, "Product        : cloc (Source Code Line Counting Utility)\n");
    print_to_builder(*builder, "Version        : 1.0.0\n");
    print_to_builder(*builder, "Platform       : %\n", platform_label);
    print_to_builder(*builder, "Artifact       : %\n", binary_path);
    print_to_builder(*builder, "Byte Length    : %\n", binary_bytes.count);
    print_to_builder(*builder, "FNV-1a-64 Hex  : %\n", formatInt(digest, base = 16, minimum_digits = 16));
    append(*builder, "Manual Page    : documentation/cloc.1\n");

    manifest_content := builder_to_string(*builder);
    defer free(manifest_content);

    if write_entire_file("output/release_manifest.txt", manifest_content) {
        print("Release manifest written to output/release_manifest.txt\n");
    } else {
        log_error("Failed to write output/release_manifest.txt.\n");
    }
}

build_target :: (executable_name: string, entry_source_path: string, is_release_build: bool, emit_manifest := false) {
    workspace := compiler_create_workspace(executable_name);
    if !workspace {
        log_error("Failed to create compiler workspace for '%'.\n", executable_name);
        exit(1);
    }

    options := get_build_options(workspace);
    options.output_type            = .EXECUTABLE;
    options.output_executable_name = executable_name;
    options.output_path            = "output";

    if is_release_build {
        set_optimization(*options, .OPTIMIZED);
    } else {
        set_optimization(*options, .DEBUG);
    }

    set_build_options(options, workspace);

    if emit_manifest {
        compiler_begin_intercept(workspace);
    }

    add_build_file(entry_source_path, workspace);

    if emit_manifest {
        while true {
            message := compiler_wait_for_message();
            if message.kind == .COMPLETE {
                break;
            }
        }
        compiler_end_intercept(workspace);
        write_release_manifest(executable_name);
    }
}

#scope_file

#import "Basic";
#import "Compiler";
#import "File";
