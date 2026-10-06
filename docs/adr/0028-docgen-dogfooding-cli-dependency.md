# Docgen Dogfooding: `aclida-doc` Authored with the Aclida CLI Library

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-09-27
* Supersedes: ADR-0024 (rule 2, for the argv surface), ADR-0025 (rule 3)
* Amended by: ADR-0029 (point 5, 2026-09-28), ADR-0030 (point 5, 2026-10-01), ADR-0031 (point 5, 2026-10-02)

## Context and Problem Statement

ADR-0024 mandated that the documentation renderers be **external,
schema-only tools**: no `Aclida.CLI.*` unit may be compiled from
`libs/docgen`, enforced at project level (no `with "aclida_cli"` in any
`.gpr`) and after build by scanning every unit's ALI dependency records
(`scripts/check_no_coupling.sh`; REQ-MAN-002 / REQ-MKDN-001). The intent
was to keep the renderer tools decoupled from the CLI runtime, so their
format conventions evolve on their own cadence and extraction to another
repository (the deferred ADR-0024 Option D) stays a move, not a port.

A direct consequence was that the tool's command-line surface — argv
tokenization, flag matching, typed options, `--help` — could not be built
on the framework, and so grew into a hand-rolled option parser
(`Aclida_Docgen.Options.Parse`): roughly 300 lines of exactly the kind of
argument-parsing boilerplate Aclida exists to eliminate. The tool that
*documents* the framework cannot even use it.

The question this ADR answers: may the doc tool crate depend on
`aclida_cli` and author its own command-line surface with the framework —
i.e. **dogfood** Aclida on a real shipping tool — without reopening the
coupling ADR-0024 closed?

## Decision Drivers

* The original isolation was about protecting the *schema-only* data
  path: the renderer reads the dump document and nothing else. Parsing the
  tool's **own argv** is a different axis from parsing the **dump**, and no
  `Aclida.CLI` import was ever needed for the latter.
* A ~300-line hand-rolled parser is dead weight, a second drift channel
  (its flag semantics must track the rendered docs), and a missed
  dogfooding opportunity: the framework should prove itself on a real
  tool, not only on examples.
* Dependency direction is everything for the "extraction is a move"
  guarantee. What must never happen is a cycle; what may happen is a
  one-way edge `docgen -> cli`.
* Ecosystem precedent: picocli does exactly this — `picocli-codegen`
  depends on `picocli`. Tooling depending on the library it serves is the
  norm, not a smell.
* Pre-release reality (no external users, breaking changes free): amending
  ADR-0024's rule and the gate tests costs nothing now.

## Considered Options

* **Option A — keep the hand-rolled parser (status quo).** Rejected:
  dead weight, no dogfooding value, and the parser is yet another surface
  that must be kept in sync with the rendered documentation.
* **Option B — fully fold `docgen` into `libs/cli/examples`.** Rejected:
  it loses the standalone Alire tool-crate packaging (REQ-MAN-003), the
  `aclida-doc` binary as a user-installable tool, and its own
  manifest/CI identity.
* **Option C — docgen depends on `aclida_cli`; its argv surface is
  authored with the framework** (chosen).

## Decision Outcome

Chosen option: **Option C**. The tool crate `libs/docgen` (binary
`aclida-doc`) now depends on `aclida_cli`, and its command-line surface
(argv tokenization, flag matching, typed options, `--help`) is authored
with the Aclida CLI framework itself — `Aclida.CLI.Commands.Root_Command`
and the constrained typed argument factories — instead of the hand-rolled
parser.

1. **The dependency arrow stays one-directional.** docgen depends on cli;
   cli NEVER depends on docgen — no reverse edge, no dependency cycle,
   and ADR-0024's "extraction is a move" reasoning survives (the seal is
   broken from the tool side, not from the core side).
2. **`Options.Parse` remains the invariant behavioral seam.** Its
   signature and Result-based semantics are preserved bit for bit; the
   exit-code mapping (0 ok / 1 usage / 2 invalid dump / 3 I/O) is
   unchanged. `aclida_docgen_main.adb` only gains one branch: a framework
   early exit (`-h`, `--version`, the `help` / `version` / `completion`
   subcommands) has already written its output, so `Parse` reports it as
   `Early_Exit` and main exits 0 without printing anything. Custom usage rules
   that are not expressible as typed options (separator charset,
   `--date` shape, `--see-also NAME(S)` form, `--no-section`
   mandatory-name rejection, man-only flags under `--format markdown`,
   `SOURCE_DATE_EPOCH` policy) remain explicit post-parse Result rules
   inside `Options`. Anything that *is* expressible (type-level ranges,
   defaults, required values) moves to the typed argument factories.
3. **`--help` switches to framework-generated help** — rendered by
   aclida's help system, replacing the hand-written `Usage_Text` block —
   demonstrating the framework on a real tool.
4. **Single-backend exemption amended.** The crate's plain-`String`
   exemption (REQ-MKDN-005 comment) is updated: argv bytes are decoded
   with `From_UTF_8` into `String_Type` at the aclida API boundary and
   re-emitted with `To_UTF_8`, so option values stay byte-exact on every
   backend (`To_String_Type` would read them as Latin-1 on the wide
   backends). The renderers and their single golden set (REQ-MAN-004)
   are unaffected.
5. **Accepted surface deltas.** Parse-time diagnostics are the
   framework's own (ADR-0030 format: `error: …`, the command line with
   markers, `help:` / `note:` lines). Amended 2026-10-01 by ADR-0030: the tool's own
   checks use that format too — `--output-dir` is a required option, the
   value checks of `--date`, `--separator`, `--see-also` and
   `--no-section` are type validators, the man-only options with
   `--format markdown` are a framework rule, and the dump and I/O errors
   are span-less diagnostics with the path as a `note:` line
   (`Aclida.CLI.Diagnostics.Rendering.Emit_On_Stderr`); the former
   `aclida-doc: ` prefix is gone. `--format` values
   match case-insensitively; the framework adds `-h`, `-V`/`--version`,
   `--no-verbose` and the `help` / `version` / `completion` subcommands.
   Every option except `--see-also` / `--no-section` is `Single`
   (ADR-0029 occurrence policy): a repeat is a framework usage error
   (`error: option '--x' cannot be used more than once`, exit 1).
   `--see-also` / `--no-section` are `Repeatable` and take exactly one
   value per occurrence. *(Amended 2026-09-28 by ADR-0029 — this point
   formerly kept the hand-rolled parser's last-one-wins rule for repeated
   single-valued options.)*
   *Amended 2026-10-02 by ADR-0031 (KI-012):*
   * Option descriptions state only the meaning of each option. The help,
     man and Markdown add what the declarations say:
     * `(required)` for `--output-dir`;
     * `Allowed: man, markdown` and `[default: man]` for `--format`;
     * `Allowed: [1 .. 9]` and `[default: 1]` for `--section`, which now
       declares `Default => 1`;
     * `[default: -]` for `--separator`;
     * `(repeatable)` for `--see-also` / `--no-section`.
   * `--source` and `--manual` declare the display-only hints
     `Default_Hint => "<title> <version>"` and `"<title>"`, rendered
     `[default: …]` without binding a value.
   * `--no-section` declares `Delimiters => ","` with one word per
     occurrence. The framework splits `EXAMPLES,AUTHORS`, so the tool's
     `Split_On_Comma` is gone. `--no-section EXAMPLES AUTHORS` is a usage
     error whose help line proposes `--no-section EXAMPLES,AUTHORS`.
6. **Enforcement inverts.** `scripts/check_no_coupling.sh` now verifies
   the *reverse* edge — that the `aclida_cli`/`meta` closure never
   depends on `aclida_docgen` — instead of forbidding `docgen -> cli`,
   and that only the command-line surface units (`Options`, `Command`,
   `Command_Handlers`) with `Aclida.CLI.*`: the dump data path stays
   schema-only.
7. **Requirements reconciliation.** REQ-MAN-002 and REQ-MKDN-001 are
   reworded to assert the manifest dependency on `aclida_cli` and the
   one-way arrow; their twin gate tests are rewritten accordingly.

## Consequences

### Positive

* The ~300-line hand-rolled parser is deleted; the tool dogfoods the
  framework and exercises `Root_Command` + typed factories on a real
  binary — improvement feedback the examples cannot fully provide.
* `--help` output is generated by the framework and can no longer drift
  from the declared option surface.
* One-directional dependency keeps the core sealed; the reverse-edge
  check is a strictly simpler invariant to enforce.

### Negative

* The `aclida-doc` binary grows: it now embeds the CLI runtime.
* The schema-only framing of ADR-0024 is weakened in letter (the tool is
  no longer library-free), though unchanged in substance for the *dump
  data path* — renderers still read the document schema and nothing else.
* Gate tests and docs (`README.md`, requirement files, tech specs) had to
  be updated in the same change.

### Neutral

* Extraction to a standalone repo now carries the `aclida_cli` dependency
  with it — a real move, still not a port, because the dependency is
  declared in the manifest.

## Amendments

* 2026-09-28, by [ADR-0029](0029-option-occurrence-policy.md): point 5
  "Accepted surface deltas" amended for the option occurrence policy
  (repeats of single options are usage errors; `--see-also` /
  `--no-section` repeatable). The decision itself is unchanged.
* 2026-10-01, by [ADR-0030](0030-diagnostic-value-and-rendering.md): point 5
  amended so the tool's own checks use the framework diagnostic format
  (`Aclida.CLI.Diagnostics.Rendering.Emit_On_Stderr`; ADR-0030 "Outside a
  run"). The decision itself is unchanged.
* 2026-10-02, by [ADR-0031](0031-option-arity-surface.md) (KI-012): point 5
  amended for the option value surface: option descriptions carry only
  their meaning, and `--no-section` is a delimited option. The decision
  itself is unchanged.

## Links

* [ADR-0024](0024-renderers-as-external-schema-only-tools.md) — external
  placement and the schema-only rule amended by this decision.
* [ADR-0025](0025-multi-format-doc-tool-crate.md) — the multi-format tool
  crate whose `Options`/exit-code surface is preserved here.
* [ADR-0029](0029-option-occurrence-policy.md) — option occurrence
  policy that amends point 5 (2026-09-28).
* [ADR-0030](0030-diagnostic-value-and-rendering.md) — diagnostic format
  that amends point 5 (2026-10-01).
* [ADR-0031](0031-option-arity-surface.md) — option value surface that
  amends point 5 (2026-10-02).
* [ADR-0023](0023-pivot-first-command-ir-export.md) — the dump artifact
  whose schema-only consumption is *not* affected by this decision.
* picocli (`existing/frameworks/`) — `picocli-codegen` depends on
  `picocli`; precedent for tooling depending on its own library.
* Roadmap: MARKDOWN-DOC-GEN realization; DOC-PIVOT extraction trigger
  unaffected (one-way edge preserved).
* lineage: `docs/requirements/man-pages.sdoc` (live:
  `requirements/llr/llr_22_man_pages.yaml`) (REQ-MAN-002),
  lineage: `docs/requirements/markdown-docs.sdoc` (live:
  `requirements/llr/llr_23_markdown_docs.yaml`) (REQ-MKDN-001,
  REQ-MKDN-005).
