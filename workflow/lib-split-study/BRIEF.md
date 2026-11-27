# Aclida library-split study — brief (2026-11-21)

Shared brief for every agent of this study. Read it in full before starting.

## Question

Is the current split of the Aclida libraries coherent with the goal, and if not, what split
should replace it? **Goal:** Aclida must cover everything about CLI / TUI / user interaction
in Ada/SPARK, the way the charmbracelet suite does in Go, and ratatui/crossterm/indicatif/…
(Rust), rich/textual/prompt_toolkit (Python), ink/clack/… (TS) do in theirs.

Litmus test: with Aclida, one must be able to write the terminal side of:

- an **AI harness** (opencode, claude-code, codex, pi, omp, gemini-cli): streaming markdown,
  multi-line editor, diffs, scrollback, permission prompts, sub-processes, slash commands;
- a **package manager** (cargo, uv, pnpm, alr): many concurrent progress bars, logs,
  prompts, non-TTY / CI output, machine-readable output;
- a **container/infra tool** (docker, kubectl, gh, k9s): deep sub-commands, tables, watch
  mode, TUI dashboards;
- **interactive tools** (lazygit, htop/btop, fzf, gum): full-screen TUI, fuzzy finder,
  mouse, rendering performance.

Derive the capabilities these need, then the libraries that should provide them.

## Framing decisions (from the owner — binding)

| Topic | Decision |
|---|---|
| Scope | Styled output + layout; line-mode interaction (prompts, forms, spinners, progress, line editor); full-screen TUI (event runtime, widgets, raw mode, mouse, alt-screen, input parsing); CLI-app plumbing (logging, config/env/XDG paths, process/PTY, signals, i18n). |
| Out of scope | Network/HTTP/SSH; general data formats (JSON/YAML/TOML); syntax highlighting. Aclida may expose **extension points** for them (e.g. a highlighter interface) but does not implement them. Say where such a hook is needed. |
| Current split | **Fully revisable**: names, merges, splits, even `cli`'s dependency on `style`/`aclida_terminal`. Only `termicap` is fixed (the owner's external crate for terminal capability detection, sibling checkout `../termicap`). |
| SPARK / AoRTE | **Per layer**: pure core (models, layout, input parsing, render diffing, state machines) in SPARK Gold, AoRTE; OS/I/O boundaries in Ada with minimal, documented `SPARK_Mode => Off`. |
| Platforms | Linux, macOS, **Windows** (console API / VT mode / ConPTY). |
| Dependencies | Owner's crates (`anystrings`, `termicap`, `umwi`, `functional`, `radix_literals`) + Ada stdlib. Any third party (GNATCOLL, VSS, …) justified case by case. |
| Granularity | **Study decides**: compare many small crates (charm) vs few large ones (ratatui, textual) against Alire versioning and SPARK proof cost, then recommend. |
| Concurrency | **Ada tasking allowed** (tasks, protected objects; SPARK supports Jorvik). Still compare with a single-thread event loop and say which layer uses what. |
| Strings | `String_Type` from `anystrings` for all stored text (see `CLAUDE.md`). |

## Existing material (read, do not modify)

- `CLAUDE.md`, `libs/*/alire.toml`, `libs/*/src` (current crates: `common`, `cli`, `style`,
  `reflow`, `layout`, `aclida_terminal`, `docgen`), each crate's `AGENTS.md`.
- `existing/frameworks-analysis/aclida_terminal_libs_spec.md` — current canonical split
  (2026-05-11): termicap, aclida_style, aclida_reflow, aclida_layout, aclida_prompts,
  aclida_progress.
- `existing/frameworks-analysis/roadmap.json` (Tier 4 = terminal stack) and `01..08_*.md`.
- `existing/layout-frameworks-analysis/` (multi-model layout reports),
  `existing/colors-frameworks/`, `existing/unicode-frameworks/`, `existing/help-color-analysis/`.
- `../termicap` (sources) and `existing/TERMICAP_API_INSPECTION.md`; `../umwi`, `../anystring`.
- Reference clones: `existing/frameworks/` (8 CLI parsers), `existing/layout-frameworks/`
  (lipgloss, ratatui, rich, spectre.console, blessed-contrib).
- New clones (this study): `existing/tui-frameworks/<lang>/<repo>` and
  `existing/cli-apps/<repo>`; manifest with commit SHAs in
  `existing/tui-frameworks/MANIFEST.md`.

## Rules

- **Read-only on the code.** Write only under your own output directory. No build, no
  proof run, no commit, no push. Do not touch other worktrees.
- **Blind tracks:** the Claude track writes in `workflow/lib-split-study/claude/`, the Codex
  track in `workflow/lib-split-study/codex/`. Never read the other track's directory until a
  cross-review explicitly asks you to.
- Evidence over memory: cite `repo/path/file:line` for every claim about a reference library.
  Mark anything from memory or docs as such.
- Diagrams are **Mermaid only** (no ASCII art).
- English for the deliverables.

## Expected deliverables per track

1. `slices/<slice>.md` — one per reader slice: per library, capability inventory, API shape,
   architecture (layers, runtime model, concurrency), crate split and why, platform layer,
   notable ideas worth copying, pitfalls.
2. `archetype-requirements.md` — per archetype, the terminal/UI capabilities really used
   (evidence from app sources), with frequency/criticality.
3. `capability-catalogue.md` — consolidated capability list (≈ 60–120 entries), each with:
   layer, which reference libs provide it, which archetypes need it, SPARK feasibility,
   platform concerns, in/out/hook classification.
4. `current-split-assessment.md` — the current Aclida split (libs + spec + termicap) mapped
   against the catalogue: coverage, gaps, overlaps, misplaced responsibilities, dependency
   direction problems (e.g. `cli` → `style`/`aclida_terminal`).
5. `proposed-split.md` — recommended crate set: name, responsibility, public surface sketch,
   dependency graph (Mermaid), SPARK posture, concurrency model, platform abstraction,
   granularity rationale, what moves where from today, impact on the in-flight `libs/cli`
   work (Track 3), phased build order. Include at least one credible alternative and why it
   lost.
6. `open-questions.md` — decisions the owner must take, each with options and a
   recommendation.
