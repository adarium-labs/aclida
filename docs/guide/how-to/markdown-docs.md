# How To: Generate Markdown Documentation

This guide shows how to produce GitHub Flavored Markdown (GFM/CommonMark)
reference documentation for an Aclida application, using the external
`aclida-doc` renderer with `--format markdown`.

## Problem

You want your CLI documented as Markdown — one page per command, ready for a
static-site generator (MkDocs, Hugo, Docusaurus, mdBook, Jekyll) — **without**
shipping any documentation-generation code inside your application binary.

## Prerequisites

* An Aclida application that builds with `alr` — every Aclida root command
  already exposes the hidden `__dump-registry` subcommand, so no producer-side
  change is needed (llr_21_command_ir_json_dump.11).
* The `aclida-doc` tool built once from the mono-repo:

  ```sh
  cd libs/docgen
  alr build          # produces bin/aclida-doc
  ```

* Optional: a structural Markdown linter (`markdownlint-cli2`, `markdownlint`,
  or `mdl`) if you want the lint gate to run instead of printing a visible
  skip.

## Solution

Markdown docs in Aclida are a **build/packaging-time step**, not a runtime
feature: the application exports its registry once, and an external tool
renders the pages from that export (ADR-0023/ADR-0024/ADR-0025). Your app gains
no `--markdown` or `--help-markdown` flag and contains no Markdown-generation
code (llr_23_markdown_docs.5-6).

### 1. Make the registry doc-rich

The renderer can only document what the dump carries, and the dump carries what
you declare. The usual sources:

```ada
Root.Set_Version (App, To_String_Type ("1.2.0"));        --  "Version 1.2.0" header line
Root.Set_Authors (App, [To_String_Type ("Your Name")]);  --  "Authors: ..." header line
Root.Set_Long_Description (App, ...);                    --  Description body
Root.Set_Env_Prefix (App, To_String_Type ("MYAPP"));     --  Environment table names
Root.Add_Exit_Code (App, 69, To_String_Type ("Service unavailable")); --  Exit status table
```

The codes the framework emits itself (`2`, `3`, `4`, `64`, `78`) are reserved:
`Add_Exit_Code` rejects them, and `Set_Exit_Code_Style` lists them. See
[Exit codes](../reference/api-exit-codes.md).

Every option description becomes a row of the `Options` table; categories
(`Category =>` on a factory or `Set_Category` on a command) become bold group
labels; a `Make_Topic` help topic becomes its own page. Commands or options
marked `Hidden` are excluded from generation.

`libs/cli/examples/doc_producer_demo/` is the reference application — read its
`doc_producer_demo.adb` for one worked registration per facet.

### 2. Export the registry

```sh
./myapp __dump-registry
```

This hidden subcommand prints the **Command IR JSON dump** (`schema:
"aclida-2"`) to stdout and exits 0. It is the single documentation artifact:
lossless, deterministic, and valid for any conformant consumer. Markdown is
just another renderer over that one document — the same dump also feeds the man
pages.

### 3. Render the pages

```sh
myapp __dump-registry | aclida-doc --format markdown --output-dir docs/
# or from a saved dump:
aclida-doc --format markdown --input dump.json --output-dir docs/
```

`--format man|markdown` selects the renderer on the single `aclida-doc` binary;
`man` is the default, so `--format markdown` is the opt-in (llr_23_markdown_docs.47-48). An
unknown format value is a usage error (exit 1).

One `.md` page is written per non-hidden command, named after the command path:

```
docs/myapp.md
docs/myapp-config.md        # nested commands accumulate path segments
docs/myapp-config-get.md
```

The **root command's page is the index** — `myapp.md` links every subcommand,
so no separate `index.md` is emitted. Cross-links between pages are **relative
file paths** (``[`myapp config get`](myapp-config-get.md)``), and a link can
never drift from its target because one shared name builder derives both.

The shared flags (`--output-dir`, `--input`, `--separator`, `--date`,
`--verbose`) work the same for both formats. The man-only flags — `--section`,
`--title`/`--source`/`--manual`, `--see-also`, `--no-section` — are
**rejected as usage errors under `--format markdown`**, never silently ignored.
See the [tool README](../../../libs/docgen/README.md) for the full option and
exit-code table.

### 4. Publish

Point your static-site generator at the output directory:

```sh
# MkDocs: docs/ is the content tree; myapp.md is the root/index page
mkdocs build
```

The pages are plain GFM, so they are directly consumable without a
transformation step (llr_23_markdown_docs.3-4). A site that wants an `index.md` can alias
the root page in its own configuration.

## Which metadata lands in which section

| You declare | Dump facet | Markdown surface |
|---|---|---|
| `Set_Version` | `info.version` | `Version 1.2.0` header line |
| `Set_Authors` / `Add_Author` | `info.x-aclida-authors` | `Authors: ...` header line |
| description / `Set_Long_Description` | `description` / `longDescription` | H1 summary fallback / `Description` body |
| `Set_Env_Prefix` or explicit env name | `x-aclida-env` (effective names) | `Environment` table — names rendered **verbatim**, never re-derived |
| `Add_Exit_Code` | `exitCodes[]` | `Exit status` table, declaration order |
| option categories (`Category =>`) | `x-aclida-category` | bold group label inside `Options` |
| command categories | `x-aclida-categories[]` | bold group label inside `Commands` |
| inheritable parent options | ancestor options in the dump tree | `Options inherited from parent commands` |
| command aliases | `aliases[]` | `(aliases: a, b)` in the `Commands` table |
| `Make_Topic` help topic | `parsingMode: "topic"` | first-class page + `(topic)` marker |
| positional arguments | `arguments[]` | `Arguments` table + usage placeholders |
| `examples` facet (when present) | `examples[]` | `Examples` fenced blocks + descriptions |
| `Hidden` command/option | `hidden` | excluded from generation |
| prerequisites | `x-aclida-prerequisites[]` | carried in the dump (not rendered today) |

Section presence **follows the document**: no declared env bindings produces no
`Environment` section, no exit codes no `Exit status`, no authors no header
line — empty sections are never emitted (llr_23_markdown_docs.36).

## Worked example: `doc_producer_demo`

```sh
cd libs/cli/examples/doc_producer_demo
alr build

# 1. Inspect what will be documented (authors, env shapes, exit codes, topic)
./bin/doc_producer_demo --help

# 2. Render the Markdown pages
./bin/doc_producer_demo __dump-registry | aclida-doc --format markdown --output-dir docs/

# 3. See the full command tree, including the 3-level nesting
ls docs/
#   doc_producer_demo.md
#   doc_producer_demo-config.md
#   doc_producer_demo-config-get.md
#   doc_producer_demo-config-set.md
#   doc_producer_demo-serve.md
#   doc_producer_demo-collect.md
#   doc_producer_demo-sync.md
#   doc_producer_demo-pipeline.md     # help topic rendered as a page
```

The `_introspect` hidden command gets **no** page — that is the intended
exclusion, not a bug.

## Lint gate

The tool crate ships a structural Markdown lint gate,
`libs/docgen/scripts/markdown_lint.sh`, mirroring the man `groff_gate.sh`
(llr_23_markdown_docs.42-43). It runs a structural Markdown linter (`markdownlint-cli2`,
then `markdownlint`, then `mdl`) over the generated golden pages with a curated
config that keeps structural rules and disables documented stylistic ones.

* If no linter is installed it prints a **visible**
  `SKIP: no markdownlint found (structural lint gate skipped)` and exits 0 —
  never a silent pass.
* With `ACLIDA_DOCGEN_STRICT=1` (CI), a skip becomes a hard failure:

```sh
ACLIDA_DOCGEN_STRICT=1 ./scripts/markdown_lint.sh
```

Consumers can run the same linter over their own generated tree; the gate is
best-effort by design, and byte-exact goldens (llr_23_markdown_docs.40-41) remain the
conformance contract.

## Reproducible output

Markdown output is **deterministic**: for a given dump and options, repeated
runs are byte-identical across processes and across all four `STRING_TYPE`
backends of the producing application (llr_23_markdown_docs.34-35). No generation timestamp
is emitted and the header banner carries no date.

`--date YYYY-MM-DD` is accepted for surface parity with the man format but has
**no effect** on Markdown output. There is nothing to pin for byte-stability:
the same dump always renders the same bytes. Non-ASCII content is decoded from
the dump's `\uXXXX` escapes and emitted as UTF-8 (llr_23_markdown_docs.32-33).

## Troubleshooting

* **A section is missing or empty.** Presence follows the dump. No `Environment`
  → declare env bindings (`Set_Env_Prefix` or explicit env names). No
  `Exit status` → call `Add_Exit_Code`. No `Authors` header line → call
  `Set_Authors`/`Add_Author`. The renderer invents nothing (llr_23_markdown_docs.36).
* **A man-only flag is rejected.** `--section`, `--title`/`--source`/`--manual`,
  `--see-also`, and `--no-section` have no Markdown meaning; the tool rejects
  them (exit 1) rather than ignoring them. Remove the flag under
  `--format markdown`.
* **`aclida-doc` exits 2.** The dump was rejected as invalid (malformed JSON or
  a schema violation); the diagnostic names the `$.path` inside the document.
  You are probably piping output from a mismatched Aclida version — regenerate
  the dump with the same build that ships the tool.
* **`aclida-doc` exits 1 under CI.** Check `--output-dir` is passed, `--format`
  is `man` or `markdown`, and separator/date values validate. A man-only flag
  under Markdown also exits 1.
* **Hidden command has no page.** Intended (llr_23_markdown_docs.7-8). Un-hide the command
  if it deserves documentation.
* **No `index.md`.** By design: the root command page is the index. Alias it in
  your static-site configuration if the generator insists on `index.md`.
* **Non-ASCII text looks right in the editor but not on the site.** Markdown
  output is UTF-8; ensure your site declares UTF-8 (the default for every
  supported generator).

## See Also

- [Tool README: aclida-doc](../../../libs/docgen/README.md) — formats, options, exit codes, tests
- [How To: Generate Man Pages](man-pages.md) — the same dump, `man(7)` output
- [Engineer walkthrough: doc_producer_demo](../../../libs/cli/examples/doc_producer_demo/README.md) — facet checklist app
- [Requirements: Markdown docs](../../../requirements/llr/llr_23_markdown_docs.yaml) — `llr_23_markdown_docs` (legacy `docs/requirements/markdown-docs.sdoc` is lineage only)
- [Requirements: Command IR dump](../../../requirements/llr/llr_21_command_ir_json_dump.yaml) — `llr_21_command_ir_json_dump` (legacy `.sdoc` is lineage only)
- Customize Help Output (planned) — the in-framework help pipeline
