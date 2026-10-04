# aclida-doc — Schema-Only Multi-Format Documentation Tool

`aclida-doc` renders reference documentation from the **Command IR JSON dump
document** — the single lossless OpenCLI + Aclida superset export
(`"opencli": "0.1"` / `"schema": "aclida-2"`, ADR-0023 / ADR-0033) emitted by a
command's hidden `__dump-registry` subcommand. One binary produces two
formats, selected with `--format`:

* **man** (default) — groff `man(7)` pages, one per non-hidden command;
* **markdown** — GitHub Flavored Markdown (GFM/CommonMark) pages, one per
  non-hidden command.

Per ADR-0025 this is **one generic, format-neutral crate** (`libs/docgen`)
with **one binary** and **one shared schema core** — the strict `Json_Reader`,
`Model`, `Writer`, `Options`, `Errors`, the `Renderer` dispatcher, and the
shared `Filename` — over which the man and Markdown renderers are sibling
modules. Adding a format is an additive renderer module plus a format value,
never a new crate, binary, or manifest.

It is an **external, schema-only tool** (ADR-0024, Option C):

* it consumes **only the dump document** — never a live registry, never the
  in-memory Help IR, no registration API (FUNC-MAN-001, FUNC-MKDN-001);
* it **MUST NOT import any `Aclida.CLI.*` unit**; only the `libs/common`
  utilities crate (`Aclida.Results`) is in its dependency closure, enforced at
  project level (no `with "aclida_cli"` in any `.gpr`) and again after build
  by scanning every renderer's ALI dependency records (REQ-MAN-002,
  REQ-MKDN-001, `scripts/check_no_coupling.sh`);
* its JSON reader is **hand-rolled, strict, and purpose-built** for the known
  superset schema — no JSON library dependency, Result-pattern errors with
  path-precise diagnostics, no exceptions (REQ-MAN-001);
* shipped applications gain **no** `--man` / `--markdown` / `--help-man` /
  `--help-markdown` flag and no documentation-generation code — rendering
  happens outside the producing process (FUNC-MAN-003, FUNC-MKDN-003).

References: [`docs/adr/0023-pivot-first-command-ir-export.md`](../../docs/adr/0023-pivot-first-command-ir-export.md),
[`docs/adr/0024-renderers-as-external-schema-only-tools.md`](../../docs/adr/0024-renderers-as-external-schema-only-tools.md),
[`docs/adr/0025-multi-format-doc-tool-crate.md`](../../docs/adr/0025-multi-format-doc-tool-crate.md),
[`docs/requirements/man-pages.sdoc`](../../docs/requirements/man-pages.sdoc),
[`docs/requirements/markdown-docs.sdoc`](../../docs/requirements/markdown-docs.sdoc),
[`docs/tech-specs/man-page-generation.md`](../../docs/tech-specs/man-page-generation.md),
[`docs/tech-specs/markdown-doc-generation.md`](../../docs/tech-specs/markdown-doc-generation.md).

## The pipe recipes

```sh
# man pages (--format man is the default, so it may be omitted)
myapp __dump-registry | aclida-doc --output-dir man/
myapp __dump-registry | aclida-doc --format man --output-dir man/

# Markdown pages
myapp __dump-registry | aclida-doc --format markdown --output-dir docs/
```

Alternatively read the dump from a file (as the golden tests do):

```sh
aclida-doc --input test-data/dumps/doc_producer_demo.json --output-dir man/
aclida-doc --format markdown --input test-data/dumps/doc_producer_demo.json --output-dir docs/
```

One page per non-hidden command is written, named after the command path:
`{root}[-{sub}...].1` for man (section default `1`) and
`{root}[-{sub}...].md` for Markdown (separator default `-`, configurable and
shared by both formats). The root command's page is the navigation index for
Markdown — no separate `index.md` is emitted (FUNC-MKDN-004, §14 of the
tech spec). Richly documented CLIs produce richer pages —
`libs/cli/examples/doc_producer_demo/` is the purpose-built producer example
whose dump exercises every doc-relevant facet for both renderers
(REQ-MAN-006, REQ-MKDN-004).

## Options

```
usage: aclida-doc [options]

  --format FORMAT      output format: man | markdown (default: man)             REQ-MKDN-006
  --output-dir DIR     (REQUIRED) directory for generated pages (created if missing)
  --input FILE         read the dump from FILE instead of standard input
  --separator S        filename/reference separator, default "-"  (shared by both formats)
  --date YYYY-MM-DD    reproducibility date (man .TH date; accepted but unused by markdown)
  --verbose            surface unknown-member / tolerated-content warnings
  --help               usage text (exit 0)

  man-only (rejected under --format markdown):
  --section N          man section 1..9 (default: 1)                            FUNC-MAN-009
  --title T / --source S / --manual M   .TH field overrides                     FUNC-MAN-012
  --see-also NAME(S)   caller-supplied SEE ALSO entry, repeatable               FUNC-MAN-019
  --no-section NAME    suppress one optional man section, repeatable            FUNC-MAN-023
```

`--format`, `--output-dir`, `--input`, `--separator`, `--date`, `--verbose`,
and `--help` are **shared** by both formats (REQ-MKDN-006). The man-only flags
are **rejected as usage errors (exit 1) under `--format markdown`** rather than
silently ignored, so a script cannot believe section numbering or `.TH`
overrides mattered. An **unknown `--format` value is a usage error** (exit 1).

Validation notes: `--section` is constrained to 1..9 at the type level;
`--separator` is 1..4 printable-ASCII characters excluding `/ . \ SPACE` and
control characters; `--date` must match `YYYY-MM-DD`; `--see-also` parses a
non-empty name plus an optional `(S)`; unknown flags or positional arguments
are usage errors. An invalid `SOURCE_DATE_EPOCH` value is likewise a usage
error — a silent fallback would break reproducibility.

Repeated options (ADR-0029 occurrence policy): every option except
`--see-also` and `--no-section` may be given **at most once** — a repeat is a
framework usage error (`Error: Option '--format' cannot be used more than
once.`, exit 1). `--see-also` and `--no-section` are repeatable and take
exactly one value per occurrence (`--see-also 'git(1)' --see-also 'tar(1)'`).

Documenting repeatable options: a dump option carrying
`"x-aclida-occurrences": "repeatable"` renders like the CLI help — the value
placeholder gets the ASCII `...` suffix and the entry a "repeatable" note
(man: `(optional, repeatable)` / `(repeatable)` when required; Markdown: the
`repeatable` annotation part); a repeatable flag gets the note only.
`"last-wins"` and single options render no indicator (REQ-MAN-009,
FUNC-MKDN-008).

## Exit codes

| Exit | Meaning |
|------|---------|
| `0`  | pages written |
| `1`  | tool usage error (bad flag/value, unknown `--format`, a man-only flag under `--format markdown`, missing `--output-dir`, invalid `--section`/`--separator`/`--date`/`--see-also`/`--no-section`, unreadable input, invalid `SOURCE_DATE_EPOCH`) |
| `2`  | invalid dump (malformed JSON, envelope/schema violation, output-filename collision, renderer invariant) — diagnostics carry the `$.path` of the offending document location |
| `3`  | environment / write failure (output-dir creation failed, unwritable file, disk-full-class I/O) |

The contract is unchanged from the former man tool (0/1/2/3); the only new
exit-1 sources are the format selector's rejection cases (REQ-MKDN-006). A
non-`0`/`1` exit from *your* application (e.g. the dump subcommand failing) is
visible through the pipeline by the consumer, not disguised by this tool.

## Build

```sh
cd libs/docgen
alr build          # produces bin/aclida-doc
alr run -- --help  # or invoke ./bin/aclida-doc directly
```

## Single-backend build — deliberate exemption from the four-backend battery

The rest of the mono-repo builds against four `STRING_TYPE` backends
(`standard`, `wide_string`, `wide_wide_string`, `uxstring`). This crate is
deliberately **single-backend, plain `String`** (REQ-MAN-004 / REQ-MKDN-005,
tech spec §11):

* the tool never touches Aclida public APIs (REQ-MAN-002, REQ-MKDN-001), so
  **no `String_Type` can leak in** — there is no per-backend variation to
  exercise;
* its input is a **pure-ASCII UTF-8** byte document (dump policy
  REQ-IRJSON-009: uniform lowercase `\uXXXX` normalisation). The reader
  decodes those escapes to format-neutral UTF-8 text; the **man** renderer
  re-encodes to pure-ASCII ROFF (REQ-MAN-004), while the **Markdown** renderer
  emits UTF-8 directly (FUNC-MKDN-017);
* there is therefore **`Character_Type` at no boundary** and the four-backend
  battery has no target. Golden fixtures are **backend-independent by
  construction**: a single golden set per format, no per-backend variants
  (REQ-MKDN-005).

`libs/cli`'s multi-backend test discipline is unaffected — this crate is
outside it by design.

## Tests

```sh
# golden + unit suites (single backend-independent golden set per format)
cd libs/docgen/tests
alr build
./bin/aclida_docgen_tests

# regenerate the producer-fed dump fixtures and render BOTH formats (never
# automatic — reviewed drift only; `--force` re-pins goldens, REQ-MKDN-002)
./scripts/regen_fixtures.sh
./scripts/regen_fixtures.sh --force   # after reviewing the diff

# man parse-validity gate: groff -man (or mandoc/man) over every man page;
# prints a visible SKIP when no formatter is installed
./scripts/groff_gate.sh

# structural Markdown lint gate: markdownlint-cli2 / markdownlint / mdl over
# every generated .md page; prints a visible SKIP when none is installed
./scripts/markdown_lint.sh

# REQ-MAN-002 / REQ-MKDN-001 closure check: no `with "aclida_cli"` in any
# .gpr, and no Aclida.CLI dependency record in any built ALI file
./scripts/check_no_coupling.sh
```

Both gates print a **visible** `SKIP` when the tool is absent (never a silent
pass) and become strict under `ACLIDA_DOCGEN_STRICT=1` (CI) — a skip is then a
hard failure.

Fixtures under `test-data/dumps/` are generated by **real producers only**
(`showcase_app`, `doc_producer_demo`, `hello_world` — via their
`__dump-registry`), never hand-written JSON, and are **shared by both
formats**. Pinned goldens live in per-format trees under
`test-data/goldens/{man,markdown}/<producer>/`.

## Sample pages

### Man

Excerpt of a real, generated page — the root of `showcase_app`
(`test-data/goldens/man/showcase_app/showcase_app.1`, generated by
`scripts/regen_fixtures.sh` from `showcase_app __dump-registry`):

```roff
.\" Generated from the Command IR JSON dump by aclida-doc; do not edit.
.TH SHOWCASE_APP 1 "2026-09-24" "showcase_app 0.1.0" "Aclida Showcase"
.SH NAME
showcase_app \- Showcase of every Aclida CLI feature
.SH SYNOPSIS
showcase_app [\fICOMMAND\fR] [\fIOPTIONS\fR]
.SH DESCRIPTION
showcase_app is a synthetic command\-line tool whose only purpose is to
exercise every public feature of the Aclida CLI framework in a single example.
.SH OPTIONS
.TP
.B \fB\-d, \-\-debug\fR
Increase debug verbosity (repeat for more) (optional, repeatable) [default: false] [env: SHOWCASE_DEBUG]
.TP
.B \fB\-\-[no-]use-cache\fR
(DEPRECATED: on by default since 0.4.0 drop the flag) Use the on\-disk cache (optional) [default: true] [env: SHOWCASE_USE_CACHE]
.TP
.B \fB\-h, \-\-[no-]help\fR
Display this help message and exit (optional)
.SS "Output options:"
Settings that affect how results are rendered.
.TP
.B \fB\-v, \-\-[no-]verbose\fR
Enable verbose diagnostics (optional) [default: false] [env: SHOWCASE_VERBOSE]
```

The full page then carries `ARGUMENTS`, `CONSTRAINTS` (the root-scoped argument
constraints as English rules, on the root page and on the page of each command
that owns an involved argument), `SUBCOMMANDS` (`.BR` cross-references to every
generated child page), `SHORTCUTS` (root only), `ENVIRONMENT` (the dump's
effective, prefix-resolved variable names, rendered verbatim, plus the standalone
entries with their required / kind / default / allowed / sensitive / presence-mode
facts, grouped by category), `FILES`, `EXAMPLES`, `EXIT STATUS` (from the
declared `exitCodes` facet), `STANDARDS`, `HISTORY`, `NOTES` (the epilogue, root
only), `BUGS`, the application's custom sections (their declared title,
upper-cased), `METADATA` (root only), `AUTHORS` (from the `info.x-aclida-authors`
facet, closed by the `info.contact` line), `COPYRIGHT` (the `info.license`, root
only) and `SEE ALSO` (parent, siblings, the command's `x-aclida-see-also` entries
and the `--see-also` extras) — the root `DESCRIPTION` ends with the value
precedence when value providers are registered; an enumeration with per-value
descriptions or aliases gets a values block instead of the `Allowed:` token. Section
presence follows the dump document (conditional omission, no empty heads);
`--no-section` also suppresses `CONSTRAINTS`, `SHORTCUTS`, `NOTES`, `METADATA`,
`FILES`, `STANDARDS`, `HISTORY`, `BUGS`, `CUSTOM_SECTIONS` (all custom sections)
and `COPYRIGHT`. The `.TH` fields and the section follow the precedence
option (`--section`, `--title`, `--source`, `--manual`) > the dump's
`info.x-aclida-man` > the derived default (ADR-0035). The complete shape is
pinned byte-exactly by the man golden fixtures.

### Markdown

The root page of `showcase_app` (`showcase_app.md`) is also the navigation
index — there is no separate `index.md`. Excerpt of the real, generated page
(`test-data/goldens/markdown/showcase_app/showcase_app.md`, generated by
`scripts/regen_fixtures.sh` from `showcase_app __dump-registry`):

````markdown
<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `showcase_app`

Showcase of every Aclida CLI feature

Version 0.1.0

Authors: Aclida Contributors, Aclida Showcase Team

Contact: Aclida maintainers <maintainers@example.com>, <https://example.com/showcase_app>

## Usage

```
showcase_app [COMMAND] [OPTIONS]
```

## Description

showcase\_app is a synthetic command-line tool whose only purpose is to
exercise every public feature of the Aclida CLI framework in a single example.

## Options

| Option | Description |
| --- | --- |
| `--debug, -d` | Increase debug verbosity (repeat for more) (repeatable; default: false; env: SHOWCASE_DEBUG) |
| `--use-cache` | Use the on-disk cache (default: true; env: SHOWCASE_USE_CACHE; deprecated: on by default since 0.4.0 drop the flag) |
| `--help, -h` | Display this help message and exit |

**Output options:**
Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--verbose, -v` | Enable verbose diagnostics (default: false; env: SHOWCASE_VERBOSE) |
| `--quiet, -q` | Suppress all non-error output (default: false; env: SHOWCASE_QUIET) |
| `-u` | Useless flag to show deprecation without description (default: false; deprecated) |
| `--config-file, -c CONFIG_FILE` | Path to an alternate configuration file (env: SHOWCASE_CONFIG) |

## Commands

| Command | Description |
| --- | --- |
| [`showcase_app install`](showcase_app-install.md) | Install a package from the registry |
| [`showcase_app remove`](showcase_app-remove.md) | Remove one or more installed packages |
| [`showcase_app config`](showcase_app-config.md) | Inspect or modify configuration keys |
| [`showcase_app tag`](showcase_app-tag.md) | Apply a typed label to a build artefact |
| [`showcase_app stats`](showcase_app-stats.md) | Show filesystem statistics for one or more paths |
| [`showcase_app concepts`](showcase_app-concepts.md) | Background reading on the domain model (topic) |
| [`showcase_app recipes`](showcase_app-recipes.md) | Step-by-step task walkthroughs (topic) |
| [`showcase_app shortcut`](showcase_app-shortcut.md) | Manage argv token expansion shortcuts |
| [`showcase_app help`](showcase_app-help.md) | Display help for a command |
| [`showcase_app version`](showcase_app-version.md) | Display version information |
| [`showcase_app completion`](showcase_app-completion.md) | Generate shell completion scripts |
````

The full root page then carries `## Constraints` (the same English rules as the
man page), `## Shortcuts`, `## Environment` (the effective, prefix-resolved
variable names plus the standalone `x-aclida-environments` entries, each with
one consolidated suffix), `## Files`, `## Exit status` (from the declared
`exitCodes` facet), `## Standards`, `## History`, `## Notes` (the epilogue),
`## Bugs`, the custom sections (title as declared), `## Metadata` (a name /
value table), `## License` and `## See also` (the `x-aclida-see-also` entries) —
section presence follows the dump document (conditional omission, no empty
heads); an enumeration with per-value details gets an `Allowed values for ...:`
list after its table. No YAML front matter is emitted. The complete shape is
pinned byte-exactly by the Markdown golden fixtures.

Every page is its own document: H1 is the command (or the application on the
root page), H2 is every section, and sections whose facet is absent are
omitted entirely — no empty headings, tables, or placeholders (FUNC-MKDN-019).
Cross-links are **relative file paths** (`showcase_app-install.md`), and the
same shared `Filename.Page_Name` derives both the link and the file, so a
link can never drift from the page it names. A subcommand page additionally
carries `## Options inherited from parent commands`, `## Arguments`,
`## Examples`, and `## See also` when its dump facets warrant them. The
complete shape is pinned byte-exactly by the Markdown golden fixtures.

## mdoc(7) — reserved follow-up

Support for the BSD `mdoc(7)` macro package is a reserved, opt-in follow-up on
this same tool (FUNC-MAN-027). No placeholder flag is offered today: adding
`--format man|mdoc` later is additive in a pre-release tool, and the
`Aclida_Docgen.Roff` / future `Aclida_Docgen.Mdoc` package boundary is the seam.

## License

Apache-2.0 WITH LLVM-exception — same as the rest of Aclida.
