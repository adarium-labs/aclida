---
title: "Aclida — Concept of Operations"
subtitle: "Operational concept of the CLI framework, traced to POSIX, the GNU Coding Standards, established CLI conventions and the project's architecture"
date: "2026-10-05"
---

# 0. Purpose & Authority

This Concept of Operations (CONOPS) states the context in which Aclida — a
command-line interface framework for Ada — is designed to operate, what a
program built with it is intended to do for its users, and (by explicit
omission) what the framework does not do. It is interposed between the
governing sources and the high-level requirements (HLR) so that every
requirement traces **upward** to one or more leaves here (`CONOPS §N.M`) and,
through them, to a standard, a convention or a recorded project decision.

The governing sources are:

- **POSIX.1-2024** (IEEE Std 1003.1-2024), Base Definitions **§12 Utility
  Conventions** (§12.1 utility argument syntax, §12.2 utility syntax
  guidelines 1–14) and Shell & Utilities **§1.4 Utility Description Defaults**
  (standard error for diagnostics, exit status conventions). Cited as
  `POSIX XBD §12.2 G10` or `POSIX XCU §1.4`.
- **GNU Coding Standards**, chapter 4 *Program Behavior for All Programs*:
  **§4.4** formatting error messages, **§4.7** standards for command line
  interfaces (`--help`, `--version`, long options), **§4.9** table of long
  options. Cited as `GNU §4.7`.
- **Established CLI conventions** with no single standard body: the
  sub-command tree (git, cobra, clap, click), `sysexits(3)` exit-status
  vocabulary (BSD), `NO_COLOR` (no-color.org), TTY-gated styling,
  `man(7)`/`mdoc(7)` manual pages, shell completion scripts, gettext-style
  message catalogs, and the OpenCLI command-description schema
  (`existing/spec-cli/`).
- **Project architecture and vision**: the arc42 documentation
  (`docs/architecture/01-context.md`, `02-constraints.md`), the design
  philosophy (`docs/guide/explanation/design-philosophy.md`) and the
  architecture decision records (`docs/adr/`), cited as `arc42 §01`,
  `ADR-0012`, etc. The former vision statements (`VIS-001` … `VIS-013`) are
  absorbed into this document rather than migrated as requirements.

These sources are treated as derivation sources, not approval targets: no
conformance certification is sought. Each leaf statement is marked by the kind
of obligation it carries:

- **✔ must** — binding behavior taken from a cited standard or guideline.
- **◇ rec** — guidance the project chooses to honor.
- **◆ dec** — a project scoping or design decision; the citation shows what
  the decision is weighed against.

A CONOPS statement describes intended behavior, which may not be implemented
yet. The requirements that trace to a leaf carry their own implementation
status, established against the code and its tests; nothing in this document
implies that a behavior is implemented, and a requirement migration must never
infer an implemented status from it.

# 1. Actors & Context

Three actors meet at the framework boundary (arc42 §01).

- **1.1 ◆** The *embedder* — an Ada application developer — declares the
  command-line interface once, in Ada code (commands, arguments, options,
  flags, typed values, constraints, help text, exit codes, documentation
  facts), and the framework derives everything else — parsing, validation,
  help, documentation, completion — from that single declaration. — *arc42
  §01 (Application Developer); design philosophy §2–3; former VIS-001,
  VIS-010*
- **1.2 ◆** The *end-user* interacts with the resulting program only through
  its command line, its environment variables, its configuration sources and
  the terminal's standard streams; the framework requires no other channel.
  — *arc42 §01 (User, Shell, File System actors; technical interfaces)*
- **1.3 ◆** The *terminal environment* — whether the standard streams are a
  TTY or a pipe, the terminal width, its color and hyperlink capabilities,
  the locale and encoding, the invoking shell — is observed by the framework
  and adapted to; it is never assumed. — *arc42 §01; ADR-0016, ADR-0019;
  external `termicap`*
- **1.4 ◆** The *embedder* owns each root command it initializes. When the
  embedder calls `Destroy` on the root, the framework reclaims every object the
  root holds — its commands, arguments, rules and bindings — and leaves the
  root reclaimed, ready to be initialized again; the objects the embedder
  registered and still owns (providers, translators, shell backends) stay the
  embedder's. A handle obtained from a root before it was destroyed or
  initialized again fails the root's membership test `Owns`. — *decision
  (human decision 2026-11-29, KI-051 K0 Q-B); ADR-0044; trust basis 7.1*
# 2. Command-Line Conventions

- **2.1 ✔** Short-option syntax follows the POSIX Utility Syntax Guidelines:
  a single dash introduces one or more grouped option characters, an
  option-argument may be attached to its option or follow it as the next
  word, `--` terminates option processing, and a lone `-` is an operand
  naming a standard stream. — *POSIX XBD §12.2 G3–G5, G9–G10, G13;
  ADR-0012*
- **2.2 ✔** Long options follow the GNU convention — `--name`, `--name=value`
  or `--name value` — and every program answers `--help` and `--version`
  (and their short forms unless the embedder has claimed them). — *GNU §4.7,
  §4.9; POSIX XBD §12.2 (long options as an extension)*
- **2.3 ◆** A program may organize its interface as a tree of sub-commands of
  unlimited depth, each carrying its own arguments, options, help, hooks and
  exit codes; a root may instead run in direct mode (operands only) or hybrid
  mode (sub-commands first, then operands). — *decision; sub-command
  convention (git, cobra, clap); arc42 §03*
- **2.4 ◆** Every command answers a help request with a complete,
  deterministic description of its usage, operands, options (own and
  inherited), sub-commands, environment variables, exit status, examples and
  cross-references, laid out for the current terminal width and in a
  user-controllable section order. — *GNU §4.7 (`--help`); ADR-0016,
  ADR-0022*

# 3. Values, Validation & Sources

- **3.1 ◆** Every argument value is typed at declaration — integer and
  floating ranges, modular and fixed-point numbers, enumerations with
  aliases, constrained strings — and a value the type rejects never reaches
  the embedder's handler. — *design philosophy §1; ADR-0009, ADR-0021;
  former VIS-011*
- **3.2 ◆** Relationships between arguments (mutual exclusion, requirement,
  co-occurrence, value-conditional rules) are declared once, on the root or
  on a sub-command, and enforced before the handler runs, each violation
  producing one diagnostic that names the offending tokens. — *decision;
  ADR-0030, ADR-0034; arc42 §04 (validation before execution)*
- **3.3 ◆** A value is resolved in the fixed precedence command line, then
  environment variable, then configuration provider, then declared default;
  the environment and configuration bindings are visible in help and in the
  machine-readable description. — *CLI convention ("flags > env > config >
  defaults", design philosophy §Cobra); ADR-0017, ADR-0032*
- **3.4 ◆** A handler reaches its values only through handles captured when
  the argument was declared; the framework offers no name- or index-based
  lookup at run time, so a mistyped reference is a compile-time error, never
  a run-time one. — *ADR-0015; design philosophy §1 ("invalid states
  impossible")*
- **3.5 ◆** Text crosses the framework's interface as well-formed UTF-8
  whose validity the embedder's code proves. A command-line or
  environment-variable value that is not well-formed in the platform's native
  encoding reaches the handler both as text, in which each maximal ill-formed
  subpart is replaced by one U+FFFD, and, for each occurrence, as the native
  value without loss (its exact octets, or on Windows the WTF-8 form of its
  UTF-16 code units). — *ADR-0045; clap `get_raw`*

# 4. Diagnostics & Exit Status

- **4.1 ✔** Diagnostics are written to standard error, name the program,
  state the problem, point at the offending span of the command line and
  propose a correction when a close match exists; regular output goes to
  standard output. — *GNU §4.4; POSIX XCU §1.4 (STDERR); ADR-0030*
- **4.2 ✔** A program terminates with a conventional exit status: zero on
  success, non-zero on failure, usage errors distinguished from other
  failures; the embedder may declare the program's full status vocabulary —
  plain or `sysexits(3)` — and the declaration is documented in help and in
  the manual page. — *POSIX XCU §1.4 (EXIT STATUS); `sysexits(3)`;
  GNU §4.7*
# 5. Terminal Output & Documentation

- **5.1 ◆** Styled output — color, emphasis, hyperlinks — is emitted only
  when the destination is a TTY whose detected capabilities support it,
  honoring `NO_COLOR`, `TERM`/`COLORTERM` and explicit user overrides; every
  message stays fully readable without styling. — *no-color.org; TTY-gating
  convention; ADR-0019, ADR-0030 (markers always drawn); external
  `termicap`*
- **5.2 ◆** Text measurement, wrapping, truncation and alignment are
  Unicode-aware (display width, grapheme clusters, East-Asian width) and
  never corrupt non-Latin content. — *ADR-0045, ADR-0019; external
  `umwi`*
- **5.3 ◆** From the same declaration the framework produces,
  deterministically and without a second description: shell completion
  scripts (bash, zsh, fish, PowerShell), `man(7)` pages, Markdown
  documentation, and a lossless machine-readable command description — an
  OpenCLI superset — from which external tools render further formats. —
  *`man(7)`, completion conventions; ADR-0014, ADR-0023, ADR-0024,
  ADR-0025, ADR-0026, ADR-0033, ADR-0035*
- **5.4 ◆** Every user-facing message passes through a translation seam, so an
  embedder can localize a program with a gettext-style catalog without
  changing the framework. — *gettext convention; ADR-0027*
- **5.5 ◆** Terminal output is composed before it is written. An embedder
  builds a styled message from plain text and styled spans, joins messages in
  order, appends line breaks, indents and repeats text, and then writes the
  result to standard output, standard error or an in-memory capture.
  Composition never changes the text of its operands and does not generate or
  insert framework escape sequences: styling stays beside the text and is
  materialized only at an output or rendering boundary, under the rule of 5.1.
  Each composition operation has a precondition that the length of the
  resulting text is representable, which the embedder proves; a call that would
  exceed it is refused by contract and never silently truncated.
  — *decision (human decision 2026-12-08, B5 = A; human decision 2026-12-11,
  Q-B5-3 = 1); ADR-0019, ADR-0045; trust basis 7.1*

# 6. Extensibility

- **6.1 ◆** The embedder can observe and intervene at named points of the
  execution lifecycle — initialization, parsing, validation, handler
  dispatch, finalization — through hooks, middleware and declarative
  prerequisites, in a deterministic order, without modifying the framework.
  — *design philosophy §4; former VIS-013*

# 7. Trust Basis

- **7.1 ◆** The framework is free of run-time errors by design: the parsing
  and validation core is written in SPARK with functional-correctness (Gold)
  as the target, the remainder is written to be free of run-time errors,
  every parse, validation or lookup failure is a result value the caller
  inspects — never an exception used for control flow — and no proof
  obligation is ever discharged by assumption. — *ADR-0003, ADR-0010;
  arc42 §02 TC-3; design philosophy §1; former VIS-011*
- **7.2 ◆** The framework is portable and deterministic: delivered as a
  mono-repository of independently usable Alire crates (the CLI core, the
  terminal stack, the shared common library, the external documentation
  tool), it depends only on standard Ada and a minimal set of
  SPARK-compatible crates, uses no compiler-specific packages, builds and
  behaves identically on Linux, macOS and Windows, exchanges every text with
  the embedder as UTF-8, and identical declarations, inputs and environment
  yield byte-identical output. — *arc42 §02 TC-1, TC-2, TC-4, TC-5, OC-3;
  ADR-0005, ADR-0045, ADR-0024, ADR-0025; former VIS-003*
- **7.3 ◇** The framework's overhead stays small enough for responsive tools
  and resource-constrained targets: sub-100 ms start-up and a few megabytes
  of footprint for a simple program. — *arc42 §02 PC-1, PC-2, PC-3; former
  VIS-012; guidance: its oracle (a start-up time benchmark) is defined during
  the pre-release review campaign and is not in place yet*
- **7.4 ◆** Every requirement is discharged by a mechanical oracle — schema
  and EARS validation, the trace chain from this document through the
  requirements to code, tests and proofs, and a rendered verification report;
  the judgments no oracle can discharge — this document, the trace waivers,
  the derived requirements — are reviewed by a human and recorded in
  `requirements/signoffs.yaml`. — *decision; process obligation realized by
  the build system and CI; arc42 §02 CV-3*

# 8. Non-Goals

- **8.1 ◆** Out of scope: graphical interfaces, network communication,
  database access, the application's own business logic, bundled
  configuration-file parsers (the embedder plugs a provider in) and run-time
  reflection over the declared interface; interactive prompts and progress
  indicators are future crates, not part of this concept. — *arc42 §01 (Out
  of Scope, Future Phases); ADR-0017, ADR-0015*

# References

- **POSIX.1-2024** — IEEE Std 1003.1-2024 / The Open Group Base
  Specifications Issue 8: XBD §12 *Utility Conventions*; XCU §1.4 *Utility
  Description Defaults*. <https://pubs.opengroup.org/onlinepubs/9799919799/>
- **GNU Coding Standards** — chapter 4, §4.4, §4.7, §4.9.
  <https://www.gnu.org/prep/standards/standards.html>
- **sysexits(3)** — BSD preferred exit codes for programs.
- **no-color.org** — the `NO_COLOR` convention.
- **man(7)**, **mdoc(7)** — manual page macro conventions.
- **OpenCLI** — command-description schema; the Aclida superset proposal in
  `existing/spec-cli/` (separate repository).
- **Project documents** — `docs/architecture/` (arc42),
  `docs/guide/explanation/design-philosophy.md`, `docs/adr/` (MADR),
  `AGENTS.md` (policies).
