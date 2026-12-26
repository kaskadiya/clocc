// Source Code Line Counting Utility (cloc)
// Language Specification Registry

Block_Comment_Delimiter :: struct {
    opening_sequence: string;
    closing_sequence: string;
    supports_nesting: bool;
}

String_Literal_Delimiter :: struct {
    delimiter_character: u8;
    escape_character:    u8; // 0 indicates no escape character
}

Language_Syntax_Flags :: enum_flags u32 {
    NONE                          :: 0x0;
    JAI_HEREDOC_STRINGS           :: 0x1;
    RUST_RAW_STRINGS              :: 0x2;
    CSHARP_VERBATIM_STRINGS       :: 0x4;
    FORTRAN_FIXED_COLUMN_COMMENTS :: 0x8;
    COBOL_COLUMN_SEVEN_COMMENTS   :: 0x10;
}

Language_Specification :: struct {
    canonical_name:           string;
    file_extensions:          [] string;
    exact_filenames:          [] string;
    interpreter_names:        [] string;
    single_line_comments:     [] string;
    block_comments:           [] Block_Comment_Delimiter;
    string_delimiters:        [] String_Literal_Delimiter;
    ignore_case_in_comments:  bool;
    syntax_flags:             Language_Syntax_Flags;
}

Language_Registry :: struct {
    specifications:          [..] Language_Specification;
    extension_index_table:   Table(string, s64);
    filename_index_table:    Table(string, s64);
    interpreter_index_table: Table(string, s64);
    canonical_name_table:    Table(string, s64);
}

// Common reusable delimiter sets
C_STYLE_STRINGS :: String_Literal_Delimiter.[
    .{#char "\"", #char "\\"},
    .{#char "'",  #char "\\"},
];

DOUBLE_QUOTE_ONLY_STRINGS :: String_Literal_Delimiter.[
    .{#char "\"", #char "\\"},
];

JAVASCRIPT_STYLE_STRINGS :: String_Literal_Delimiter.[
    .{#char "\"", #char "\\"},
    .{#char "'",  #char "\\"},
    .{#char "`",  #char "\\"},
];

SQL_STYLE_STRINGS :: String_Literal_Delimiter.[
    .{#char "'", 0},
    .{#char "\"", 0},
];

NO_STRINGS :: String_Literal_Delimiter.[];

C_STYLE_SINGLE_LINE :: string.["//"];
HASH_SINGLE_LINE    :: string.["#"];
DASH_SINGLE_LINE    :: string.["--"];
SEMI_SINGLE_LINE    :: string.[";"];
PERCENT_SINGLE_LINE :: string.["%"];

C_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"/*", "*/", false},
];

NESTABLE_C_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"/*", "*/", true},
];

HTML_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"<!--", "-->", false},
];

HASKELL_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"{-", "-}", true},
];

OCAML_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"(*", "*)", true},
];

LUA_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"--[[", "]]", false},
];

RUBY_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"=begin", "=end", false},
];

POWERSHELL_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"<#", "#>", false},
];

PYTHON_STYLE_BLOCK :: Block_Comment_Delimiter.[
    .{"\"\"\"", "\"\"\"", false},
    .{"'''", "'''", false},
];

NO_SINGLE_LINE :: string.[];
NO_BLOCK       :: Block_Comment_Delimiter.[];
NO_FILENAMES   :: string.[];
NO_INTERPRETERS :: string.[];

register_language_specification :: (registry: *Language_Registry, specification: Language_Specification) {
    specification_index := registry.specifications.count;
    array_add(*registry.specifications, specification);

    lowercase_canonical := to_lower_copy(specification.canonical_name);
    table_set(*registry.canonical_name_table, lowercase_canonical, specification_index);

    for extension: specification.file_extensions {
        lowercase_extension := to_lower_copy(extension);
        if !table_contains(*registry.extension_index_table, lowercase_extension) {
            table_set(*registry.extension_index_table, lowercase_extension, specification_index);
        }
    }

    for filename: specification.exact_filenames {
        lowercase_filename := to_lower_copy(filename);
        if !table_contains(*registry.filename_index_table, lowercase_filename) {
            table_set(*registry.filename_index_table, lowercase_filename, specification_index);
        }
    }

    for interpreter: specification.interpreter_names {
        lowercase_interpreter := to_lower_copy(interpreter);
        if !table_contains(*registry.interpreter_index_table, lowercase_interpreter) {
            table_set(*registry.interpreter_index_table, lowercase_interpreter, specification_index);
        }
    }
}

initialize_default_language_registry :: (registry: *Language_Registry) {
    init(*registry.extension_index_table, 256);
    init(*registry.filename_index_table, 64);
    init(*registry.interpreter_index_table, 64);
    init(*registry.canonical_name_table, 128);

    // Systems and Compiled Languages
    register_language_specification(registry, .{
        canonical_name       = "Jai",
        file_extensions      = string.["jai"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
        syntax_flags         = .JAI_HEREDOC_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "C",
        file_extensions      = string.["c", "ec", "pgc"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "C++",
        file_extensions      = string.["cpp", "cc", "cxx", "c++", "ixx", "cppm"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "C/C++ Header",
        file_extensions      = string.["h", "hh", "hpp", "hxx", "h++", "inl"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "C#",
        file_extensions      = string.["cs"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
        syntax_flags         = .CSHARP_VERBATIM_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Rust",
        file_extensions      = string.["rs"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
        syntax_flags         = .RUST_RAW_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Go",
        file_extensions      = string.["go"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Zig",
        file_extensions      = string.["zig"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Odin",
        file_extensions      = string.["odin"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "D",
        file_extensions      = string.["d"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"/*", "*/", false}, .{"/+", "+/", true}],
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Nim",
        file_extensions      = string.["nim", "nims"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"#[", "]#", true}],
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Java",
        file_extensions      = string.["java"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Kotlin",
        file_extensions      = string.["kt", "kts"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Scala",
        file_extensions      = string.["scala", "sc"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Swift",
        file_extensions      = string.["swift"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Objective-C",
        file_extensions      = string.["m", "mm"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Dart",
        file_extensions      = string.["dart"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    // Scripting and Dynamic Languages
    register_language_specification(registry, .{
        canonical_name       = "Python",
        file_extensions      = string.["py", "pyw", "pyi"],
        interpreter_names    = string.["python", "python2", "python3"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = PYTHON_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "JavaScript",
        file_extensions      = string.["js", "mjs", "cjs"],
        interpreter_names    = string.["node", "nodejs", "deno", "bun"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "TypeScript",
        file_extensions      = string.["ts", "mts", "cts"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "JSX",
        file_extensions      = string.["jsx"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "TSX",
        file_extensions      = string.["tsx"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Ruby",
        file_extensions      = string.["rb", "rake", "gemspec"],
        exact_filenames      = string.["Rakefile", "Gemfile", "Vagrantfile"],
        interpreter_names    = string.["ruby"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = RUBY_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Perl",
        file_extensions      = string.["pl", "pm", "t"],
        interpreter_names    = string.["perl"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"=pod", "=cut", false}],
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "PHP",
        file_extensions      = string.["php", "phtml"],
        interpreter_names    = string.["php"],
        single_line_comments = string.["//", "#"],
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Lua",
        file_extensions      = string.["lua"],
        interpreter_names    = string.["lua", "luajit"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = LUA_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Bourne Shell",
        file_extensions      = string.["sh", "bash", "zsh", "ksh"],
        interpreter_names    = string.["sh", "bash", "zsh", "ksh", "dash", "ash"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "PowerShell",
        file_extensions      = string.["ps1", "psm1", "psd1"],
        interpreter_names    = string.["pwsh", "powershell"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = POWERSHELL_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "DOS Batch",
        file_extensions      = string.["bat", "cmd"],
        single_line_comments = string.["REM ", "rem ", "::"],
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
        ignore_case_in_comments = true,
    });

    // Functional and Academic Languages
    register_language_specification(registry, .{
        canonical_name       = "Haskell",
        file_extensions      = string.["hs", "lhs"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = HASKELL_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "OCaml",
        file_extensions      = string.["ml", "mli"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = OCAML_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "F#",
        file_extensions      = string.["fs", "fsi", "fsx"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = OCAML_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Elixir",
        file_extensions      = string.["ex", "exs"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Erlang",
        file_extensions      = string.["erl", "hrl"],
        single_line_comments = PERCENT_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Lisp",
        file_extensions      = string.["lisp", "lsp", "cl", "el", "scm", "rkt"],
        single_line_comments = SEMI_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"#|", "|#", true}],
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Clojure",
        file_extensions      = string.["clj", "cljs", "cljc", "edn"],
        single_line_comments = SEMI_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    // Scientific, Legacy, and Low-Level Languages
    register_language_specification(registry, .{
        canonical_name       = "Fortran",
        file_extensions      = string.["f", "for", "f77", "f90", "f95", "f03", "f08"],
        single_line_comments = string.["!"],
        block_comments       = NO_BLOCK,
        string_delimiters    = SQL_STYLE_STRINGS,
        syntax_flags         = .FORTRAN_FIXED_COLUMN_COMMENTS,
    });

    register_language_specification(registry, .{
        canonical_name       = "COBOL",
        file_extensions      = string.["cob", "cbl", "cpy"],
        single_line_comments = string.["*>"],
        block_comments       = NO_BLOCK,
        string_delimiters    = SQL_STYLE_STRINGS,
        syntax_flags         = .COBOL_COLUMN_SEVEN_COMMENTS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Pascal",
        file_extensions      = string.["pas", "pp", "dpr"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"(*", "*)", false}, .{"{", "}", false}],
        string_delimiters    = SQL_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Assembly",
        file_extensions      = string.["asm", "s", "S", "nasm"],
        single_line_comments = string.[";", "#", "//"],
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "R",
        file_extensions      = string.["r", "R"],
        interpreter_names    = string.["Rscript"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Julia",
        file_extensions      = string.["jl"],
        interpreter_names    = string.["julia"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"#=", "=#", true}],
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    // Query, Web, Markup, and Data Languages
    register_language_specification(registry, .{
        canonical_name       = "SQL",
        file_extensions      = string.["sql"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = SQL_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "HTML",
        file_extensions      = string.["html", "htm", "xhtml"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = HTML_STYLE_BLOCK,
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "XML",
        file_extensions      = string.["xml", "xsd", "xsl", "xslt", "svg", "plist", "csproj", "vcxproj"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = HTML_STYLE_BLOCK,
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "CSS",
        file_extensions      = string.["css"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "SCSS",
        file_extensions      = string.["scss", "sass", "less"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "JSON",
        file_extensions      = string.["json"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "YAML",
        file_extensions      = string.["yaml", "yml"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "TOML",
        file_extensions      = string.["toml"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "INI",
        file_extensions      = string.["ini", "cfg", "conf"],
        single_line_comments = string.[";", "#"],
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Markdown",
        file_extensions      = string.["md", "markdown", "mdown"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = HTML_STYLE_BLOCK,
        string_delimiters    = NO_STRINGS,
    });

    // Build Systems, Infrastructure, Shaders, and Hardware
    register_language_specification(registry, .{
        canonical_name       = "Makefile",
        file_extensions      = string.["mk", "mak", "makefile"],
        exact_filenames      = string.["Makefile", "makefile", "GNUmakefile"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "CMake",
        file_extensions      = string.["cmake"],
        exact_filenames      = string.["CMakeLists.txt"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"#[[", "]]", false}],
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Dockerfile",
        file_extensions      = string.["dockerfile"],
        exact_filenames      = string.["Dockerfile", "Containerfile"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Nix",
        file_extensions      = string.["nix"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "HCL",
        file_extensions      = string.["hcl", "tf", "tfvars"],
        single_line_comments = string.["#", "//"],
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Protocol Buffers",
        file_extensions      = string.["proto"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "GraphQL",
        file_extensions      = string.["graphql", "gql"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "GLSL",
        file_extensions      = string.["glsl", "vert", "frag", "comp", "geom", "tesc", "tese"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "HLSL",
        file_extensions      = string.["hlsl", "fx", "fxh"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Verilog",
        file_extensions      = string.["v", "sv", "svh", "vh"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "VHDL",
        file_extensions      = string.["vhd", "vhdl"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    // Additional Modern, Web Template, Scientific, and Domain-Specific Languages
    register_language_specification(registry, .{
        canonical_name       = "Svelte",
        file_extensions      = string.["svelte"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"<!--", "-->", false}, .{"/*", "*/", false}],
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Vue",
        file_extensions      = string.["vue"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"<!--", "-->", false}, .{"/*", "*/", false}],
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Astro",
        file_extensions      = string.["astro"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"<!--", "-->", false}, .{"/*", "*/", false}],
        string_delimiters    = JAVASCRIPT_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Jinja Template",
        file_extensions      = string.["jinja", "jinja2", "j2"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"{#", "#}", false}, .{"<!--", "-->", false}],
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Handlebars",
        file_extensions      = string.["hbs", "handlebars"],
        single_line_comments = NO_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"{{!--", "--}}", false}, .{"{{!", "}}", false}, .{"<!--", "-->", false}],
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Starlark",
        file_extensions      = string.["bzl", "star"],
        exact_filenames      = string.["BUILD", "BUILD.bazel", "WORKSPACE", "WORKSPACE.bazel", "MODULE.bazel"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = PYTHON_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Mojo",
        file_extensions      = string.["mojo", "🔥"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = PYTHON_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Lean",
        file_extensions      = string.["lean"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"/-", "-/", true}],
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Typst",
        file_extensions      = string.["typ"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "TeX",
        file_extensions      = string.["tex", "sty", "cls", "bib"],
        single_line_comments = PERCENT_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Ada",
        file_extensions      = string.["adb", "ads", "ada"],
        single_line_comments = DASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Prolog",
        file_extensions      = string.["pro", "prolog"],
        single_line_comments = PERCENT_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Solidity",
        file_extensions      = string.["sol"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Groovy",
        file_extensions      = string.["groovy", "gradle"],
        exact_filenames      = string.["Jenkinsfile"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = C_STYLE_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Crystal",
        file_extensions      = string.["cr"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Gleam",
        file_extensions      = string.["gleam"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "WGSL",
        file_extensions      = string.["wgsl"],
        single_line_comments = C_STYLE_SINGLE_LINE,
        block_comments       = NESTABLE_C_STYLE_BLOCK,
        string_delimiters    = NO_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "AWK",
        file_extensions      = string.["awk"],
        interpreter_names    = string.["awk", "gawk", "mawk", "nawk"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Fish Shell",
        file_extensions      = string.["fish"],
        interpreter_names    = string.["fish"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = C_STYLE_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "Tcl",
        file_extensions      = string.["tcl", "tk"],
        interpreter_names    = string.["tclsh", "wish"],
        single_line_comments = HASH_SINGLE_LINE,
        block_comments       = NO_BLOCK,
        string_delimiters    = DOUBLE_QUOTE_ONLY_STRINGS,
    });

    register_language_specification(registry, .{
        canonical_name       = "MATLAB",
        file_extensions      = string.["mat", "mlx"],
        single_line_comments = PERCENT_SINGLE_LINE,
        block_comments       = Block_Comment_Delimiter.[.{"%{", "%}", false}],
        string_delimiters    = SQL_STYLE_STRINGS,
    });
}

format_language_definitions_file :: (registry: *Language_Registry) -> string {
    builder: String_Builder;
    append(*builder, "# cloc — Language Specification Definitions\n");
    append(*builder, "# Format: [Language Name] followed by key = value directives.\n\n");

    for specification: registry.specifications {
        print_to_builder(*builder, "[%]\n", specification.canonical_name);

        if specification.file_extensions.count > 0 {
            append(*builder, "extensions = ");
            for extension, index: specification.file_extensions {
                if index > 0 append(*builder, ", ");
                append(*builder, extension);
            }
            append(*builder, "\n");
        }

        if specification.exact_filenames.count > 0 {
            append(*builder, "filenames = ");
            for filename, index: specification.exact_filenames {
                if index > 0 append(*builder, ", ");
                append(*builder, filename);
            }
            append(*builder, "\n");
        }

        if specification.interpreter_names.count > 0 {
            append(*builder, "interpreters = ");
            for interpreter, index: specification.interpreter_names {
                if index > 0 append(*builder, ", ");
                append(*builder, interpreter);
            }
            append(*builder, "\n");
        }

        if specification.single_line_comments.count > 0 {
            append(*builder, "single_line_comments = ");
            for prefix, index: specification.single_line_comments {
                if index > 0 append(*builder, ", ");
                append(*builder, prefix);
            }
            append(*builder, "\n");
        }

        for block: specification.block_comments {
            nesting_label := ifx block.supports_nesting then "nested" else "flat";
            print_to_builder(*builder, "block_comment = % % %\n",
                block.opening_sequence, block.closing_sequence, nesting_label);
        }

        append(*builder, "\n");
    }

    return builder_to_string(*builder);
}

split_comma_list_permanent :: (raw_value: string) -> [] string {
    items: [..] string;
    parts := split(raw_value, ",",, temp);
    for part: parts {
        trimmed := trim(part);
        if trimmed.count > 0 {
            array_add(*items, copy_string(trimmed));
        }
    }
    return items;
}

load_language_definitions_file :: (registry: *Language_Registry, file_path: string) -> bool {
    content, read_success := read_entire_file(file_path, log_errors = false);
    if !read_success {
        log_error("Unable to read language definitions file '%'.\n", file_path);
        return false;
    }
    defer free(content);

    has_active_spec := false;
    current_name: string;
    current_extensions: [..] string;
    current_filenames: [..] string;
    current_interpreters: [..] string;
    current_single_line: [..] string;
    current_blocks: [..] Block_Comment_Delimiter;

    commit_current_specification :: () #expand {
        if !has_active_spec return;

        specification: Language_Specification;
        specification.canonical_name       = copy_string(current_name);
        specification.file_extensions      = array_copy(current_extensions);
        specification.exact_filenames      = array_copy(current_filenames);
        specification.interpreter_names    = array_copy(current_interpreters);
        specification.single_line_comments = array_copy(current_single_line);
        specification.block_comments       = array_copy(current_blocks);
        specification.string_delimiters    = C_STYLE_STRINGS;

        register_language_specification(registry, specification);

        array_reset(*current_extensions);
        array_reset(*current_filenames);
        array_reset(*current_interpreters);
        array_reset(*current_single_line);
        array_reset(*current_blocks);
        has_active_spec = false;
    }

    cursor: s64 = 0;
    while cursor < content.count {
        line_start := cursor;
        while cursor < content.count && content[cursor] != #char "\n" && content[cursor] != #char "\r" {
            cursor += 1;
        }
        raw_line := slice(content, line_start, cursor - line_start);
        if cursor < content.count && content[cursor] == #char "\r" cursor += 1;
        if cursor < content.count && content[cursor] == #char "\n" cursor += 1;

        line := trim(raw_line);
        if line.count == 0 || line[0] == #char "#" continue;

        if line[0] == #char "[" && line[line.count - 1] == #char "]" {
            commit_current_specification();
            current_name = trim(slice(line, 1, line.count - 2));
            has_active_spec = current_name.count > 0;
            continue;
        }

        if !has_active_spec continue;

        equals_index := find_index_from_left(line, #char "=");
        if equals_index < 0 continue;

        directive_key   := trim(slice(line, 0, equals_index));
        directive_value := trim(advance(line, equals_index + 1));

        if directive_key == "extensions" {
            for item: split_comma_list_permanent(directive_value) array_add(*current_extensions, item);
        } else if directive_key == "filenames" {
            for item: split_comma_list_permanent(directive_value) array_add(*current_filenames, item);
        } else if directive_key == "interpreters" {
            for item: split_comma_list_permanent(directive_value) array_add(*current_interpreters, item);
        } else if directive_key == "single_line_comments" {
            for item: split_comma_list_permanent(directive_value) array_add(*current_single_line, item);
        } else if directive_key == "block_comment" {
            tokens := split(directive_value, " ",, temp);
            filtered: [..] string;
            filtered.allocator = temp;
            for token: tokens {
                trimmed := trim(token);
                if trimmed.count > 0 array_add(*filtered, trimmed);
            }
            if filtered.count >= 2 {
                delimiter: Block_Comment_Delimiter;
                delimiter.opening_sequence = copy_string(filtered[0]);
                delimiter.closing_sequence = copy_string(filtered[1]);
                delimiter.supports_nesting = filtered.count >= 3 && filtered[2] == "nested";
                array_add(*current_blocks, delimiter);
            }
        }
    }

    commit_current_specification();
    return true;
}

find_language_index_by_name :: (registry: *Language_Registry, language_name: string) -> s64, bool {
    lowercase_name := to_lower_copy(language_name,, temp);
    index, found := table_find(*registry.canonical_name_table, lowercase_name);
    return index, found;
}

find_language_index_by_extension :: (registry: *Language_Registry, extension: string) -> s64, bool {
    lowercase_extension := to_lower_copy(extension,, temp);
    index, found := table_find(*registry.extension_index_table, lowercase_extension);
    return index, found;
}

find_language_index_by_filename :: (registry: *Language_Registry, filename: string) -> s64, bool {
    lowercase_filename := to_lower_copy(filename,, temp);
    index, found := table_find(*registry.filename_index_table, lowercase_filename);
    return index, found;
}

find_language_index_by_interpreter :: (registry: *Language_Registry, interpreter: string) -> s64, bool {
    lowercase_interpreter := to_lower_copy(interpreter,, temp);
    index, found := table_find(*registry.interpreter_index_table, lowercase_interpreter);
    return index, found;
}

#scope_file

#import "Basic";
#import "File";
#import "String";
#import "Hash_Table";
