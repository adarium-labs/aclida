# Recordings

Terminal recordings of the `showcase_app` example (it exercises every feature of
`aclida_cli`), made with [VHS](https://github.com/charmbracelet/vhs). The `.gif`
files are generated: edit the `.tape` scripts in [`tapes/`](tapes/), never the GIFs.

```bash
tools/gen_assets.sh --build   # rebuild showcase_app, then record every tape
tools/gen_assets.sh help      # one tape only
```

Needs `vhs`, `ttyd` and `ffmpeg` on the `PATH`. `tapes/env.sh` hides the example's
own i18n-demo preamble and hook trace lines so only framework output shows.

| File | Shows |
|------|-------|
| `help.gif` | Generated help: categories, topics, environment variables, exit status |
| `diagnostics.gif` | rustc-style diagnostics: typed range, enumeration, relationship rule |
| `suggestions.gif` | "Did you mean?" for commands and enumeration values |
| `typed-values.gif` | Typed values, environment fallback, hexadecimal and fixed-point input |
| `subcommands.gif` | Sub-command help, shortcuts |

## Where it is going

```mermaid
flowchart LR
    Common["aclida_common<br/>results, errors"] --> Cli["aclida_cli<br/>parsing, help, validation<br/>(today; SPARK proof for 1.0.0)"]
    Common --> Style["aclida_style<br/>colour, styling"]
    Style --> Reflow["aclida_reflow<br/>wrapping"]
    Reflow --> Layout["aclida_layout<br/>boxes, tables"]
    Style --> Term["aclida_terminal<br/>output abstraction"]
    Layout --> Meta["aclida<br/>meta-framework<br/>(interactive prompts, components, TUI)"]
    Term --> Meta
    Cli --> Meta
```
