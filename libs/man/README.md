# aclida-man — Schema-Only Man Page Renderer

`aclida-man` renders **groff `man(7)` pages** from the **Command IR JSON dump
document** — the single lossless OpenCLI + Aclida superset export
(`"opencli": "0.1"` / `"schema": "aclida-1"`, ADR-0023) emitted by a
command's hidden `__dump-registry` subcommand.

It is an **external, schema-only tool** (ADR-0024, Option C):

* it consumes **only the dump document** — never a live registry, never the
  in-memory Help IR, no registration API (FUNC-MAN-001);
* it **MUST NOT import any `Aclida.CLI.*` unit**; only the `libs/common`
  utilities crate (`Aclida.Results`) is in its dependency closure, enforced at
  project level (no `with "aclida_cli"` in any `.gpr`) and again after build
  by scanning ALI dependency records (REQ-MAN-002, `scripts/check_no_coupling.sh`);
* its JSON reader is **hand-rolled, strict, and purpose-built** for the known
  superset schema — no JSON library dependency, Result-pattern errors with
  path-precise diagnostics, no exceptions (REQ-MAN-001);
* shipped applications gain **no** `--man` / `--help-man` flag and no
  man-generation code — rendering happens outside the producing process
  (FUNC-MAN-003).

References: `docs/adr/0023-pivot-first-command-ir-export.md`,
`docs/adr/0024-renderers-as-external-schema-only-tools.md`,
`docs/requirements/man-pages.sdoc`,
`docs/tech-specs/man-page-generation.md`.

## The pipe recipe

```sh
myapp __dump-registry | aclida-man --output-dir man/
```

Alternatively read the dump from a file (as the golden tests do):

```sh
aclida-man --input test-data/dumps/doc_producer_demo.json --output-dir man/
```

One page per non-hidden command is written, named `{root}[-{sub}...].1`
(separator default `-`, configurable). Richly documented CLIs produce richer
pages — `libs/cli/examples/doc_producer_demo/` is the purpose-built producer
example whose dump exercises every doc-relevant facet (REQ-MAN-006).

## Options

```
usage: aclida-man [options]

  --output-dir DIR     (REQUIRED) directory for generated pages (created if missing)
  --input FILE         read the dump from FILE instead of standard input
  --section N          man section 1..9 (default: 1)
  --separator S        filename/reference separator (default "-")
  --title T            override the .TH title on the root page
  --source S           override .TH source (default: "<title> <version>")
  --manual M           override .TH manual (default: "<title>")
  --date YYYY-MM-DD    override .TH date (else SOURCE_DATE_EPOCH, else today UTC)
  --see-also NAME(S)   caller-supplied SEE ALSO entry, repeatable;
                       omitted "(S)" section binds to --section
  --no-section NAME    suppress one optional section, repeatable/
                       comma-separated: ENVIRONMENT, EXAMPLES, EXIT_STATUS,
                       SEE_ALSO, AUTHORS, SUBCOMMANDS (mandatory sections
                       are rejected as usage errors)
  --verbose            surface unknown-member / tolerated-content warnings
  --help               usage text (exit 0)
```

Validation notes: `--section` is constrained to 1..9 at the type level;
`--separator` is 1..4 printable-ASCII characters excluding `/ . \ SPACE` and
control characters; `--date` must match `YYYY-MM-DD`; unknown flags or
positional arguments are usage errors. An invalid `SOURCE_DATE_EPOCH` value is
likewise a usage error — a silent fallback would break reproducibility.

## Exit codes

| Exit | Meaning |
|------|---------|
| `0`  | pages written |
| `1`  | tool usage error (bad flag/value, missing `--output-dir`, invalid `--section`/`--separator`/`--date`/`--see-also`/`--no-section`, unreadable input, invalid `SOURCE_DATE_EPOCH`) |
| `2`  | invalid dump (malformed JSON, envelope/schema violation, output-filename collision) — diagnostics carry the `$.path` of the offending document location |
| `3`  | environment / write failure (output-dir creation failed, unwritable file, disk-full-class I/O) |

A non-`0`/`1` exit from *your* application (e.g. the dump subcommand failing)
is visible through the pipeline by the consumer, not disguised by this tool.

## Build

```sh
cd libs/man
alr build          # produces bin/aclida-man
alr run -- --help  # or invoke ./bin/aclida-man directly
```

## Single-backend build — deliberate exemption from the four-backend battery

The rest of the mono-repo builds against four `STRING_TYPE` backends
(`standard`, `wide_string`, `wide_wide_string`, `uxstring`). This crate is
deliberately **single-backend, plain `String`** (REQ-MAN-004 / tech spec §11):

* the tool never touches Aclida public APIs (REQ-MAN-002), so **no
  `String_Type` can leak in** — there is no per-backend variation to exercise;
* its input is a **pure-ASCII UTF-8** byte document (dump policy
  REQ-IRJSON-009: uniform lowercase `\uXXXX` normalisation) and its output is
  **pure-ASCII ROFF** (REQ-MAN-004: non-ASCII content is represented by groff
  Unicode escapes, losslessly, FUNC-MAN-014);
* there is therefore **`Character_Type` at no boundary** and the four-backend
  battery has no target. Golden fixtures are **backend-independent by
  construction**: one golden set, no per-backend variants.

`libs/cli`'s multi-backend test discipline is unaffected — this crate is
outside it by design.

## Tests

```sh
# golden + unit suites (single backend-independent golden set)
cd libs/man/tests
alr build
./bin/aclida_man_tests

# regenerate the producer-fed dump fixtures (never automatic — reviewed drift
# only; commits a changed fixture are explicit decisions, REQ-MAN-006)
./scripts/regen_fixtures.sh        # builds the producers, re-dumps, prints a diffstat

# parse-validity gate: groff -man (or man -l) over every generated page;
# prints a visible SKIP when neither formatter is installed (strict under
# ACLIDA_MAN_STRICT=1)
./scripts/groff_gate.sh

# REQ-MAN-002 closure check: no `with "aclida_cli"` in any .gpr, and no
# Aclida.CLI dependency record in any built ALI file
./scripts/check_no_coupling.sh
```

Fixtures under `test-data/dumps/` are generated by **real producers only**
(`showcase_app`, `doc_producer_demo`, `hello_world` — via their
`__dump-registry`), never hand-written JSON. Pinned goldens live under
`test-data/goldens/`.

## Sample page

Excerpt of a real, generated page — the root of `showcase_app`
(`test-data/goldens/showcase_app/showcase_app.1`, generated by
`scripts/regen_fixtures.sh` from `showcase_app __dump-registry`):

```roff
.\" Generated from the Command IR JSON dump by aclida-man; do not edit.
.TH SHOWCASE_APP 1 "2026-09-24" "showcase_app 0.1.0" "showcase_app"
.SH NAME
showcase_app \- Showcase of every Aclida CLI feature
.SH SYNOPSIS
showcase_app [\fICOMMAND\fR] [\fIOPTIONS\fR]
.SH DESCRIPTION
showcase_app is a synthetic command\-line tool whose only purpose is to
exercise every public feature of the Aclida CLI framework in a single example.
.SH OPTIONS
.SS "Output options:"
.TP
.B \fB\-\-verbose, \-v\fR
Enable verbose diagnostics [default: false; env: SHOWCASE_VERBOSE]
```

The full page then carries `SUBCOMMANDS` (`.BR` cross-references to every
generated child page), `ENVIRONMENT` (the dump's effective, prefix-resolved
variable names, rendered verbatim), `EXIT STATUS` (from the declared
`exitCodes` facet) and `AUTHORS` (from the `info.x-aclida-authors` facet) —
section presence follows the dump document (conditional omission, no empty
heads).  The complete shape is pinned byte-exactly by the golden fixtures.

## mdoc(7) — reserved follow-up

Support for the BSD `mdoc(7)` macro package is a reserved, opt-in follow-up on
this same tool (FUNC-MAN-027). No placeholder flag is offered today: adding
`--format man|mdoc` later is additive in a pre-release tool, and the
`Aclida_Man.Roff` / future `Aclida_Man.Mdoc` package boundary is the seam.

## License

Apache-2.0 WITH LLVM-exception — same as the rest of Aclida.
