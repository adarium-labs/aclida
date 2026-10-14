# Documentation Generation Reference

Where each fact an application declares appears in the pages that
`aclida-doc` renders from the Command IR dump. The steps to produce the pages
are in [Generate Man Pages](../how-to/man-pages.md) and
[Generate Markdown Documentation](../how-to/markdown-docs.md); the tool's
options and exit codes are in the
[`aclida-doc` README](../../../libs/docgen/README.md).

## Man Pages (`--format man`)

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

## Markdown (`--format markdown`)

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

