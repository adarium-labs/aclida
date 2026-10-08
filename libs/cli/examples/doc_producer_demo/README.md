# doc_producer_demo — Producer Vehicle for Doc Renderers

A documentation **producer** reference app (MAN-PAGE-GEN, **REQ-MAN-006** in
`docs/requirements/man-pages.sdoc`; shared vehicle for MARKDOWN-DOC-GEN,
**REQ-MKDN-004** in `docs/requirements/markdown-docs.sdoc`): a normal Aclida
application whose registry is doc-rich on purpose. Its hidden built-in
`__dump-registry` subcommand (REQ-IRJSON-008) exports the **Command IR JSON
dump** (`schema: "aclida-2"`, ADR-0023 / ADR-0033), and the external, schema-only
**`aclida-doc`** tool (ADR-0024/ADR-0025, `libs/docgen/`) renders one page per
non-hidden command from that document — as man(7) with `--format man` (the
default) or as GFM/CommonMark with `--format markdown`.

This example is the shared vehicle for the doc-chain features: it feeds both
the man and the Markdown golden fixtures from one dump — and it teaches app
authors how to prepare a CLI so the renderers have something to document.

## Use it

```bash
# Build (from this directory)
alr build

# Rendered help — see the metadata the doc renderers will pick up
./bin/doc_producer_demo --help

# Export the Command IR JSON dump (the single doc artifact)
./bin/doc_producer_demo __dump-registry

# The pipe recipe: dump -> man pages
./bin/doc_producer_demo __dump-registry | aclida-doc --output-dir man/
ls man/                       # doc_producer_demo.1, doc_producer_demo-config.1, ...

# The same dump -> Markdown pages
./bin/doc_producer_demo __dump-registry | aclida-doc --format markdown --output-dir docs/
ls docs/                      # doc_producer_demo.md, doc_producer_demo-config.md, ...
```

No documentation-generation code lives in this binary (FUNC-MAN-003,
FUNC-MKDN-003): the app's only role in documentation is the `__dump-registry`
seam it already provides.

## Facet checklist — registration lands which dump facet

| Registration (this app) | Dump facet | Man page effect |
|---|---|---|
| `Root.Set_Authors` — two authors | `info.x-aclida-authors` | `AUTHORS` section + `.TH` attribution (FUNC-MAN-020, REQ-IRJSON-011) |
| `Root.Set_Version ("0.1.0")` | `info.version` | `.TH` source (`doc_producer_demo 0.1.0`) |
| root description + `Set_Long_Description` | `description` / `longDescription` | `NAME` + `DESCRIPTION` (FUNC-MAN-005/007) |
| `Root.Set_Env_Prefix ("DOCGEN")` | `x-aclida-env` = `DOCGEN_LOG_LEVEL` (derived), `DOCGEN_TOKEN` | `ENVIRONMENT` with effective names (REQ-IRJSON-006, REQ-MAN-007) |
| explicit `Env_Name` on `--config` | `x-aclida-env` = `DOCPROD_CONFIG` | `ENVIRONMENT`, explicit-name shape |
| `Sensitive` on `--token` | `sensitive` + env binding | name-only documentation (values are never documented) |
| `Default` on `--profile`, `--store`, `--bind` | `x-aclida-default` | `[default: ...]` annotation in `OPTIONS` |
| deprecated `--use-legacy-cache` + message | `deprecated` + `deprecationMessage` | `Deprecated:` note in `OPTIONS` |
| hidden `--internal-census`, `_introspect` | `hidden` | excluded from generation (FUNC-MAN-004) |
| command + option categories | `x-aclida-categories` / `x-aclida-category` | `.SS` group headings (REQ-IRJSON-005) |
| `Root.Add_Exit_Code` on root, `serve`, `config get` | `exitCodes[]` | `EXIT STATUS` (FUNC-MAN-018, REQ-IRJSON-004) |
| `Cmd.Make_Topic` (`pipeline`) | `parsingMode: "topic"` | pinned topic page (REQ-MAN-006) |
| parent `config` option (`--store`, inheritable) | inherited options | `OPTIONS INHERITED FROM PARENT COMMANDS` (FUNC-MAN-026) |
| variadic positional (`collect paths+`) + repeatable option (`--exclude`) | `arguments[]` arity shapes | `SYNOPSIS` / `ARGUMENTS` placeholders |
| `Cmd.Add_Prerequisite` on `sync` | `x-aclida-prerequisites[]` | carried in the dump (not man-rendered by design) |
| escaping-heavy topic text (`\mnt\share`, leading `-` / `.` / `'` lines) | description strings | ROFF escaping coverage (FUNC-MAN-013) |

Built-in `--help` / `--version` flags come from the root command
automatically (`New_Root_Command` adds both).

The same dump drives the Markdown renderer; the facet→section mapping is in
[Generate Markdown Documentation](../../../docs/guide/how-to/markdown-docs.md)
(Markdown emits the decoded characters directly — no ROFF representation).

## Structure

```
doc_producer_demo/
├── alire.toml                          # aclida_cli dep, pinned ../.. like siblings
├── doc_producer_demo.gpr               # own .gpr (examples pattern, REQ-MAN-003)
└── src/
    ├── doc_producer_demo.adb           # registration — every facet documented inline
    ├── doc_producer_demo_args.ads      # captured handles + categories (ADR-0015)
    └── doc_producer_demo_handlers.ads/.adb # minimal stand-in handlers
```

## Command tree

```
doc_producer_demo                     # root: 6 options, EXIT STATUS 0/1/2/3/4 (plain bundle)
├── config                            # parent: --store (inherited by children)
│   ├── get <key>                     # EXIT STATUS 0/1/2/3/4/67
│   └── set <key> <value>
├── serve                             # long description, --bind, EXIT STATUS 0/1/2/3/4/69/74
├── collect <paths+> [--exclude ...]  # variadic positional + repeatable option
├── sync                              # prerequisites (directory + env var)
├── _introspect                       # hidden command — excluded from generated docs
└── pipeline                          # help topic (parsingMode: "topic")
```

The 3-level `config get` / `config set` nesting is what exercises deep
filename derivation in the renderer (`doc_producer_demo-config-get.1`).

## Notes

* The app uses **only implemented `libs/cli` APIs** — it builds and runs like
  any other example; nothing stubbed.
* `aclida-doc` is never imported here. The doc renderers are external tool
  crate modules (`libs/docgen/`) consuming this app's dump document via the
  pipe recipe (ADR-0024/ADR-0025, REQ-MAN-002, REQ-MKDN-001).
* See `docs/guide/how-to/man-pages.md` and
  `docs/guide/how-to/markdown-docs.md` for task-oriented walkthroughs.
