# How To: Generate Man Pages

This guide shows how to produce and install Unix man pages (`man(7)`) for an
Aclida application, using the external `aclida-doc` renderer with `--format man`
(the default). The same tool also renders Markdown — see
[Generate Markdown Documentation](markdown-docs.md).

## Problem

You want your CLI documented the Unix way — one man page per command,
installable in `/usr/share/man/man1` and readable with `man(1)` — **without**
shipping any documentation-generation code inside your application binary.

## Solution

Man pages in Aclida are a **build/packaging-time step**, not a runtime feature:
the application exports its registry once, and an external tool renders the
pages from that export (ADR-0023/ADR-0024). Your app gains no `--man` flag and
contains no man-page code.

### 1. Make the registry doc-rich

The renderer can only document what the dump carries, and the dump carries what
you declare. The usual sources:

```ada
Root.Set_Version (App, To_String_Type ("1.2.0"));      --  .TH source field
Root.Set_Authors (App, [To_String_Type ("Your Name")]); --  AUTHORS section
Root.Set_Long_Description (App, ...);                   --  DESCRIPTION body
Root.Set_Env_Prefix (App, To_String_Type ("MYAPP"));    --  ENVIRONMENT names
Root.Add_Exit_Code (App, 69, To_String_Type ("Service unavailable (EX_UNAVAILABLE)")); --  EXIT STATUS
```

**Reserved exit codes.** The framework reserves the codes it emits for its own
reasons — `2` (`Exit_Usage_Error`), `3` (`Exit_Internal`), `4`
(`Exit_Hook_Rejected`), `64` (`EX_USAGE`) and `78` (`EX_CONFIG`) — under every
style. Declaring one is rejected: the `Add_Exit_Code` overload carrying an
`Exit_Code_Declaration_Status` result reports `Rejected_Reserved`, and the
plain form fails its precondition. Install a bundle with
`Set_Exit_Code_Style` to document the conventional codes; `0`, `1` and `70`
stay declarable. See [Exit codes](../reference/api-exit-codes.md).

**Documentation facts** (ADR-0035) go into the dump and the pages, not into
`--help`. On the root: `Set_License`, `Set_Contact`, and the `.TH` defaults
`Set_Man_Section`, `Set_Man_Title`, `Set_Man_Source`, `Set_Man_Manual` (an
`aclida-doc` option overrides each one). Per command (`Command_Id`):
`Add_See_Also` (SEE ALSO), `Add_File` (FILES), `Add_Standard` (STANDARDS),
`Set_Bugs` (BUGS), `Set_History` (HISTORY) and `Add_Custom_Section`.

Every option description becomes the text under `OPTIONS`; categories
(`Category =>` on a factory or `Set_Category` on a command) become `.SS`
headings; a `Make_Topic` help topic becomes its own page. Commands or options
marked `Hidden` are excluded from generation.

`libs/cli/examples/doc_producer_demo/` is the reference application — read its
`doc_producer_demo.adb` for one worked registration per facet.

### 2. Export the registry

```sh
./myapp __dump-registry
```

This hidden subcommand prints the **Command IR JSON dump** (`schema:
"aclida-2"`) to stdout and exits 0. It is the single documentation artifact:
lossless, deterministic, and valid for any conformant consumer.

### 3. Render the pages

```sh
myapp __dump-registry | aclida-doc --output-dir man/
# --format man is the default; spelling it out is equivalent:
myapp __dump-registry | aclida-doc --format man --output-dir man/
# or from a saved dump:
aclida-doc --input dump.json --output-dir man/
```

One page is written per non-hidden command, named after the command path:

```
man/myapp.1
man/myapp-config.1        # nested commands accumulate path segments
man/myapp-config-get.1
```

`--output-dir` is required; `--section` (1..9, default 1), `--separator`,
`--title`/`--source`/`--manual`/`--date`, `--see-also` and `--no-section`
tune the run. See the [tool README](../../../libs/docgen/README.md) for the full
option and exit-code table. An `aclida-doc` process exit code of `1` means a
usage error; `2` means the dump itself was rejected. The man-only flags
(`--section`, `--title`/`--source`/`--manual`, `--see-also`, `--no-section`) are
rejected under `--format markdown`.

### 4. Install

```sh
install -m 644 man/greet.1 /usr/share/man/man1/greet.1
mandb                      # Linux; makewhatis on BSD
man greet                  # NAME/SYNOPSIS/DESCRIPTION/OPTIONS, plus any
                           # conditional sections you declared data for
```

For local packaging (Homebrew, Debian, BSD ports) the same files drop into the
package's `man` directory — this is where the tool shines, since packaging
never runs the application.

## Which metadata lands in which section

| You declare | Dump facet | Man page surface |
|---|---|---|
| `Set_Version` | `info.version` | `.TH` source (`myapp 1.2.0`) |
| `Set_Authors` / `Add_Author` | `info.x-aclida-authors` | `AUTHORS` section + `.TH` attribution |
| description / `Set_Long_Description` | `description` / `longDescription` | `NAME` one-liner / `DESCRIPTION` body |
| `Set_Env_Prefix` or explicit env name | `x-aclida-env` (effective names) | `ENVIRONMENT` — names rendered **verbatim**, never re-derived |
| `Add_Exit_Code` | `exitCodes[]` | `EXIT STATUS` |
| option categories (`Category =>`) | `x-aclida-category` | `.SS` subgroup inside `OPTIONS` |
| inheritable parent options | ancestor options in the dump tree | `OPTIONS INHERITED FROM PARENT COMMANDS` |
| `Hidden` command/option | `hidden` | excluded from generation |
| prerequisites | `x-aclida-prerequisites[]` | carried in the dump (not rendered today) |

Section presence **follows the document**: no declared env bindings produces no
`ENVIRONMENT` section, no exit codes no `EXIT STATUS`, no authors no `AUTHORS`
— empty sections are never emitted.

## Worked example: `doc_producer_demo`

```sh
cd libs/cli/examples/doc_producer_demo
alr build

# 1. Inspect what will be documented (authors, env shapes, exit codes, topic)
./bin/doc_producer_demo --help

# 2. Render the pages
./bin/doc_producer_demo __dump-registry | aclida-doc --output-dir man/

# 3. See the full command tree, including the 3-level nesting
ls man/
#   doc_producer_demo.1
#   doc_producer_demo-config.1
#   doc_producer_demo-config-get.1
#   doc_producer_demo-config-set.1
#   doc_producer_demo-serve.1
#   doc_producer_demo-collect.1
#   doc_producer_demo-sync.1
#   doc_producer_demo-pipeline.1     # help topic rendered as a page

man -l man/doc_producer_demo-serve.1   # contains EXIT STATUS 0/69/74
```

The `_introspect` hidden command gets **no** page — that is the intended
exclusion, not a bug.

## Reproducible builds

The `.TH` date defaults to today (UTC), so two runs on different days differ in
that one field. For byte-stable output (CI caches, VCS-committed pages):

```sh
SOURCE_DATE_EPOCH=1767225600 myapp __dump-registry | aclida-doc --output-dir man/
# or pin the date explicitly:
myapp __dump-registry | aclida-doc --output-dir man/ --date 2026-12-31
```

An invalid `SOURCE_DATE_EPOCH` value is rejected (usage error) rather than
silently fallback — reproducibility is a promise, not an accident.

## Troubleshooting

* **A section is missing or empty.** Presence follows the dump. No `ENVIRONMENT`
  → declare env bindings (`Set_Env_Prefix` or explicit env names). No
  `EXIT STATUS` → call `Add_Exit_Code`. No `AUTHORS` → call
  `Set_Authors`/`Add_Author`. The renderer invents nothing (llr_22_man_pages.28).
* **Environment names lack your prefix.** With a prefix configured, names reach
  the renderer already resolved (`DOCGEN_LOG_LEVEL`, not `log-level`);
  the tool never re-derives them. Check that you call `Set_Env_Prefix` before
  `Run`, and do not expect the tool to apply any case/prefix transform itself.
* **`aclida-doc` exits 2.** The dump was rejected as invalid (malformed JSON or
  a schema violation); the diagnostic names the `$.path` inside the document.
  You are probably piping output from a mismatched Aclida version — regenerate
  the dump with the same build that ships the tool.
* **`aclida-doc` exits 1 under CI.** Check `--output-dir` is passed, section
  /date/separator values validate, and `SOURCE_DATE_EPOCH` (if set) is a plain
  integer.
* **Hidden command has no page.** Intended (llr_22_man_pages.4). Un-hide the command
  if it deserves documentation.
* **groff shows odd glyphs for non-ASCII text.** Upgrade to modern groff
  (≥ 1.20); the tool emits pure-ASCII ROFF with Unicode character escapes.
* **Two runs differ only in the `.TH` date.** Not a determinism bug — pin the
  date (above) when you need byte-identical trees.

## See Also

- [Tool README: aclida-doc](../../../libs/docgen/README.md) — options, exit codes, tests
- [How To: Generate Markdown Documentation](markdown-docs.md) — the same dump, GFM output
- [Engineer walkthrough: doc_producer_demo](../../../libs/cli/examples/doc_producer_demo/README.md) — facet checklist app
- [Requirements: man pages](../../../requirements/llr/llr_22_man_pages.yaml) — `llr_22_man_pages` (legacy `docs/requirements/man-pages.sdoc` is lineage only)
- [Requirements: Command IR dump](../../../requirements/llr/llr_21_command_ir_json_dump.yaml) — `llr_21_command_ir_json_dump` (legacy `.sdoc` is lineage only)
- Customize Help Output (planned) - the in-framework help pipeline
