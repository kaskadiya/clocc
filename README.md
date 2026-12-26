# cloc

Source code line counting utility written in Jai.

`cloc` traverses files and directories, classifies source files by filename, extension, or `#!` shebang, skips binary and duplicate files, and counts physical blank lines, comment lines, and lines of code across 75+ programming and markup languages. It runs on Windows, Linux, and macOS.

## Building

Requires the `jai` compiler on `PATH`.

```
jai build.jai                     # Debug executable (output/cloc)
jai build.jai - -release          # Optimized executable (output/cloc)
jai build.jai - -package          # Release executable and output/release_manifest.txt
jai build.jai - -verification     # Automated test suite (output/verification_suite)
jai build.jai - -benchmark -release  # Synthetic benchmark harness (output/benchmark_harness)
```

## Usage

```
cloc [options] <file_or_directory> [...]
cloc --diff [options] <source_a> <source_b>
cloc --sum-reports [options] <report_1.json> [<report_2.json> ...]
cloc --stdin-name=<filename> [options]
```

### Examples

```
cloc .
cloc source/main.jai
cloc --by-file source
cloc --by-percent=c --sort-by=files .
cloc --json --out=report.json .
cloc --csv .
cloc --md .
cloc --exclude-dir=tests,build --include-lang=Jai,C .
cloc --vcs=git .
cloc --respect-gitignore .
cloc --diff dir_old dir_new
cloc --diff --by-file dir_old dir_new
cloc --sum-reports part_a.json part_b.json
cat main.jai | cloc --stdin-name=main.jai
```

## Options

### Output

| Option | Description |
| :--- | :--- |
| `--by-file` | Report counts per file instead of per language. Also works with `--diff`. |
| `--by-file-by-lang` | Print both language summary and per-file tables. |
| `--by-percent=<c\|cm\|cb\|cmb>` | Add a percentage column based on code (`c`), code+comments (`cm`), code+blank (`cb`), or all lines (`cmb`). |
| `--sort-by=<criterion>` | Sort language summary by `code`, `files`, `blank`, `comment`, or `name`. |
| `--json`, `--csv`, `--xml`, `--md`, `--yaml`, `--sql` | Select output format. |
| `--out=<file>`, `--report-file=<file>` | Write report to `<file>` instead of standard output. |
| `--ignored=<file>` | Write skipped files and reasons to `<file>`. |
| `-q`, `--quiet` | Omit banner and timing header. |

### Selection, VCS, and Comparison

| Option | Description |
| :--- | :--- |
| `--diff` | Compare two files or directories and report same, modified, added, and removed counts. |
| `--sum-reports` | Combine two or more JSON reports into one summary. |
| `--stdin-name=<filename>` | Read source text from standard input and classify it using `<filename>`. |
| `--vcs=git` | Enumerate tracked files using `git ls-files`. |
| `--respect-gitignore` | Skip paths matched by `.gitignore` files. |
| `--processes=<N>` | Worker thread count (`0` = automatic, `1` = single-threaded). |
| `--match-f=<pattern>`, `--not-match-f=<pattern>` | Include or exclude files matching a wildcard or substring pattern. |
| `--match-d=<pattern>`, `--not-match-d=<pattern>` | Include or exclude directories matching a wildcard or substring pattern. |
| `--exclude-dir=<d1,d2,...>` | Exclude directories by name. |
| `--exclude-ext=<e1,e2,...>`, `--include-ext=<e1,e2,...>` | Exclude or include files by extension. |
| `--exclude-lang=<l1,l2,...>`, `--include-lang=<l1,l2,...>` | Exclude or include files by language name. |
| `--force-lang=<lang>[,<ext>]` | Override language classification globally or for one extension. |
| `--read-lang-def=<file>` | Load additional language definitions from `<file>`. |
| `--write-lang-def=<file>` | Export current language definitions to `<file>`. |
| `--max-file-size=<MB>` | Skip files larger than `<MB>` megabytes (default: `100`). |
| `--skip-uniqueness` | Do not skip duplicate files with identical content. |
| `--follow-links` | Follow symbolic links during directory traversal. |

### Information

| Option | Description |
| :--- | :--- |
| `--show-lang` | List all supported languages and extensions. |
| `--version` | Print program version and company identification. |
| `-h`, `--help` | Print command-line usage. |

## Repository Layout

- `build.jai` — Build and packaging metaprogram.
- `source/` — Program source modules.
- `tests/` — Verification suite and benchmark harness.
- `documentation/cloc.1` — Manual page.
