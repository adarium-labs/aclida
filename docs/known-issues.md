# Known Issues & Deferred Framework Work

Issues found while working on something else, recorded so they can be
investigated in a dedicated session. Each entry states what is known, how to
reproduce it, and the suggested direction. The framework is pre-release:
breaking changes are acceptable when they fix a design flaw.

> **Note (ADR-0045, lot U7).** Entries that name the string backends (`STRING_TYPE`, `vss`, `uxstring`, `wide_string`,
> anystrings) record the state before ADR-0045 removed the backend matrix. They are kept as records and are not
> rewritten; the current text type is `Aclida.UTF_8.UTF_8_String`.

| ID     | Area               | Summary                                                        | Status |
|--------|--------------------|----------------------------------------------------------------|--------|
| KI-001 | Toolchain / `vss`  | GNAT 16.1 (aarch64-darwin) ICE compiling `Constrained.Booleans` | fixed, workaround (`ecdf435`) |
| KI-002 | Parsing / dispatch | Operands after `--` are still resolved as subcommands          | fixed (`e4fd71e`) |
| KI-003 | Parsing / arity    | Option occurrences are not governed (repeat / greedy capture)   | fixed (`b135fea`, `3b92dff`) |
| KI-004 | Terminal / wide    | stderr/stdout not UTF-8 encoded on wide backends                | Closed — obsolete (U7, 2026-12-31): the framework writes UTF-8 bytes through `write(2)` (`aclida-terminal-platform.adb`, `Write_All`), and the anystrings bridge that held the fix (`d9781e6`) left the closure; fixed (anystring `d9781e6`) |
| KI-037 | Runtime / `vss`    | Large by-value `Command_Registry` frames overflow the 8 MiB stack | Closed — obsolete (U7, 2026-12-31): the symptom and the 8.9 MB frame were measured under `vss`, removed by ADR-0045; the heap rule for test registries stays in ADR-0043 D20b (§ KI-037 "What remains"); fixed 2026-11-17 (T3-8 L7): help path fixed (internal copy-out seam, 2026-10-27); public `Get_Registry` removed in T3-8 L5 (targeted queries, ADR-0043); T3-8 L6 (ADR-0043 D20a/D20b): `Create_Registry` removed, test registries on the heap; the tests and the e2e scripts run on the 8 MiB stack. The `Section_Group` swap (L7) removed the 1.94 MB stack temporary; residual: never-called `Indefinite_Holders` instances (9.1 MB), see § KI-037 |
| KI-039 | SPARK / GNATprove  | `gnatprove -P aclida_cli.gpr` fails: impure functions in SPARK specs | partly fixed (terminal, style, termicap `2883ec6`); `libs/cli` still red |
| KI-040 | Help / public API  | Custom-renderer and Layout contracts pass document-sized records by value | fixed (help extension contract v2, ADR-0036) |
| KI-041 | Diagnostics / sensitive redaction | A92 redaction over-redaction and scope limits (parser-attributed) | open, accepted for safety |
| KI-042 | Toolchain / Alire  | Toolchain policy is per-crate resolution, not the machine-global selection | guarded (`gmake doctor`, `check-toolchain-*`); GNAT 16.1.0 is the library family compiler since 2026-12-01 (GNAT 15.1.2 validated 2026-10-27, historical); tracer and i18n extractor keep 15.1.2 / 15.2.1 |
| KI-043 | Exact numeric conversion | GNAT bignum capacity restricts the extended-float input range | bounded: exact conversion through `Radix_Literals.Parse_Exact`, decimal powers at most 10**1900, bit lengths capped at 8,000 |
| KI-044 | SPARK / float model | GNATprove does not model the x86_64 80-bit `Long_Long_Float` | fixed: no conversion uses `Long_Long_Float`; the public API exposes `Float` and `Long_Float` only |
| KI-045 | Parsing / capacities | Fixed capacities reachable from the command line are checked usage errors | bounded until T3-3 (unbounded containers) |
| KI-046 | Parsing / `uxstring` back end | Splitting a long delimited value is quadratic on the `uxstring` back end | closed 2026-11-20 (fixed in KI-046 L1–L6; linear on the back ends of the time; one text type since ADR-0045, the fix is Aclida code) |
| KI-047 | Diagnostics / recording order | Recording order of failures: saturation ties and nested runs | open, accepted: limit 1 (saturation ties); limit 2 (nested runs) closed, a nested `Run` is rejected permanently by the gate |
| KI-048 | Coverage / ratchet | `gmake check-coverage` fails on main: the baseline predates the Track 3 lots | closed 2026-11-27 (P7c, P7d, P7e; baseline ratcheted `6d2ea86b`, 87.34 %) |
| KI-049 | Shortcuts / collision | `shortcut add` accepts a token that is a real command name (`install`) | closed 2027-01-01 (lot 3b: real commands win at expansion, `9925b6dd`; `Root_Command.Add_Shortcut` refuses a sub-command name or another provider's token, `fb48dbf1`, capacity first `7fa1cace`; `llr_20_shell.97`) |
| KI-050 | Shortcuts / expansion tokens | `shortcut add <token> <expansion…>` reads an option-like word of the expansion as its own option | closed 2027-01-01 (lot 3b T3: `shortcut add <token> [--] <expansion…>`; the words after `--` are the expansion; tests and how-to updated; see the KI-050 section) |
| KI-051 | Runtime / `vss` memory | The `vss` suite exhausts the heap: each `Command_Registry` reserves 256 command slots and no registry is released | open: K1a and K1b done (registry and command vectors grow on demand); K0 and K2 done (K2 on main); K3 in merge on `feat/ki-051-k3-limited-root`; K4–K8 pending |
| KI-052 | SPARK / proof scope | 72 `libs/cli` units (79 under `libs/*/src`) have no explicit `SPARK_Mode`: GNATprove analyses them partly or not at all, so the proof baseline understates the work left for 1.0.0 | open: plan by families decided 2026-12-27 (ratchet, U5e/U6 touched units, Track 3 after U7) |

KI-005 to KI-019 (follow-ups of KI-003: diagnostics, test layers, i18n
`.pot`, API and surface fixes) are tracked in
[improvement-backlog.md](improvement-backlog.md).

---

## KI-001 — GNAT internal compiler error under the `vss` backend

**Found:** 2026-09-28, full backend run after the lexer UTF-8 fix.

**U7 check (2026-12-31): still open, not obsolete.** The `vss` build is gone, but the trigger pattern persists: `Aclida.CLI.Types.Constrained.Enumerations` still instantiates an `array (Boolean)` of a controlled component (`Value_Representation_Array is array (T) of Storage.Stored_String`, `libs/cli/src/aclida-cli-types-constrained-enumerations.adb:39`; `Stored_String` is `Unbounded_String` underneath, `libs/common/src/aclida-utf_8_storage.ads:65`), and the workaround is still active (`libs/cli/aclida_cli.gpr:49`). Whether the ICE still reproduces on the UTF-8 tree is not checked here (no GNAT 16 aarch64 build run in U7-5). Question in `workflow/utf8-u7/questions.md`.

**Symptom.** Building `libs/cli` with `STRING_TYPE=vss` aborts with a GNAT bug
box while compiling `libs/cli/src/aclida-cli-types-constrained-booleans.adb`:

```
during RTL pass: expand
+===========================GNAT BUG DETECTED==============================+
| 16.1.0 (aarch64-apple-darwin24.6.0) GCC error:                           |
| in const_vector_mask_from_tree, at expr.cc:14259                         |
| No source file position information available                            |
```

Source closure listed by the bug box: `aclida-cli-types-constrained-booleans.ad[sb]`,
`aclida-cli-types-constrained.ads`, `aclida-cli-types.ads`, `aclida-cli.ads`,
`aclida.ads`, `aclida-errors.ads`, anystrings `strings/vss/string_types.ads`,
`anystrings_invalid_policy.ads`.

**Reproduce.**

```bash
cd libs/cli && bash tests/scripts/run-all-backends.sh vss
```

**What is known.**

* The other four backends (`standard`, `wide_string`, `wide_wide_string`,
  `uxstring`) build and pass (1517/1517).
* None of the units in the bug-box closure were modified by the change that
  surfaced it, so the ICE predates it (the per-unit compilation only depends
  on that closure). The last known-good `vss` run is not recorded.
* The `vss_text` dependency is already pinned to an AdaCore commit for GNAT 16
  compatibility (see `../anystring/alire.toml`); the ICE may be linked to that
  pin or to the aarch64 back end (`const_vector_mask_from_tree` is a
  vectorisation path in RTL expansion).

**Investigation plan.**

1. Recompile the single unit with `-O0`, then `-O1`, `-fno-tree-vectorize`, to
   find the triggering optimisation.
2. Check whether it reproduces on x86_64 and with GNAT 15.
3. Reduce the unit (`-gnatd.n` lists the sources involved) to a minimal
   reproducer; report to GCC bugzilla with the bug box if it is a compiler bug.
4. Workaround if needed: a per-file `Compiler'Switches` entry in
   `aclida_cli.gpr` disabling the triggering optimisation for this unit.

**Resolution (2026-09-28, `ecdf435`) — GCC bug, worked around.**

* *Why only in some builds.* `alr build` in `libs/cli` compiles with `-Og`
  and passes; the ICE appears when `aclida_cli` is built **as a dependency**
  (tests, docgen), i.e. with Alire's release profile `-O3 -gnatn`.
* *Trigger.* The loop vectorizer. On the unit: `-O1` ok, `-O2`/`-O3` ICE,
  `-O3 -fno-tree-loop-vectorize` ok, `-O1 -ftree-loop-vectorize` ICE
  (`-fno-tree-slp-vectorize` and `-fno-inline` do not help). The vectorized
  loop is the default-initialization loop of `Value_Representation_Array`,
  `array (T) of String_Type` in the private part of
  `Constrained.Enumerations`, instantiated with `T => Boolean`; under `vss`,
  `String_Type` is the controlled `Virtual_String`.
* *Reduction.* 8 lines, no dependency: a library-level object of
  `array (Boolean) of <controlled record>` ICEs at `-O2`. A 2- or 3-literal
  user enumeration, `1 .. 2`, or a non-controlled component does not.
* *Other compilers.* GNAT FSF 13.2, 14.2 and 15.1 **x86_64** (Rosetta)
  compile the reproducer at `-O2`/`-O3`. No GCC 16 x86_64 nor aarch64 GCC 15
  was available (the local 15.2.1 toolchain is unusable: exec format error),
  so version vs. target is not pinned down.
* *Workaround.* `aclida_cli.gpr` adds `-fno-tree-loop-vectorize` to
  `aclida-cli-types-constrained-booleans.adb` only. All five backends pass
  (1556/1556, `vss` included). Applications instantiating
  `Constrained.Enumerations (Boolean)` themselves under `vss` with GNAT 16.1
  aarch64 would need the same switch on their unit.
* *Report.* Draft (not submitted) with the reproducer, flag matrix and
  `gcc -v`: `docs/toolchain/ki-001-gcc-bug-report.md`. Remove the workaround
  once a fixed GNAT is in the Alire index.

---

## KI-002 — Operands after `--` are resolved as subcommands

**Found:** 2026-09-28 while writing `Aclida_Utf8_Argv_Tests`.
**Roadmap:** `DELIMITER-OPERAND-DISPATCH` (tier 3).

**Symptom.** On a root in the default (command) mode, every token after the
`--` delimiter is still considered for subcommand resolution:

```text
$ aclida-doc --output-dir out -- foo
Error: Unknown command 'foo'.            # expected: 'foo' is an operand
$ aclida-doc --output-dir out -- help
<prints the help>                        # expected: 'help' is an operand
```

Since every root receives the `completion` sub-command at `Run` time (and a
root with its own sub-commands also receives `help` / `version`, W5-Q1), any
root with positional arguments is affected unless it is switched to direct
mode (`Set_Direct_Mode`).

**Root cause (analysis).** The parser does route post-delimiter tokens to
positional arguments (`Aclida.CLI.Parsing.Parser`, "After delimiter,
everything is positional"), but the parse tree only records *that* a
delimiter was seen (`Parse_Tree.Has_Delimiter : Boolean` in
`aclida-cli-parsing-ast.ads`), not *where*. Command resolution in
`Root_Command.Run_With_Argv` (`Cmd.Resolve_Command`, around the second
"Unknown command" diagnostic) walks the positional list from the start and
cannot tell operands after `--` from command words before it.

**Expected behaviour (POSIX Guideline 10, clap, picocli, cobra).** `--`
terminates option *and* command processing: nothing after it is an option
or a subcommand name.

**Suggested fix.**

1. Record the delimiter position in the parse tree (e.g. `Delimiter_Index :
   Natural` = number of positional arguments seen before `--`; 0 when absent),
   keeping the SPARK contracts of `Mark_Delimiter` in sync.
2. Stop subcommand resolution (and the hybrid-mode "try as subcommand"
   fallback) at that index; positional binding continues past it.
3. Tests: `app -- help` binds `help` as an operand in command, hybrid and
   direct modes; `app sub -- sub2` resolves `sub` only; a root with no
   positional arguments reports an unexpected operand (not "Unknown command").
   The workaround in `Aclida_Utf8_Argv_Tests.Test_Positional_After_Delimiter_Non_ASCII`
   (`Set_Direct_Mode`) can then be removed.

**Resolution (2026-09-28, `e4fd71e`).** Fixed as suggested: `Parse_Tree`
records `Delimiter_Index` and `Command_Word_Limit` bounds `Resolve_Command`,
the Step 6.5 "Unknown command" check, the direct-mode `version` shortcut and
`Should_Early_Exit`. Requirements: FUNC-PARSE-006 (amended) and the new
FUNC-PARSE-023. The latter adds the "Unexpected argument '{0}'." usage error for
any unbound positional (Strict mode; Permissive/Collector ignore), and keeps
"Unknown command" before `--` on commands with subcommands in command mode
(hybrid mode only when no positional is declared). Tests:
`Aclida_Delimiter_Dispatch_Tests` (38); the `Set_Direct_Mode` workaround is gone.

---

## KI-003 — Option occurrence policy (repeated options, greedy values)

**Found:** 2026-09-27 while dogfooding the framework in `aclida-doc`
(ADR-0028).
**Roadmap:** `OPTION-OCCURRENCE-POLICY` (tier 3).

**Symptoms.**

1. *Repeats are silently accepted.* An option declared with a single-value
   arity (`Arity.Optional`, `Arity.Exactly (1)`) accepts any number of
   occurrences: `--output-dir a --output-dir b` binds two values and the
   caller has to pick one (`Get_Value` returns the first). Arity is only
   validated for positional arguments: the Step 7.6 loop in
   `Root_Command.Run_With_Argv` is filtered on `Args.Is_Argument`.
2. *Repeatable implies greedy.* The only way to declare a repeatable option is
   an arity whose maximum is > 1, which makes it *variadic*: the parser then
   consumes every following bare token as an extra value
   (`Aclida.CLI.Parsing.Parser`, "For variadic options, consume additional
   consecutive Argument tokens"). `--no-section EXAMPLES AUTHORS` silently
   swallows `AUTHORS`. There is no way to say "one value per occurrence, any
   number of occurrences".
3. `Arity` therefore conflates two independent axes: values *per occurrence*
   and number of *occurrences*. `Is_Repeatable` (completion) and the
   environment multi-value decoding (`Is_Variadic`) both derive from it.

**Reference behaviour.**

* clap 4: a single-valued option given twice is an error ("the argument
  '--x' cannot be used multiple times"); `ArgAction::Append` = repeatable, one
  value per occurrence; `num_args` = values per occurrence; `overrides_with`
  opts into last-wins.
* picocli: overwriting a single-valued option is an error unless
  `overwrittenOptionsAllowed`; `arity` = values per occurrence, collection
  fields accumulate occurrences.
* cobra/pflag, click: last value wins.

**Suggested framework design.**

1. Split the two axes on options:
   * `Arity` keeps meaning *values per occurrence* (default exactly 1 for a
     valued option); only an arity with max > 1 is variadic/greedy.
   * A new occurrence policy, e.g. `type Occurrence_Policy is (Single,
     Repeatable, Last_Wins)`, settable per option (factory parameter
     `Occurrences => ...`) with a root-level default.
2. `Single` (default): a second occurrence is a usage error, reported through
   the standard validation path and i18n catalogue (new msgid, e.g.
   "Option '--{0}' cannot be used more than once").
3. `Repeatable`: each occurrence appends exactly its own values (no greedy
   capture beyond the per-occurrence arity); `Value_Count` = total values.
4. `Last_Wins`: later occurrences replace earlier ones (POSIX alias override
   idiom), for apps that want it.
5. Enforce the per-occurrence arity for options too (extend Step 7.6 beyond
   `Is_Argument`).
6. Re-derive `Is_Repeatable` (completion already-used filter) and the env
   multi-value decoding from the occurrence policy instead of the arity.
7. Flags: keep `Occurrence_Count` (`-vvv`) but align the policy (a repeated
   non-counting flag under `Single` is an error).
8. Help/IR: expose the policy (e.g. `...` suffix for repeatable options) and
   in the Command IR JSON dump, so the renderers can document it.

**Impact on `aclida-doc` once done.** Declare `--see-also` / `--no-section`
as `Repeatable` with one value each, leave the other options `Single`, and
delete the docgen-side workarounds: the `Last_Image` "last one wins" helper
and the `Arity.Optional` choice in `Aclida_Docgen.Command`, plus the matching
tests in `aclida_docgen_options_tests.adb` (repeated option last-wins becomes
a usage-error test).

**Resolution (2026-09-28, `b135fea` cli, `3b92dff` docgen) — fixed, design
in ADR-0029.**

* *Arity per occurrence.* An option's `Arity` counts the values of one
  occurrence; option factories default to `Single_Value_Arity` (exactly 1)
  and reject a minimum of 0 (Pre). Only a maximum > 1 is variadic, and the
  parser now stops the capture at that maximum (it was unbounded). Step 7.6
  validates the per-occurrence arity of options too (FUNC-PARSE-024).
* *Occurrence policy.* `Aclida.CLI.Occurrences`: `Single` (default, changed
  by `Root_Command.Set_Default_Occurrence_Policy`), `Repeatable`,
  `Last_Wins`, per option and per flag (`Occurrences =>`, re-exported by
  `Aclida.CLI.Arguments`). A repeat under `Single` stops the run at the new
  Step 7.5.2 with `Error: Option '{0}' cannot be used more than once.`
  (i18n ctxt `error`, `Exit_Usage_Error`). `Last_Wins` replaces every value
  of the earlier occurrences. Occurrence boundaries are recorded in the
  parse tree (`Is_Continuation`), and counting uses per-run locals
  (FUNC-PARSE-025).
* *Flags.* `-vvv` counts only for a `Repeatable` flag; `--no-x` is an
  occurrence of the same flag and now reads as unset (it read as set);
  `Get_Flag_Count` counts the effective positive occurrences.
* *Environment.* Not an occurrence: any command-line occurrence replaces it.
  The `:` multi-value decoding follows the policy (`Repeatable` or max > 1).
* *Required options* (discovered while splitting the axes: `(required)`
  came from the arity minimum and was never enforced). New `Required`
  parameter, checked over the whole command path; satisfied by the command
  line, env or a configuration provider, not by the default; `Required`
  with a `Default` is rejected at declaration (FUNC-PARSE-026).
* *Level binding* (discovered too: every occurrence bound to the first
  registered handle, so a subcommand's own `--x` never received its value).
  An occurrence binds to the nearest declaration from the level where it is
  typed; an option not declared on that path, or an ancestor's option with
  `Inheritable => False`, is an unknown option under FUNC-PARSE-007
  (FUNC-PARSE-027).
* *Derived surfaces.* Completion re-suggests `Repeatable`/`Last_Wins`
  options; help shows `<X…>` for variadic or repeatable options, a
  `(repeatable)` note, and a combined arity annotation (no more
  `(optional)` on single-value options, FUNC-HELP-005/015); the Command IR
  dump carries `x-aclida-occurrences` (REQ-IRJSON-014), which the docgen man
  and Markdown renderers now document (REQ-MAN-009, FUNC-MKDN-008).
* *`aclida-doc`.* `--see-also` / `--no-section` are `Repeatable`; the other
  options are `Single`. `Last_Image` and the `Arity.Optional` declarations
  are gone, and the last-wins test is now a usage-error test; ADR-0028
  point 5 is amended.
* *Tests.* CLI 1650/1650 on the five backends (four new suites); docgen
  235/235, with the wide-backend output byte-identical to the goldens.

---

## KI-004 — Terminal output is not UTF-8 encoded on wide backends

**Found:** 2026-09-28 while validating KI-002 with `aclida-doc` built under
`STRING_TYPE=wide_wide_string`.

**Status: Closed — obsolete (U7, 2026-12-31): the wide back ends it describes are gone (ADR-0045). The terminal writes its bytes with `write(2)` (`libs/aclida_terminal/src/aclida-terminal-platform.adb`, `Write_All`), so no `Ada.Wide_Text_IO` encoding is on the framework's path; the only wide `Flush` is for the application's own streams (`aclida-terminal-platform.adb`, `Flush_Application_Streams`). Nothing in the tree depends on the anystrings fix (`d9781e6`): no `anystring` in any `libs/*/alire.toml` or `tools/ci/siblings.txt`.**

**Symptom.** A non-ASCII token echoed in a diagnostic is written as a raw
Latin-1 byte instead of UTF-8 on the wide backends; the `standard` backend is
correct (it stores UTF-8 bytes and writes them through):

```text
$ aclida-doc -- é            # wide_wide_string build
Error: Unexpected argument '\351'.     # od -c: single byte 0xE9, expected c3 a9
$ aclida-doc --bogus-é
Error: Unknown option 'bogus-\351'.
```

The value itself is right (argv is decoded to code points since `b27f263`, and
the in-process tests that read messages through the translation spy pass on
every backend); only the final write is mis-encoded.

**Root cause (analysis).** `Aclida.Terminal.Put_To_Sink` / `New_Line`
(`libs/aclida_terminal/src/aclida-terminal.adb`) write through the anystrings
`STIO` layer, which on wide backends uses `Wide_[Wide_]Text_IO` with the default
encoding (Latin-1 / brackets) rather than UTF-8 (`WCEM=8`).

**Suggested fix.** Encode at the terminal boundary: either open/select the
standard files with the UTF-8 form (`"WCEM=8"`), or convert each run with
`As_UTF_8` and write bytes through `Ada.Text_IO`. Add a regression test that
captures real stderr bytes on a wide backend (subprocess or a Capture sink
compared in encoded form).

**Resolution (2026-09-28, anystring `d9781e6`).** Fixed in anystrings, not in
Aclida. The encoding of `Ada.Wide[_Wide]_Text_IO` files is fixed by the main
program's `-gnatW` switch (or binder `-W`), brackets by default. Aclida's own
test suite gets `-gnatW8` from the Alire config, but almost every other main
in the repo (docgen, examples, `libs/common` tests) redefines
`Default_Switches` without it, and so would any application. The wide
`String_Types.Text_IO` bridges now use plain `Ada.Text_IO` files and
encode / decode UTF-8 themselves, like `vss`. The same test also showed the
`uxstring` bridge writing Latin-1 whenever the value fits, and the `vss` /
`uxstring` `Get_Line` raising on invalid UTF-8. All five backends now write
UTF-8 and read UTF-8 with a Latin-1 fallback. Regression suite:
anystrings `Text_IO_Test`; its test binary is bound with `-Wb` so that
`-gnatW8` cannot hide a regression. Verified: `aclida-doc -- é→` under
`wide_wide_string` prints `c3 a9 e2 86 92`. Breaking (anystrings):
`String_Types.Text_IO.File_Type` is `Ada.Text_IO.File_Type` on the wide
backends; nothing in Aclida depended on the old type.

---

## KI-037 — Large by-value `Command_Registry` frames overflow the 8 MiB stack under `vss`

**Found:** 2026-09-29, S2 end-to-end run (history and the `__dump-registry`
fix in [improvement-backlog.md](improvement-backlog.md) § KI-037).

**Status: Closed — obsolete (U7, 2026-12-31): the symptom and the frame sizes above were measured under the `vss` back end, which ADR-0045 removed. No frame has been measured under `Aclida.UTF_8.UTF_8_String` (not verified here). The heap rule for test registries is still in force: it is ADR-0043 D20b, restated in § "What remains" below and not dropped by this closure.**

**Symptom (before the 2026-10-27 fix).** Under the `vss` anystrings backend
`showcase_app --help` (and any example whose help path builds a document) died
on an 8 MiB main stack instead of printing:

```text
$ cd libs/cli/examples/showcase_app && STRING_TYPE=vss alr build
$ ulimit -S -s 8176 && ./bin/showcase_app --help
... error: STORAGE_ERROR: stack overflow
```

`__dump-registry` no longer overflows (its snapshot lives in an
`Indefinite_Holders.Holder`, `48b5ef1`), and the `New_Root_Command` /
`Set_Handler` frames were reduced in `bd82776`; the help path was the remaining
one until the fix below.

**Cause.** `Command_Registry` is a bounded vector of 256 commands × 100
`Option_Def` and is about 8.9 MB under `vss` (where `String_Type` is the
controlled `VSS.Strings.Virtual_String`). `-fstack-usage` on the pre-fix vss
build named the frame:

```text
 9108496  libs/cli/src/aclida-cli-help-builder.adb:1533:4:Build_Help_Document_With_Capabilities
 9105536  .../adainclude/a-coinho.adb:339:4:Read            (Indefinite_Holders, never called)
 9105472  .../adainclude/a-coinho.adb:323:4:Put_Image        (Indefinite_Holders, never called)
```

Before the fix, `Build_Help_Document_With_Capabilities` tried to avoid the
temporary by building `Builder_Copies` with an allocator aggregate, but
`Root.Get_Registry (Root_Cmd)` returned the registry **by value**, so the
compiler materialised a ~8.9 MB copy in the caller's frame. One such frame
exceeded the 8 MiB stack macOS gives a process. The frame listing above is the
pre-fix build.

**Workaround (2026-10-15).** The scripts that run the example and probe
binaries raise the soft stack limit through `tools/stack_limit.sh`:
`tools/run_e2e.sh` and `libs/cli/tests/scripts/run-all-backends.sh` call
`aclida_require_stack` at startup (65520 KiB, the macOS maximum; kept when the
limit is already higher, `unlimited` on Linux), and `tools/prove.sh` reuses the
same helper. When the hard limit cannot reach 65520 KiB the scripts print the
required size and the current hard limit and exit non-zero, so a bare
`STORAGE_ERROR` is never the first symptom. The e2e/backends scripts no longer
depend on the caller's `ulimit`.

**Fix (2026-10-27) — help/IR path only.** The production help path no longer
takes a stack copy of the registry.
`Aclida.CLI.Help.Builder.Build_Help_Document_With_Capabilities` used to fill
its heap record with `Root.Get_Registry (Root_Cmd)` in an allocator
aggregate. The function returns `Command_Registry` by value, and under GNAT
15.1.2 the result is built in a ~9 MB temporary in the builder's frame before
it reaches the heap object: `-fstack-usage` measured
`Build_Help_Document_With_Capabilities` at 9,108,448 B. Assigning the result
to the component instead, or marking `Get_Registry` `pragma Inline`, made no
difference.

The builder is `Aclida.CLI.Help.Builder`, a *different* package from
`Aclida.CLI.Commands.Root_Command`, so it cannot read the private `Registry`
component. The fix is the new **internal** child unit
`Aclida.CLI.Commands.Root_Command.Internal` (spec + body in
`libs/cli/src/aclida-cli-commands-root_command-internal.{ads,adb}`,
`SPARK_Mode => Off`), whose
`Copy_Registry (Root; Registry : out Command_Registry)` assigns
`Root.Registry` straight into the destination. The builder now does
`Copies := new Builder_Copies'(Registry => <>, ...)` followed by
`Internal.Copy_Registry (Root_Cmd, Copies.Registry)`. That frame measures
**38,576 B** — a 236× reduction — and the three
`Aclida_Help_Stack_Probe_Tests` probes (production `--help`, public
Builder/Renderer handle, custom renderer) pass on every backend inside their
8 MiB task. The `vss` suite no longer dies in `_platform_memmove` from
`get_registry`.

**Public API (lot L5, ADR-0043 D5).** `Root.Get_Registry` is removed, not
deprecated. Its callers use the targeted queries `Has_Root`, `Command_Count`
and `Get_Command` (ADR-0043 D4), which read the registry in place and never
return it. The public by-value copy is gone.

**The seam is deliberately, visibly internal.** `Aclida.CLI.Commands.Root_Command.Internal`
is a *public* child unit — a private child would be invisible to
`Aclida.CLI.Help.Builder` — so applications can `with` it by accident. It is
therefore labelled framework-internal in its own header (not part of the
public API; may change or disappear in any release without notice) and is not mentioned in
`docs/guide/`: the supported surface stays `Aclida.CLI.Commands.Root_Command`,
and this unit may change or disappear without a deprecation cycle.

**What remains.** Lot L6 (ADR-0043 D20a/D20b) removed the last by-value
registry: `Create_Registry` is gone, and each test holds its registry in a
heap-allocated `Scoped_Registry`. `libs/cli/tests/scripts/run-all-backends.sh`
and `tools/run_e2e.sh` no longer source `tools/stack_limit.sh`; the five
backends and the e2e pass with `ulimit -S -s 8192` (no helper). The largest
test frame is now 1.19 MB (it was 18.2 MB), and the largest `libs/cli` proof
run under 8 MiB (`tools/prove.sh cli`) passes with zero legality errors.
`tools/prove.sh` still sources the helper for the other crates, which were not
measured under 8 MiB. Lot L7 (the 1.94 MB `Section_Group` swap, D7) is done (see
**Status** below). The durable reduction, shrinking `Command_Registry` under `vss` (about 2.2 MB per registry, the
ADR-0031 follow-up), is not done either.

**Other callers.** `Get_Registry` had no production call site. The help builder
copies through `Root_Command.Internal.Copy_Registry` (the fix above), and its six
former test call sites use the queries since L5. The Command IR dump path does not use
it either: `Handle_Dump_Registry` reads `Current_Root.Registry` in place from
inside `Aclida.CLI.Commands.Root_Command`'s own body and hands
`Ser.Make_Dump_Input` a `Registry_Holders.Holder` (`Emit`/`Make_Dump_Input`
frames measure 144 B and 46,224 B under `vss`), so it needs no change.

**Measured state (2026-11-15, GNAT 15.2.1, `vss`).** The help path frame is
38,592 B (`Build_Help_Document_With_Capabilities`, `help-builder.adb`), down
from 9,108,448 B. The largest frame on an executed path is the 1.94 MB
`Section_Group` `Swap` (`help-builder.adb:300, 314`); the next is 0.89 MB
(`Fire_Error_Hooks`). In 47 sampled example invocations under an 8 MiB stack,
with `tools/stack_limit.sh` not sourced, there is no `STORAGE_ERROR`. The sample
does not cover every shipped path (study § 3).

**Decision (2026-11-15, [ADR-0043](adr/0043-option-occurrence-state-and-registry-queries.md)).**

* The registry is never exposed. Callers use the targeted queries
  `Has_Root (Root)`, `Command_Count (Root)` and `Get_Command (Root, Id)`,
  together with the existing `Is_Topic_Command`.
* `Root.Get_Registry` is removed (not deprecated) in lot L5, done.
* `Root_Command.Internal` stays the private copy-out seam of the help builder,
  documented as the only internal path. This is the T3-10 decision.
* `tools/stack_limit.sh` is removed from `run-all-backends.sh` and `run_e2e.sh`
  in lot L6, once the test registry locals no longer need it. `prove.sh` keeps
  the helper only if its `libs/cli` check under 8 MiB fails.
* The 1.94 MB group-array copy made by `Group_Vectors.Swap` is fixed in lot L7 (done, 2026-11-17); the renderer's by-value copy of one group (121 KB) is fixed in the same round.

**Status: CLOSED (2026-11-17, lot L7; renderer copy fixed in the same review round).**
`Sort_Groups_In_Place` in the help builder no longer calls `Group_Vectors.Swap`.
Its formal-container body copies the whole group array (16 groups, about 1.94 MB)
into a stack temporary. The sort now swaps through a heap scratch element owned by
a `Limited_Controlled` holder: the element is allocated on the first move and the
holder's `Finalize` frees it on every exit path, so the sort has no exception
handler. The group order is unchanged; the help goldens and the five backends are
unchanged.

**Renderer copy.** `Append_Default_Section` (`help-renderer.adb`) took each rendered
group by value with `Group_Vectors.Element`. It now takes a `not null access constant`
reference (`Group_Vectors.Constant_Reference`). Its `-fstack-usage` frame fell from
127,264 B to 6,224 B.

**Sizes (vss, measured).** One `Section_Group` is 121,040 B (`Max_Entries_Per_Section`
= 128 entries of about 945 B). The 1.94 MB figure in the earlier text is the whole
16-group array that `Group_Vectors.Swap` copied, not one group.

**Measured after L7 and the renderer fix** (`-fstack-usage` on `libs/cli`,
`STRING_TYPE=vss`, GNAT 15.2.1; the flag was added only for the scan and then
reverted). Every frame over 512 KiB in `libs/cli/obj`:

| Frame | Bytes | Kind | Status |
|-------|------:|------|--------|
| `Indefinite_Holders.Read` (`a-coinho.adb:339`) | 9,105,504 | static | never called; residual (study §3.2) |
| `Indefinite_Holders.Put_Image` (`a-coinho.adb:323`) | 9,105,488 | static | never called; residual |
| sparklib `Group_Vectors` `REVERSE_ELEMENTS` (`formal-vectors.adb:1195`) | 1,937,216 | static | no caller in `libs/cli` |
| sparklib `Group_Vectors` `SWAP` (`formal-vectors.adb:1259`) | 1,937,184 | static | no caller in `libs/cli` |
| `root_command.adb:6768` `Fire_Error_Hooks` | 888,608 | static | not a group type (study §3) |
| `context.adb:323` `Record_Occurrence` | 887,680 | static | option occurrence code, not a group type |
| `root_command.adb:6720` `Run_Core` | 783,808 | dynamic | static part only; no group type in the body |
| `root_command.adb:3642` `Classify_Levels` | 575,088 | dynamic | static part only; no group type in the body |

The help builder and renderer have no frame over 6,224 B. `Sort_Groups_In_Place`
is 128 B, `Swap_Groups` 704 B, `Scratch_Holder` `Finalize` 48 B.

**Dynamic frames.** GCC marks a frame `dynamic` when it cannot give a fixed size;
the `.su` number is then only the static part, so a dynamic frame can hide a copy.
A `Section_Group` copy is not dynamic: before the fix the copy showed up in the
static frame of `Append_Default_Section`. The renderer and builder frames marked
`dynamic` (`Render_Section`, `Annotation_Text`, `Render`, `Fill_Section` at 44,448 B
`dynamic,bounded`) were checked by source: no `Section_Group`, `Group_List` or
`Definition_List` local and no whole-list function result in their bodies.

**Residual (not in scope).** The `Indefinite_Holders` `Read`/`Put_Image` instances
(9.1 MB each) are never called; they come from the Command IR serialization
(study § 3.2). They are a frame of code that never runs, so they are left as they
are. The durable reduction of `Command_Registry` under `vss` (about 2.2 MB per
registry, the ADR-0031 follow-up) is not done.

---

## KI-039 — GNATprove rejects impure functions in SPARK specs

**Found:** 2026-10-03, `cd libs/cli && alr exec -- gnatprove -P aclida_cli.gpr`
(about 60 s, exit 1). The analysis covers the whole project closure, termicap
included.

**Symptom.** Legality errors before any proof:

```
aclida-terminal.ads:306:13: error: nonvolatile function "Open" with volatile
  input global "Termicap.Capabilities.Cache" is not allowed in SPARK [E0006]
aclida-terminal.ads:433:13: error: function "Render_To_String_Type" with output
  global "Aclida.Style.Detection_Cache" is not allowed in SPARK [E0005]
termicap-tty.ads:62:13: error: nonvolatile function "Is_TTY" with volatile
  input global "Override_State" is not allowed in SPARK [E0006]
```

plus the same class on termicap's `Probe_Wcwidth_Level`, `Detect`,
`Detect_Full`, `Get_Full` (`termicap --mode=check` failed too).

**Root cause.** GNATprove generates the globals of SPARK_Mode Off bodies, and a
protected object counts as volatile. The SPARK specs declared plain functions
over bodies that read or fill protected state: termicap's capability caches,
its OSC session guard and `Override_State`; `Aclida.Style`'s background-mode
cache, reached by `Render_To_String_Type` through `Walk_Buffer` →
`Prefix_For` / `Suffix_For` → `Build_SGR_Open` → `Resolve_Channel` →
`Resolve_Adaptive` → `Get_Cached_Or_Detect` (cache install and a possible
OSC 11 probe). In termicap a `pragma SPARK_Mode (Off)` meant for the
`*_Full` section followed `Get`, so it applied to `Get` alone.

**Fix (2026-10-03).**

* termicap `2883ec6` (and `4175ad4`, test build on stock AUnit 26):
  `Volatile_Function` on `Get_Override`, `TTY.Is_TTY` / `Query_All`,
  `Color.Detect_Color_Level`; `Side_Effects` on `Capabilities.Detect`, `Get`,
  `Detect_Full`, `Get_Full` and `Wcwidth.Probe_Wcwidth_Level`; the misplaced
  pragma removed; `Scoped_Override` made limited private (controlled
  completion in a SPARK_Mode Off private part); `Reset_Override` lost its
  `Post => Get_Override = Auto` (a volatile call is illegal there);
  `Environment.To_Lower_String` given a contract (GNATprove 15.1 bug box
  without it). Termicap now passes `--mode=check_all` and the default mode
  (no error, 218 unproved medium checks).
* `Aclida.Style`: a pure render path. `Render`, `Prefix_For` and
  `Suffix_For` gain overloads with an explicit `Background : Background_Mode`
  that touch neither the detection cache nor `Termicap.Capabilities.Get`;
  `Needs_Background_Mode (Style, Caps)` (pure) and
  `Resolve_Background_Mode (Style, Caps)` (`Side_Effects`, detects only when
  needed). The detecting forms delegate to them.
  `Current_Background_Mode` is `Side_Effects`,
  `Current_Background_Detection_Strategy` `Volatile_Function`.
* `Aclida.Terminal`: `Render_To_String_Type (B, Caps, Background)` is pure
  (breaking: the `Background` parameter is new and required);
  `Needs_Background_Mode (B, Caps)` and `Resolve_Background_Mode (B, Caps)`
  (`Side_Effects`) added; `Open` is `Side_Effects`; `Emit` resolves the mode
  once per call, only for an adaptive span emitted in color.
* `Aclida.CLI.Errors` resolves the mode before rendering.  (The legacy
  `Aclida.CLI.Help.Formatters.Format_Terminal_Color` path was deleted by
  Track 2 / W2-RL, A20.)

Rendered bytes are unchanged (goldens, unit suites on the five backends,
`tools/run_e2e.sh --all-backends`). Only the number of background probes
under `Always_Check` can drop (one per render instead of one per adaptive
channel).

**Still open.** `gnatprove -P aclida_cli.gpr` is still red, for reasons the
errors above used to hide (gnatprove stops dispatching units after the first
failures, and `gnatprove.out` keeps stale per-unit results):

1. Third-party `vss_text` (in the closure through anystrings, whatever the
   backend): `vss-implementation-referrers.ads` fails SPARK checking on its
   own ("`Magic_String_Base'Class` is not allowed in SPARK (due to controlled
   types)", reproducible with `-u vss-implementation-referrers.ads`), and
   gnat2why overflows the 8 MB stack on the UCD tables (`ulimit -s 65520`
   works around the latter).
2. `libs/cli` itself. **Current state (2026-11-20):** 0 legality errors (the
   T3-6c amendment below, and the baseline `tools/proof_baseline/cli.txt`, which
   records no legality error) and **130 unproved checks** (12 high, 111 medium,
   7 low). The breakdown that follows is the **2026-10-31** measurement, when
   the count was 3 150 legality/flow errors and 164 unproved checks; kept as
   history. `tools/ci/partition_cli_errors.py` assigned each SPARK_Mode
   violation and instantiation error to an **association** tier
   (co-occurrence, not causation); it exits non-zero only if a diagnostic
   matches no tier:

   | Family | Count |
   |---|---|
   | record component type whose primitive equality is not in SPARK (access-to-subprogram in a record: `Handler_Procedure`, `Middleware_Procedure`, `Next_Procedure`, the hook procedures, `Predicate_Function`) | 1 047 |
   | `violation of aspect SPARK_Mode` — **1 197** are *associated* with the carrier types below, **4** with the parsing seam X3 addresses | 1 201 |
   | `instantiation error at spark-containers-…` — **612** associated with the carrier types, 4 with constrained-type generics, 2 unresolved | 618 |
   | limited views (`limited with` in `-prerequisites`, `-help-renderer`) | 28 |
   | remainder (modular `Range_Shifted`, container `Model` aggregates, lexer box aggregate, `SPARK_Mode` Off callees) | 256 |

   **Up to 2 856 of the 3 150 errors are *associated* with those carrier
   types** (1 047 direct + 1 197 SPARK_Mode + 612 instantiation). This is an
   upper bound from co-occurrence, **not** a causal count: making a type legal
   does not necessarily remove every diagnostic whose unit names it. The plan's
   T3-3a step measures the real FIXED set with one carrier before the rest is
   scoped. Per unit, the largest are `aclida-cli-execution.ads` (684),
   `-command.ads` (547), `-prerequisites.ads` (538), `-hooks.ads` (447).

Point 1 is settled (2026-10-04): proof is scoped to the Aclida projects.
`tools/prove.sh` proves each crate on its own sources (`--no-subprojects`,
stack raised to 64 MiB); vendor code in the closure is read for its
contracts, never proved. `aclida_terminal`, `style`, `common`, `reflow`,
`layout` and `docgen` pass.

Point 2 is deferred by decision (2026-10-04): `tools/prove.sh cli` stays
red until each unit gets either a real SPARK port or an explicit,
documented SPARK_Mode Off boundary. The ordered work list, with the measured
cost of each item and the proof-cache tooling it should use, is
`docs/plans/2026-10-31-track3-spark-prep.md`. The CI job `prove-flow`
(`.github/workflows/ci.yml`) runs `tools/prove.sh cli -- -k --mode=flow` and
fails only when its findings are not in `tools/proof_baseline/cli.txt`
(`tools/ci/check_prove_flow.sh`).

`-help` (2026-10-10, help-extension-contract-v2 prove task): the three
`E0005` errors of the help units (`Get_Arity_Description`,
`Get_Option_Arity_Description` and `Help.List_Layout.Render_Definition_List`,
whose SPARK_Mode Off bodies write the style detection cache through the
detecting `Style.Render`) are declared `with Side_Effects`, so
`aclida-cli-help` and `-help-list_layout` are analysed at last: the pull
facade (ADR-0036) is proved at Silver — no unproved run-time check — with
four residual functional checks recorded in
`workflow/help-extension-contract-v2/notes.md` (the `Group_Title` Post needs
an anystrings contract `Length (Empty_String) = 0`; three `Annotation_Vectors`
equality parameter checks need a Post on `Details_Equal`).

**Amendment (2026-11-13, T3-6c).** The validator storage of the constrained
families is fixed. The 14 KI-039 legality lines of `tools/prove.sh cli` are
gone: the access-to-function vectors of `Constrained.Strings` (in
`root_command`) and of `Constrained.Enumerations` (in
`completion-shells-arguments`). `tools/prove.sh cli -- -k`: 134 findings,
0 errors, 134 unproved checks. `tools/prove_diff.sh cli`: FIXED 14, NEW 0
(baseline not updated). So **cli has 0 legality errors on the instantiated
library** (`Constrained.Strings`, `Constrained.Enumerations`, the library
units). The four numeric generics (`Integers`, `Floats`, `Fixed_Point`,
`Modular`) are not instantiated in the library, so GNATprove does not analyse
them. A draft instantiation unit shows **2 051 errors** in their SPARK surface
(tagged typed rules, access constructors, attributes): measured and classified
in `workflow/t3-6/t3-6c-numeric-generics-debt.md`, tracked as T3-12 in
`docs/plans/2026-10-31-track3-spark-prep.md`. The validator store itself has no
error in those instances.

---

## KI-040 — Help extension contracts pass document-sized records by value

**Found:** 2026-10-09, Track 2 W2-RL re-review (W2-RL-007; Q23 / A23).

**Symptom.** Two public help contracts pass large records *by value*:

* `Aclida.CLI.Help.Renderer_Func` (the custom-section-renderer callback) takes
  `Section : Help_Section`.  `Help_Section` is 754,624 bytes on the `standard`
  backend and 1,936,448 bytes on `vss` (it carries the largest
  `Section_Content` variant, a `Group_List`).
* `Aclida.CLI.Help.Layout` primitives (`Measure_Definition_Width`,
  `Render_Definition_List`) take `Entries : Definition_List`: 47,112 bytes on
  `standard`, 120,840 bytes on `vss`.

GNAT implements these `in` parameters by reference, so no runtime copy is
performed in practice, and the shipped 8 MiB stack probes pass on all five
backends.  But *by-reference is a GNAT implementation choice, not a language
guarantee*: an Ada compiler is free to copy an `in` parameter of a definite
record type, and a future compiler or an optimization change could overflow
an application stack.

**Reproduce.**  `libs/cli/tests/probe_help_surface/help_surface_probe` prints
the sizes per backend:

```
standard: Help_Section=754624  Group_List=754568  Definition_List=47112
vss:      Help_Section=1936448 Group_List=1936264 Definition_List=120840
```

**Status: recorded, not changed.**  Converting the contracts to an explicit
by-reference mode (access-to-constant parameters, or a new opaque section
handle) would change the frozen custom-section-renderer contract and the
Layout API, which Track 2 deliberately kept stable.  The document-sized
`Section_Vector`/`Section_Vectors` types *were* moved to the private part of
`Aclida.CLI.Help` under the same review (W2-RL-005/A23), so an application can
no longer declare a 12-31 MB help document; the remaining exposure is bounded
to one section/group.

**Follow-up.**  A help-extension-contract v2 design episode is scheduled after
W2 closes and before W3: an architecture task producing a tech-spec amendment
plus an ADR, with a human gate, covering by-reference section/definition
access and any custom-renderer signature change.

**Design (2026-10-10, human gate pending).**  The episode produced
`docs/tech-specs/help-extension-contract-v2.md` and ADR-0036 (proposed):
the callback becomes `(Document : Help_Document; Section : Section_Index)
return Aclida.Terminal.Terminal_Buffer` and pulls the section through
contracted query functions; `Help_Section`, `Group_List` and
`Definition_List` become private; a compile probe asserts every public help
type is at most 8 KiB on every backend.  The episode also found, by static
reading, that `Help.Builder` never releases the section / list / registry
temporaries it allocates with `new` (no `Unchecked_Deallocation` in the
unit; tech spec §5.10, open question OQ3) — to be confirmed with
`leaks --atExit` on `help_demo` by the task that touches the builder.

**Fixed (2026-10-10, help extension contract v2, ADR-0036).**  The
custom-renderer callback is now `(Document : Help_Document; Section :
Section_Index) return Aclida.Terminal.Terminal_Buffer` and pulls the section
through total query functions; `Help_Section`, `Section_Group`, `Group_List`
and `Definition_List` are private (the definition-list layout primitives moved
to the private child `Aclida.CLI.Help.List_Layout`); `Help.Renderer.
Render_Section` returns the framework's own rendering of one section as an
ANSI-free buffer.  The builder now constructs sections in place in the heap IR
and releases its registry / command copies on every path, so it leaves no
allocation behind (`llr_12_help.29`).  The positive compile probe in
`libs/cli/tests/probe_help_surface` runs on all five backends and asserts that
every public help type stays at or below 8 KiB (llr_12_help.27), which closes
the by-value exposure this issue recorded.

## KI-041 — Sensitive-value redaction: whole-tail over-redaction and scope limits

**Found:** 2026-10-13, PROV-SENS A92 / re-review 6 (integration sync).

The A92 simplified fallback redacts every token after a parse abort whenever
any argument in the command tree is declared sensitive.  Accepted for safety;
the residual limitations are:

- **Whole-tail over-redaction** — post-abort known option spellings and
  command names become `***` (trailing context is lost).
- **Conservative positional redaction** — when the resolved scope declares any
  sensitive positional, all positionals of that scope are redacted;
  optional/variadic layouts are not mapped slot-by-slot.
- **Inherited positionals** — only `Is_Inheritable` ancestors on the resolved
  path are considered; unusual nested inheritance is not separately tested.
- **Provider sensitivity pre-bind** — only *declared* sensitivity is
  attributed before binding; provider-reported sensitivity joins post-bind.
- **Optional-value options** — a bare `--color[=WHEN]` has no dedicated test.
- **Stage-2 clip assertion** — the A91 stage-2 test asserts non-empty output
  and no raise, not exact clipped caret geometry.

---

## KI-042 — Toolchain policy: per-crate resolution, not the machine-global selection

**Found:** 2026-10-14, follow-up D. The machine-global Alire toolchain
auto-updated to `gnat_native 16.1.0`, which broke `gmake check-tracer-solution`
and `gmake trace-check`; an agent downgraded the global selection to 15.1.2 as a
**temporary** measure (the operator owns that decision, not the repository).

**Why a global check was wrong.** The library crates do not pin a compiler:
their manifests constrain only the SPARK prover (`gnatprove =16.1.0`,
`sparklib ^16.1.0`), so they support a RANGE — floor GNAT 16 (llr_39_nfr.5,
human decision 2026-12-01; the GNAT 15 floor is withdrawn). The library family
is validated on `gnat_native 16.1.0` with GNATprove 16.1.0 and sparklib 16.1.0.
Historical record: on 2026-10-14/15 the floor was GNAT 15 and the family was
validated on 15.1.2 and 16.1.0. Pinning the libraries to the tracer's exact
15.1.2 blocked every operator and CI job on 16.1.0.

**Policy (current, 2026-12-01).** `tools/toolchain.expected` declares two
scoped policies: library crates (`libs/*` and their tests/examples) require
`gnat_native` major >= 16 (validated: 16.1.0); the tracer (`engine/ada_tracer`)
and the i18n extractor (`tools/i18n_extract`) keep their own exact pinned
compilers, 15.1.2 and 15.2.1, because on the current Alire index the libadalang
26 closure has no GNAT 16 solution (`libgpr2` 26.0.0 declares `gnat < 16`).
Historical policy (2026-10-15, human decision): the libraries required GNAT
major >= 15 and the tracer and i18n extractor were pinned to 15.1.2. `tools/check_toolchain.sh` asks Alire what each crate
RESOLVES (`alr show --solve`, reading `gnat=<v> (gnat_native)`) and compares it
with that crate's policy — it never reads the global selection as a gate and
never changes it. `gmake doctor` prints the global selection as information
only, then every crate with its resolved toolchain and policy;
`gmake check-toolchain-libs` and `gmake check-toolchain-tracer` gate `build` and
the tracer targets. The tracer's exact version is also checked by
`gmake check-tracer-solution` (its manifest pins, drift-checked on a fresh
solve).

**Closure rule (doctor).** The library-family crates share build artifacts
(`obj/`, `lib/`, per anystrings backend) and Alire solves ONE compiler per
closure, so they must all resolve the same `gnat_native`: a standalone build
under one compiler followed by a closure solved under another can reuse
objects and fail on incompatible `.ali` files. `gmake doctor` fails, listing
every library-family crate and its resolved version, when they disagree; the
build-path prerequisite (`gmake build`) stays per-crate policy only, because
closure consistency is a diagnostic, not a build gate.

**How to satisfy it.** A library crate out of policy: install or select a
GNAT 16+ compiler (`gnatprove`/`sparklib` 16.1.0 via the manifest; advice in
the message). A pinned crate out of policy: restore its pin (`gnat = "=15.1.2"`
for the tracer, `15.2.1` for the i18n extractor's policy key) and re-solve. The machine-global selection itself is
the operator's decision — the repository no longer depends on it.

**Alignment (2026-10-27).** Twelve library-family crates had drifted to
`gnat_native 16.1.0` while the rest of the closure resolved 15.1.2:
`libs/aclida_terminal`, `libs/aclida_terminal/tests`, `libs/layout`,
`libs/reflow`, `libs/reflow/tests`, `libs/reflow/examples/paragraph_demo`,
`libs/style/tests`, and the five `libs/style/examples/*`. They were aligned by
deleting each crate's `alire/alire.lock` and re-solving, because
`alr -n update` does not move a lockfile that already pins another compiler.
Lockfiles live in the gitignored `alire/` directory, so no lockfile change is
committed. The reproducible procedure — back the lockfile up next to itself,
delete and re-solve, roll back by restoring the backup — is in
`tools/toolchain.expected` (closure rule).

Gate results on 15.1.2: `build_all_crates` 7/7 crates (debug + release),
`gmake test` 2961 tests / 0 failures, `run-all-backends.sh` 2263 tests per
backend on all five, `run_e2e.sh --all-backends` 161 ok / 4 skip / 0 FAIL, and
every trace, requirement, i18n and format gate green. The `.ali` proof reads
each file's contents — an `.ali` starts with the line `V "GNAT Lib v15"` — and
was run from the repository root:

```text
find libs -name '*.ali' -not -path '*/alire/*' -exec grep -l '^V "GNAT Lib v15' {} + | wc -l   # 3874
find libs -name '*.ali' -not -path '*/alire/*' -exec grep -l '^V "GNAT Lib v16' {} + | wc -l   # 0
find libs -name '*.ali' -not -path '*/alire/*' -exec grep -L '^V "GNAT Lib v1[56]' {} + | wc -l # 0 (neither line)
find libs -name '*.ali' -not -path '*/alire/*' | wc -l  # 3874 total
```

So: 3874 objects, 3874 recording v15, 0 recording v16, 0 without either line.

One trap, recorded in `tools/toolchain.expected`: Alire's build directories
under `~/.local/share/alire/builds` are keyed by dependency hash, not by
compiler, so after such a switch they can hold `.ali` files from both
compilers and a bind fails with `... .ali is incorrectly formatted` or a
SIGTRAP in `register_foreign_thread`. Observed during this alignment: two such
bind failures (`a-szuvau.ali` under `vss`, `umwi-properties.ali` under
`standard`) that cleared when the same target was built again, which is
consistent with a stale mixed-compiler object in that cache. The cause was not
isolated further. That state is outside the repository: a task reports it and
leaves the cache alone; the remedy — clearing the affected cache directories —
is the operator's call.

The machine-wide toolchain selection stays on `gnat_native 15.2.1` (human
decision 2026-11-03; it was 15.1.2 on 2026-10-27). The repository still does not
depend on it. Update 2026-12-01 (lot gnat16-toolchain): the library policy is
now the GNAT 16 floor (`gnat_native 16.1.0`); the tracer keeps its `15.1.2` pin
and the i18n extractor its `15.2.1` pin, because `libgpr2 26` declares
`gnat < 16` on the current index (see `tools/toolchain.expected`, Policy 2).
Rollback: copy each `alire/alire.lock.bak-<date>` back over the re-solved
lockfile and run `alr -n build` in that crate, which re-resolves the former
compiler and recompiles the closure.

---

## KI-043 — GNAT bignum capacity and extended floating inputs

**Verified:** 2026-10-29, GNAT 15.1.2 on native arm64 and act x86_64.
`System.Generic_Bignums.Normalize`
sets `Bignum_Limit = 200` and accepts at most 201 32-bit limbs: exactly
6,432 bits. The boundary probe constructs `2**6431` successfully and observes
`Storage_Error` constructing `2**6432`; construction happens before conversion.
Consequently `10**5000` and `2**20000` cannot be valid `Big_Real` fixtures.

The conversion uses integer bit lengths, right division with sticky bits,
and binary long division. It never constructs an exponent-sized power or
multiplies a huge denominator by a mantissa. Working integers remain bounded
by the larger input width or the mantissa plus one bit. The largest power
constructed for 64-bit-mantissa `Long_Long_Float` has 67 bits.

The public parser checks an allocation budget before `Radix_Literals`:
mantissa digits plus absolute exponent must not exceed 1,900 for decimal
input or 1,500 for based/prefixed input. Both numerator and denominator fit
below the runtime limit, with headroom. Over-budget inputs return the existing
invalid-number-format result; they never attempt the oversized allocation.
This is a conservative lexical limit, so long spellings with cancelling
exponents can also be rejected. The direct `Valid_Big_Real` overloads bypass
the parser budget.

On x86_64, `Long_Long_Float` has a 64-bit mantissa and a 16,384-bit top binade.
Its exact `'Last`, predecessor and nearby rationals cannot be constructed as
GNAT `Big_Real` values. Decimal spellings in that extended range return the
defined invalid-value error despite fitting the machine float. On arm64,
`Long_Long_Float` has the same 1,024-bit range as `Long_Float`; direct top-binade
tests run there. Supporting the full x86_64 exact-input range requires a
different bignum runtime or an unbounded external exact-number representation.

**Update (2026-11-01).** Every string conversion now reads its numeral through
`Radix_Literals.Parse_Exact`, which returns the exact significand, radix and
scale, so no Vaton value is rounded on the way. Magnitudes are checked before
any power is formed: a non-negative exponent beyond the target's range is
`Out_Of_Range` without forming `10**S`, and a negative exponent whose value is
below half the smallest subnormal is a signed zero without forming `10**K`. A
decimal power of ten is formed only up to `10**1900` (6,311 bits, below the
6,432-bit capacity); a literal that needs a larger one is `Invalid_Format`. A
bit length is computed over at most 8,000 halvings. The significand of a parsed
literal is below `10**1900`, so every bignum stays within the capacity.

## KI-044 — `Long_Long_Float` values are not provable on x86_64

**Status:** fixed. No conversion reads or produces a `Long_Long_Float`:
`Aclida.Conversion` lost its `Long_Long_Float` API (`llr_9_val.27`, CHANGELOG
*Removed*), and every string conversion now rounds the exact value of the
numeral (`Radix_Literals.Parse_Exact`, `llr_9_val.28` and `llr_9_val.29`).
GNATprove's float model covers IEEE binary32 and binary64, which are `Float`
and `Long_Float` on both x86_64 and aarch64, so the conversion proofs are
platform-neutral.

**History.** The earlier conversion path widened a Vaton `Long_Long_Float` value
(80-bit extended on x86_64) to `Float` or `Long_Float`; GNATprove could not
prove the range checks on that path, and the `Long_Long_Float` postconditions of
the generic `Functional.Result` instance were unprovable for the same reason.

---

## KI-045 — Fixed capacities reachable from the command line

**Status:** bounded, by design, until T3-3 (unbounded containers).

Human decision 2026-11-03: the capacities stay bounded and configurable
(`libs/cli/alire.toml`, `[configuration.variables]`); every bounded append is
checked beforehand and an overflow is a clean usage error, never a run-time
error (`llr_8_parse.50`, `llr_8_parse.53`, `llr_8_parse.54`).

| Capacity | Configuration key | Default | Reached by | Overflow |
|----------|-------------------|---------|------------|----------|
| Tokens of one command line | `Max_Tokens` | 1000 | argv size | usage error "too many command-line arguments (limit 1000)" |
| Parse-tree nodes | `Max_Tokens` + 4 | 1004 | argv size | cannot exceed the token bound |
| Collected unknown parameters | fixed (`MAX_UNKNOWN_PARAMETERS`) | 64 | unknown options, surplus operands | usage error "too many unknown parameters (limit 64)" |
| Mirrored option occurrences of the execution context | `Max_Extended_Options` (the former `Max_Options_Context` key is gone) | 64 | repeated options, flags and every field of a delimited value | usage error "too many options and values at '--x' (limit 64)" |
| Fields of a delimited value in `Arity.Split_By_Delimiter` | `Max_Values` (fixed, 256) | 256 | application code calling the public splitter | `Value_List.Truncated` |

The context overflow is reported after the built-in help/version dispatch, so
`--help` wins over it (`llr_8_parse.52`). To be lifted with T3-3: replace these formal containers by unbounded ones. Decision Q8 (2026-11-20, Track 2 remnants study § H): no fixed capacity is kept as the end state; each capacity is to be derived from the input size, so that overflow is impossible by construction. A feasibility study, capacity by capacity, comes first; it also settles the ownership conflict between ADR-0040:132 and the T3-3 section of the Track 3 plan. The ADRs are not rewritten here.

**Follow-up of KI-048 (P7e-15a, 2026-11-26).** The framework's own capacity, `Max_Custom_Args` (70 = `MAX_DECLARATIONS` 64 + `BUILTIN_DECLARATIONS` 6), and the dump feed bound `Ser.Max_Registry_Args` (71) are lifted or derived from the input size with this item. Until then the public `Pre => Has_Declaration_Capacity (Root)` of the six `Add_*` stays the contract, and the silent-drop guards are gone: each built-in claims its slots once per root (the shortcut tree is installed once, `llr_20_shell.22`), so `Custom_Args.Count = User_Count + Built_In_Slots` with `Built_In_Slots <= BUILTIN_DECLARATIONS` (`llr_8_parse.43`, internal contracts of the installers). The dump's version-flag test is gone too: the feed holds at most 70 entries.

## KI-046 — Quadratic splitting of long delimited values on `uxstring`

**Status:** closed 2026-11-20. Fixed by the lots L1–L6 of the KI-046 study
(`workflow/ki-046/study.md`; the closure record is its § 12). The cost is now
linear on the back ends of the time (one text type since ADR-0045; the fix is Aclida code, not the anystrings one); the measured table is below.

**Symptom (before the fix).** A delimited option value with many fields, or one
long argument, took time that grew faster than its length on `uxstring`: 61 s
for 2,000 fields and 93 s for one 131,000-character argument (study § 3.1).
For the many-field case the value was refused in the end, because every field
counts against the 64-occurrence context limit of KI-045, so the cost bought
nothing. A single long argument with no delimiter was accepted (exit 0) after
the same quadratic parse; there the cost was the bug alone. The context limit
is unchanged: more than 64 fields still give the usage error, now after a
linear parse.

**Root cause.** Two causes multiplied:

1. *anystring, `uxstring` back end.* UXS1 reached a code point by walking from
   the start of the string, so `To_Wide_Wide_String` (a loop over `Element` for
   every index) cost O(L²) for L code points. The `standard` back end was linear.
2. *Aclida, repeated whole-value conversions.* `Root_Command` and the parser
   used `Delimited_Field_Count` (per option occurrence), then `Delimited_Field`
   and `Delimited_Field_Span` (per field). Each converted the whole raw value
   to `Wide_Wide_String`: about 262 whole-value conversions for 2,000 fields
   (study § 10.1, G-work).

**Fix (lots L1–L6; key commits, by subject).**

| Lot | Scope | Key commits |
|-----|-------|-------------|
| L1 | anystring on UXS5: code-point storage, linear `Element` and `To_Unicode`; one replacement decoder for ingress; `Code_Point_Length` | `ee53290c` (anystring pin, KI-046 L1) |
| L2 | `Split_Delimited` and `Field_Count_Up_To` replace the three helpers, which are deleted; migration; A1–A4 bbt scenarios | `dd867671`, `3e845122`, `1b811263`, `995bb544` |
| L3 | One conversion seam, `Aclida.CLI.Conversion_Boundary`, with a test-only probe body | `a181d243`, `c16b3b95` |
| L4 | Lexer locations and counts in code points; the count and split go through the seam | `35ebf1de`, `3f50ab0c`, `b17b9cc7` |
| L5 | `Split_By_Char`: one conversion per split; goldens on the five back ends | `baf65875`, `9db9cfeb`, `4477d4f1`, `438cc28e` |
| L6 | Diagnostics convert each argv token once per diagnostic; goldens with multibyte and U+FFFD tokens | `43975f64`, `18bda0d0` |

**Decisions** (study § H, binding):

- `uxstring` stores code points (UXS5, Q2). Its memory cost is accepted and
  measured below (Q14).
- Invalid UTF-8 in argv and environment values becomes U+FFFD on every back end
  (Q11, Q12). Surrogates and values above `10FFFF` also become U+FFFD (Q13);
  `standard` used `?`.
- Code points everywhere a user sees a length, pattern or character-set rule:
  length bounds, `?` in patterns, character sets, `Display_Width`, the
  suggestion threshold (Q15 and the 2026-11-18 rounds). Index loops over ASCII
  and substring checks stay on storage units (§ H).
- A leading U+FEFF is kept on every back end (Q4).
- AC10 (FUNC-PARSE-015): a continuation word that starts below `Max_Values` is
  taken whole. The 257-field case is the specified behaviour (study § 10.4).
- Pre-release: the three helpers are deleted, with no compatibility shim (Q3).

**Measured (L7, 2026-11-20).** The matrix of study § 3.1, on the fixed tree.
One build per back end (`libs/cli/examples/options_demo`, `bin/` copied aside
between builds). No other build or benchmark ran during the measurement. The
host load average was about 5 on 8 logical CPUs before the run. Each cell is the
median of three runs. Output MD5 (stdout and stderr) is one value per case in
both comparisons, but they cover different back ends. Direct mode covers all
three back ends (`standard`, `uxstring`, `wide_wide_string`). Alr mode covers
two (`uxstring`, `standard`), and its MD5 includes the `alr` error echo.

Table A: the § 3.1 method, `alr -n exec -- ./options_demo --include=… -i c`
(two backends, `uxstring` and `standard`),
wall seconds. "Before" is the single run of § 3.1, on the tree before the fix.

| Case | `uxstring` before | `uxstring` after | `standard` before | `standard` after |
|------|------------------:|-----------------:|------------------:|-----------------:|
| fields N = 500 | 2.91 | 0.297 | 0.25 | 0.217 |
| fields N = 1 000 | 12.33 | 0.343 | 0.31 | 0.301 |
| fields N = 2 000 | 61.06 | 0.356 | 0.34 | 0.286 |
| fields N = 4 000 | not in § 3.1 | 0.323 | not in § 3.1 | 0.351 |
| fields N = 20 000 | not in § 3.1 | 0.578 | not in § 3.1 | 0.558 |
| single value 8 000 chars | 0.61 | 0.314 | 0.32 | 0.244 |
| single value 32 000 chars | 5.46 | 0.263 | 0.24 | 0.288 |
| single value 131 000 chars | 93.10 | 0.312 | 0.21 | 0.337 |

Table B: the binary alone (no `alr`), wall seconds and peak RSS. This table
gives the exact exit code. The `wide_wide_string` back end is included as a
reference.

| Case | `uxstring` wall | `standard` wall | `wide_wide_string` wall | Exit | RSS `uxstring` | RSS `standard` | RSS `wide_wide_string` |
|------|----------------:|----------------:|------------------------:|-----:|---------------:|---------------:|-----------------------:|
| baseline `--include=a` | 0.018 | 0.005 | 0.009 | 0 | 13.3 MiB | 14.9 MiB | 15.0 MiB |
| fields N = 500 | 0.033 | 0.007 | 0.018 | 2 | 13.3 MiB | 14.9 MiB | 15.0 MiB |
| fields N = 1 000 | 0.050 | 0.007 | 0.016 | 2 | 13.5 MiB | 14.9 MiB | 15.0 MiB |
| fields N = 2 000 | 0.064 | 0.008 | 0.015 | 2 | 13.5 MiB | 14.9 MiB | 15.0 MiB |
| fields N = 4 000 | 0.035 | 0.009 | 0.020 | 2 | 13.8 MiB | 14.9 MiB | 15.0 MiB |
| fields N = 20 000 | 0.047 | 0.018 | 0.020 | 2 | 18.2 MiB | 14.9 MiB | 15.0 MiB |
| single value 8 000 chars | 0.014 | 0.005 | 0.007 | 0 | 14.9 MiB | 14.9 MiB | 15.0 MiB |
| single value 32 000 chars | 0.017 | 0.006 | 0.007 | 0 | 15.0 MiB | 14.9 MiB | 15.0 MiB |
| single value 131 000 chars | 0.033 | 0.011 | 0.010 | 0 | 20.6 MiB | 15.0 MiB | 15.0 MiB |

- The field cases exit 2 with the usage error `too many options and values at
  '--include' (limit 64)` (KI-045). Under `alr -n exec` the same run shows exit
  1: Alire maps any non-zero child exit to 1, and it also echoes the whole
  argument in an `ERROR: Command […]` line. Both are wrapper effects.
- Scaling: `uxstring` is flat in N and in length, 0.03 to 0.06 s from 500 to
  20,000 fields and 0.01 to 0.03 s from 8,000 to 131,000 characters. `standard`
  is flat too.
- The 262-conversion prediction of study § 7.4 (about 14 ms at N = 2,000) is not
  confirmed as a figure. The gap between `uxstring` and `standard` is 25 to
  55 ms at every N, and the noise is of the same size. The gap is flat in N,
  which is what the fix had to achieve.

**Memory (Q14).** Peak RSS of the binary alone, median of three, read with
`ru_maxrss` from `os.wait4` (`/usr/bin/time` is not installed on the
measurement host):

- 131,000-character single value: `uxstring` 20.6 MiB, `standard` 15.0 MiB,
  `wide_wide_string` 15.0 MiB.
- Increment over each back end's baseline (`--include=a`): `uxstring` +7.3 MiB,
  `standard` +0.1 MiB. The UXS5 code-point array takes 4 bytes per code point,
  so one copy of 131,000 characters is about 0.5 MiB. The measured increment is
  about fourteen such copies. The peak is not decomposed further.
- 20,000 fields: `uxstring` 18.2 MiB (+4.9 MiB over its baseline).
- The `uxstring` baseline is 1.6 MiB below `standard`'s. That is a property of
  the binaries, not of the parse.

The memory cost is accepted (Q14).

**Residuals (accepted, outside the closed issue).**

- `Display_Width` sums cluster widths in `Natural` with no guard. It is recorded
  in anystring `docs/text-model.md` § 10.1, not here.
- The separated form (`--opt V`) converts a word twice: the parser counts it,
  then the bind splits it (study § 10.1). Accepted by the orchestrator decision
  of 2026-11-19. The count is bounded by the word, not by the whole value.
- Suggestions and the i18n strings are outside the seam. They are not on the
  parse path.
- The regression test that KI-046 asked for (a 4,000-field value within a fixed
  wall-clock budget) is replaced by the deterministic gates G-count and G-work
  (study § 7.2, § 10.1). Wall-clock time is not a CI gate: the timing is too
  noisy, and a timeout cannot interrupt a synchronous parse.

## KI-047 — Recording order of failures: saturation ties and nested runs

**Status:** limit 1 open, accepted (human decision 2026-11-14, T3-6c review
round 8). Limit 2 closed by the gate: a nested `Run` is rejected, and that
rejection is a permanent contract (human decision Q1, 2026-11-20, Track 2
remnants study § H). Full `Run` re-entrancy is not planned.

**Context.** Since T3-6c, every failure a run records gets a recording number
from a per-run counter (`Aclida.CLI.Recording`, a private child): binding
errors, hook and provider reports, a pending provider failure or hook
rejection or raise, and help's own diagnostics. On a help or version run,
`Builtin_Request_Exit` (`libs/cli/src/aclida-cli-commands-root_command.adb`)
emits the failures sorted by that number, and the exit code is the code of
the lowest-numbered error (`llr_7_exit_codes.18`, `.19`).

**Limit 1: saturation ties.** The counter saturates at its maximum instead of
raising (AoRTE). Once it has saturated, several failures share the same
number, and the sort breaks the tie by category: binding block, then
reported diagnostics, then the pending failure. The result is deterministic,
but it is not always the true chronological order. Reaching the limit takes
about `Long_Long_Integer'Last` recordings in one run.

**Limit 2: nested runs (closed).** `Recording.Start_Run` resets the recording
state at the start of every run (`aclida-cli-commands-root_command.adb:7136`).
Before that reset, every public `Run` overload checks the nested-run gate
(`aclida-cli-commands-root_command.adb:8761`) and returns `Exit_Internal` for a
`Run` invoked while another one is in progress, so a nested call cannot reset
the outer run's recording state. The rejection is a permanent contract
(ADR-0013; `llr_1_cmd.18`), not a limit to lift at release time. A REPL or an
embedded shell stays outside `Run`.

**Not affected.** The non-help path, which renders the reported list in
recording order at the end of the run, and runs without help or version
requests.

## KI-048 — The coverage ratchet fails on main (stale baseline)

**Status:** closed 2026-11-27. The ratchet is green on main again: `gmake
all-coverage && gmake check-coverage` (all crates, unrestricted) exits 0 at
87.34 % (25880/29633, 231 sources), no file above the baseline, and the
baseline was ratcheted in its own commit (`6d2ea86b`, improvements only: total
non-exempted violations 3619 → 2925; `aclida-cli-commands-root_command.adb`
430 → 207; `aclida-cli-execution_machine.ad[sb]`,
`aclida-cli-command-serialization.adb`, `aclida-cli-hooks.ad[sb]` and
`aclida-cli-prerequisites.adb` at 0). Work: P7c/P7d tests and requirements
(merged `0c674fcf`, `696d601b`), then the P7e design-out and defect lot
(`68f0fbf8..6d2ea86b`, study `workflow/track2-p7e/study.md`, sub-lots P7e-0 to
P7e-15b each reviewed to SHIPS): unreachable code removed by construction
(internal contracts, private types, not-null types; no clamp, no `Assume`, no
Xcov exemption added — the `when others` handlers are reached through public
paths and tested), defects D-a to D-h and D-j to D-m fixed or moved, proof
`cli` 130 → 127 unproved (baseline ratcheted, NEW 0; `common`/`style` 26/26).
**D-n** (an invalid UTF-8 exception message rendered as a double-encoded U+FFFD) is corrected:
one U+FFFD per ill-formed sequence on the five backends, with the byte-exact test
`Test_Help_Section_Raise_Invalid_Utf8_Message`. Carried over, not part of this item: **D-i + D-m** (polarity-driven
involvement in constraint diagnostics and the involvement-list capacity,
`workflow/track2-p7e/d-i-polarity-design.md`, plan lot 1b), the
70-declaration capacity (KI-045), and the remaining reachable debt of
`root_command.adb` (207 non-exempted violations, tests owed toward the 95 %
target).

Historical status: open, accepted as debt before the 1.0.0 release (human
decision 2026-11-15, T3-8 lot L3). Not part of T3-8.

**Symptom.** `gmake all-coverage && gmake check-coverage` exits 2 on main
`c1d4c160`: 15 files have more non-exempted violations than
`tools/coverage_baseline.json`, which was last ratcheted in `e0d508b9`
(2026-10-14, W4 close). The largest gaps: `aclida-cli-commands-root_command.adb`
430 → 472, `aclida-cli-prerequisites-predicates.adb` 0 → 16,
`aclida-cli-middleware_chain-callbacks.adb` 0 → 16,
`aclida-cli-execution_machine.adb` 0 → 12, `aclida-cli-command-serialization.adb`
105 → 115, `aclida-cli-hooks.adb` 13 → 21. The ratchet also notes that
`aclida_cli_config.ads` is measured but not in the expected inventory.

**Cause.** The Track 3 lots merged since 2026-10-14 (callback carriers,
E-pull execution machine, middleware, prerequisites) added code whose tests
do not reach every statement and decision, and the baseline was not updated.

**Rule until fixed.** A lot must not add violations, compared with main, on
the files it touches (T3-8 L3 measured 469 against main's 472 on
`root_command.adb`, equal elsewhere). Do not regenerate the baseline to hide
the gap.

**Fix.** Add the missing tests for the 15 files, then ratchet the baseline in
a separate commit.

---

## KI-049 — `shortcut add` does not reject a token that is a real command

**Found:** 2026-11-28, while writing the shortcuts how-to. **Status:** closed 2027-01-01
(lot 3b). Real commands win at expansion (`9925b6dd`, `llr_20_shell.23`); a collision is
refused by `Root_Command.Add_Shortcut` before any mutation or save (`fb48dbf1`, `7fa1cace`
for the capacity-first order; `llr_20_shell.97`), which the built-in `shortcut add` calls.
The `File_Shortcut_Provider` gets the same check through that operation.

**Symptom.** On the showcase, which registers the built-in `shortcut` sub-commands:

```text
$ showcase_app shortcut add install config get
Shortcut 'install' registered.
```

`install` is a real command of the root. The design says the real command always
wins and that a collision is refused, both at `Register_Shortcut_Provider` and in
`Static_Shortcut_Provider.Add`, because `Add` can run after registration through
`shortcut add` (`docs/tech-specs/command-shortcuts.md` § 3.4 and § 4.2, FUNC-SHELL-011-C).

**Not verified.** Whether the real command still wins at expansion time once such a
shortcut exists (the provider is in memory, so a second process cannot observe it),
and whether the registration-time walk refuses a colliding seed. The how-to makes no
claim about collisions for that reason.

**Suggested direction.** Reproduce with a test that adds a colliding token through the
built-in command and through `Add`; the check needs the command tree, which the static
provider does not hold after registration. Decide where it lives (the built-in
handler, which has the root, or a registered collision callback), then add a
regression test. Check the same for `File_Shortcut_Provider`.

## KI-050 — `shortcut add` reads an option-like expansion word as its own option

**Found:** 2026-11-28. **Status:** closed 2027-01-01 (lot 3b, T3; commits 4c4b5f8f usage diagnostic, 8088b0b9 tests, 81e14d85 help example), by the `--` separator
after the token: `shortcut add ci -- commit --amend -x` stores `commit --amend -x`, without
the `--`. The behaviour is tested (`Test_Builtin_Add_Expansion_After_Separator`,
`Test_Builtin_Add_Separator_Before_Token_Is_Usage_Error`) and documented in the how-to.
Still by design: without `--`, an option-like word after the token is read as an option of
`shortcut add`. An unknown one (`--amend`) fails with an error and adds nothing
(`Test_Builtin_Add_Unknown_Option_Without_Separator_Fails`); a recognised one (`--help`) shows the
help of `shortcut add` and adds nothing (`Test_Builtin_Add_Known_Option_Without_Separator_Shows_Help`). Open: the generated synopsis of `shortcut add --help` still reads
`[ARGUMENTS]...`, not the form with `[--]`, because the synopsis is built from the declared
arguments.

**Symptom before the separator.**

```text
$ showcase_app shortcut add ci install --token t
error: unknown option '--token'
  = note: option '--token' belongs to the command 'install'
```

The expansion `install --token t` could not be given, because `--token` was parsed as
an option of `shortcut add`. The parser already accepted `--` (llr_20_shell.yaml:647); only
the form without the separator failed. Without `--`, a shortcut whose expansion starts with
an option (the main use of one) had to be declared in code through `Shr.Add`.

**Direction to study.** Whether the expansion should be a positional list read after
`--` (`shortcut add ci -- install --token t`), and what that means for the other
reference frameworks, for the completion of `shortcut add`, for the diagnostics of an
expanded line, and for sensitive values in an expansion (redaction is applied to the
printed command line). Survey `existing/frameworks/` first (cobra and clap treat `--`
as the end of options; check how each handles a trailing variadic), then a Codex
second opinion, before choosing.

## KI-051 — Command registries reserve 256 slots and are never released

**Status:** open. K1a and K1b done (2026-11-28): the registry and the inner vectors of
`Command` grow on demand. K0 done (2026-11-29): the design is frozen in ADR-0044 and the
amendments of ADR-0011, ADR-0015, ADR-0042 and ADR-0043. K2 is on main. K3 (limited root, legacy store)
is in merge on `feat/ki-051-k3-limited-root`. Sub-lots K4–K8 are pending.
The ownership spikes `spikes/ki-051-ownership` and `spikes/ki-051-ownership-2` were removed in U7 (lot
`utf8-u7`); they were last present at commit `6aeac540`.

**Symptom.** On `b4546e7c` the `vss` test suite (2945 tests) exhausts the heap
under a 6 GiB address-space limit (`ulimit -v 6000000`) and fails with an OOM
error; the `standard` back end is not affected.

**Cause.** Two effects compound in one process. Each `Command_Registry`
preallocates `Max_Commands` (256) command records, whatever the number of
commands it holds. Registries built by the tests and the root applications are
not released, so the heap grows with every suite run in the process.

**K1a (done).** `Command_Registry.Commands` is a
`SPARK.Containers.Formal.Unbounded_Vectors` instead of a bounded vector of
capacity `Max_Commands`. The public API is unchanged. `Max_Commands` still bounds
the registry through the preconditions of `Append_Command` and `Add_Subcommand`.
The ghost lemmas `Commands_Equal_Reflexive`, `Commands_Equal_Symmetric` and
`Commands_Equal_Transitive` give the equivalence that the unbounded instance
requires; `Commands_Equal` is declared with a contract (`Post`) that states its
definition, and its body is in the body file.

**Measured after K1a** (`hwm`: `ru_maxrss` of the test process):

| Back end | Suite | Peak RSS |
|----------|-------|----------|
| `vss`    | 2945 tests, 0 failed assertions, 0 unexpected errors, exit 0 under `ulimit -v 6000000` | 747 MiB |
| `standard` | 2945 tests, 0 failed assertions, 0 unexpected errors, under the same limit | 324 MiB |

The `vss` value before K1a is not re-measured here: the suite failed at the
limit on `b4546e7c`.

**K1b (done).** The inner vectors of `Command` are unbounded stores private to
`Command`, one commit per vector: `Subcommands` (`10fdc6b2`), `Aliases`
(`27c3cdda`), `Exit_Codes.Entries` (`6c804d9f`), `Options` (`e17395de`),
`Prerequisites` (`2616583d`). The public subtypes `Alias_Vector`,
`Subcommand_Vector`, `Par.Option_Vector`, `Prerequisite_Vector` and the exit-code
vector instance are unchanged, so the API is unchanged. Each bound stays the
precondition of its `Add_*` operation (`Max_Aliases`, `Max_Subcommands`,
`Par.Max_Options`, `Max_Exit_Codes`, `Max_Prerequisites_Per_Command`). Two
index loops of the exit-code table became `for` loops: their index arithmetic
had relied on the capacity bound (`ada-lessons-learned`).

The bundle installation (`Install_Style_Entry`) held a branch that updated an
entry of the same code carrying the bundle flag. That branch never ran:
`Set_Exit_Code_Style` removes every bundle entry first and the codes of a bundle
are distinct. Removing it left the `Append` of the installation unproved, because
nothing bounded the table before a style change. Human decision 2026-11-28:
`Set_Exit_Code_Style` takes the capacity precondition `Can_Set_Exit_Code_Style`
(the explicit entries kept plus the bundle codes no explicit entry declares fit
in `Max_Exit_Codes`; `llr_7_exit_codes.6`), and the lower bound of the
`Max_Exit_Codes` configuration variable is 15, the size of `Style_Sysexits`.
`Remove_Style_Bundle` and `Install_Style_Entry` carry the contracts, and
`Set_Exit_Code_Style` a loop over the bundle with a capacity loop invariant, so
that every `Append` is proved with no justification.

**Measured after K1b.** Peak memory of the suite is read from `VmHWM` of
`/proc/self/status` at the end of the run (test main, K1b). The K1a table above used
`ru_maxrss`, so the two rows are not the same measure. The test main used to print
`VmHWM` and read the run status before the runner task had finished, so the first
K1b figures (11 552 kB `vss`, 8 956 kB `standard`) were taken at the start of the
run and are void; the main now waits for the result (`Status_Box.Get` is an entry).

| Back end | Suite | VmHWM |
|----------|-------|-------|
| `vss`    | 2946 tests, 0 failed assertions, 0 unexpected errors, exit 0 under `ulimit -v 6000000`, no `Storage_Error` | 604 324 kB |
| `standard` | 2946 tests, 0 failed assertions, 0 unexpected errors | 278 252 kB |

Retained cost per root (`spikes/ki-051-k1-measure`: 500 root commands, five
options each, glibc `mallinfo2().uordblks` before and after; no root is
destroyed, so this is the retained cost, not a leak):

| Back end | Measured per root | Threshold | Result |
|----------|-------------------|-----------|--------|
| `vss`    | 37 772 bytes | ≤ 65 536 bytes (64 KiB) | met |
| `standard` | 24 250 bytes | ≤ 32 768 bytes (32 KiB) | met |

Before K1 the study measured 9 128 576 bytes per root under `vss` and
2 828 864 bytes under `standard`. The spike also prints `VmRSS` per root
(38 256 and 24 739 bytes); it does not split the per-root figure by component.

**K0 (done, documents only).** The retained design — a `limited private` root with
`Initialize` / `Destroy`, an argument arena of owning slots, root identities that are never
reused, opaque handles with a public `Owns` precondition, handlers bound with their captured
handles by `Bind` and called in the E-pull form of ADR-0042 — is recorded in
[ADR-0044](adr/0044-root-ownership-argument-arena-opaque-handles.md). The requirements are
approved statements in `requirements/backlog/llr/` (`llr_1_cmd_backlog`,
`llr_4_handler_captured_arg_access_backlog`, `llr_5_validation_callback_arg_ref_backlog`,
`llr_6_execution_context_narrow_backlog`), under the existing umbrellas and the root
lifecycle umbrella, which realizes the CONOPS leaf 1.4 added by human decision 2026-11-29. K3 promoted the
umbrella to `hlr_1_cli_commands.10` (`hlr_1_cli_commands_backlog.1` is retired), and the waiver of leaf 1.4 in
`requirements/trace_waivers.yaml` is removed (human agreement; the human re-signature in
`requirements/signoffs.yaml` is the human's).

**Plan.** The sub-lots K2–K8, with their scope, files, gates, agents and exit criteria, are
in `workflow/ki-051-root-ownership/PLAN.md` (study: `workflow/ki-051-root-ownership/SYNTHESIS.md`):
K2 identities and arena; K3 limited root with a separate legacy store; K4 handles, typed
generics, `Bind` and the run; K4c the pull overload of `Run` (human decision 2026-11-29,
one-file quick start); K5 owned rule trees; K6 tests in 16 batches; K7 examples, guide
and README; K8 removal of the legacy path, after which KI-051 is closed.

**K3 (in merge on `feat/ki-051-k3-limited-root`, sub-lots S1–S3).** `Root_Command` is a `limited private`
type ([ADR-0044](adr/0044-root-ownership-argument-arena-opaque-handles.md) § 1). A declared root is not live and
is reclaimed. `Initialize` makes it live under a new identity and creates its main command. `Destroy` reclaims
it: the command registry, the execution engine, the argument arena and the built-in flags and sub-commands of
the run are released; the objects the caller registered stay valid; the process-wide state that refers to the
root (current root, translation seam, data of the last run) is detached. A root made by `New_Root_Command` is
live at creation and is not reclaimed: the caller frees the object after `Destroy`. A reclaimed root can be
initialized again and never accepts a handle of its previous life. `Root_Command` is not tagged (ADR-0044 § 1; no class-wide view, no extension with new components, and deriving from
it is outside the supported API):
GNATprove supports neither a Default_Initial_Condition that calls primitives of a tagged type nor, on the untagged
type, a Type_Invariant together with that condition. The legacy store and the argument arena are separate
(ADR-0044 § 8) with no contract in K3: no public operation inserts into the arena yet; K4 handles the legacy side,
and K8 removes the legacy store.

Tests: `Aclida_Root_Lifecycle_Tests` (life cycle, leak protocol, built-in arguments) and
`Aclida_Root_Callbacks_Tests` (hooks, handlers and exit codes on a legacy root and on a new root). The callbacks
suite covers hooks and handlers only: a root command has no middleware registration (middleware is registered on
the execution engine, which a root does not expose), so middleware is not exercised on a root in K3.

*Leak protocol* (`Test_Leak_Protocol`). One root is reused for 500 cycles of: `Initialize`, a main command with
two sub-commands (one with the alias `start` and descriptions), a translator, `Generate_Help` (which installs the
translation seam), `Destroy`. No `Run`. Measured on Linux/glibc by `mallinfo2().uordblks` (run of 2027-01-01):
cycle 10 = 533942048 bytes, cycle 500 = 533942048 bytes. The argument arena stays empty in K3: no declaration
enters it before K4.

*Built-in arguments* (`Test_Builtin_Arguments_Freed`). Each life registers a shortcut provider and runs
`--version`, which installs the built-in flags and sub-commands and the captured arguments of `shortcut add` and
`shortcut remove`. Measured: life 50 = 533943680 bytes, life 350 = 533943680 bytes, a difference of 0 bytes.
Tolerance 4096 bytes. With one of the eight objects that `Destroy` frees left unfreed, the test-comment
measurement gives about 900 bytes per life.

*Known facts (not resolved in K3).*
- A `Run` grows the heap by 2 to 8 KB, in steps, over a few hundred calls, then stays flat. The cause is not
  identified. The exact protocol therefore runs without `Run`. Figure from the test comments (throw-away program,
  not re-run in this lot).
- Registering a shortcut provider steps the heap up by 960 bytes in total, reached by cycle 50 (+320, then +640),
  then flat up to cycle 499. Figure from the test comments (not re-run in this lot).
- On a platform without glibc 2.33 or later, both leak tests print `NOT MEASURED` and check nothing. The path
  is not verified on macOS (the shim returns 0 there).
- The leak protocol must be redone in K4 with arguments, bindings and `Run`.

## KI-052 — Units without an explicit `SPARK_Mode` are outside the proof scope

**Status:** open. Plan decided by the human on 2026-12-27 (blind Astra opinion
`62fb5253`): handle the units by families, no global `SPARK_Mode` change.

**Symptom.** On `a5f1b62f`, 79 of the 405 files under `libs/*/src/` declare no
`SPARK_Mode` at unit level: 72 of the 254 files of `libs/cli` (31 specs and 41
package bodies), plus the specs `Aclida` (common), `Aclida.Layout`, the spec and
body of `Aclida.Reflow` and of `Aclida.Style`, and the main procedure of docgen.
No library instantiation is missing a mode. The pre-review MASKING check only
requires an explicit mode on files added by a branch (`tools/pre_review.sh`), so
the existing units are not checked.

**Impact.** A package body without its own mode does not inherit the `On` of its
spec: it is in mode Auto, and GNATprove analyses only the parts it can, or none.
The 66 findings of `tools/proof_baseline/cli.txt` are real, but a baseline lists
findings, not successes: even at 0 it does not show the 1.0.0 criterion
(`libs/cli` proved, `Off` minimal, `docs/plans/2026-11-22-road-to-1.0.0.md`).
Eight `libs/cli` bodies already have an `Off` spec (`Completion.Shells.Builtins`,
`Diagnostics`, `Diagnostics.Rendering`, `I18n.Call_Sites`, `I18n.Parse_Messages`,
`Recording`, `Rule_Witnesses`, `Translator_Failure`), so their body cannot be
`On` while the spec stays `Off`; `Hooks` is a documented callback boundary
(ADR-0042). Related: KI-039, T3-4.

**Families (libs/cli, names without the `Aclida.CLI.` prefix).**

- Spec and body: `Arguments`, `Commands.Root_Command`, `Completion`,
  `Completion.{Engine,Install,Shells}`,
  `Completion.Shells.{Arguments,Bash_Backend,Fish_Backend,Powershell_Backend,Zsh_Backend}`,
  `Env_Diagnostics`, `Errors`, `I18n`, `Ingress_Rejection`, `Shortcuts`,
  `Types.Numeric_Conversions`,
  `Validation.{Concrete_Conditions,Concrete_Effects,Condition_Interface,Descriptions,Effect_Interface,Typed_Constraints,Typed_Relationships,Typed_Rules}`,
  `Aclida.Defaults`.
- Spec only: `Aclida.CLI`, `Commands`, `Types.Constrained`,
  `Validation.Constraints`, `Value_Source`.
- Body only: `Completion.Shells.{Builtins,Registry}`, `Diagnostics`,
  `Diagnostics.Rendering`, `Hooks`, `I18n.{Call_Sites,Parse_Messages}`,
  `Recording`, `Rule_Witnesses`, `Translator_Failure`,
  `Types.Constrained.{Fixed_Point,Floats,Integers,Modular}.Internal`,
  `Validation`.

**Plan.**

1. Tooling lot (before the U5e closing): a ratchet on the set of files without an
   explicit mode, so that no new omission enters and the set only shrinks. Delivered by
   `tools/check_spark_mode_ratchet.sh` (`gmake check-spark-mode BASE=main`, run by
   `gmake pre-review` as check `SPARK-MODE` and by the CI job `text-io-gates`). The list
   is `tools/spark_mode_baseline.txt` (79 units at 21c368d2). Rules: a unit without a
   mode that is not listed fails (NEW); a listed unit that states a mode again on the
   base fails (REINTRODUCED); an entry added to the list for a unit absent on the base
   fails (ADDED); a listed unit that gains a mode, or whose file disappears, is FIXED and
   passes. The reader is `tools/spark_mode.awk`, shared with the MASKING check. Self-test:
   `gmake test-spark-mode-ratchet`.
2. U5e and U6: each lot sets the mode of the files it touches, in separate,
   measured commits (`Root_Command`, `Hooks`, …); a mode change on `Aclida` or
   `Aclida.CLI` is measured for its effect on the children first.
3. Track 3, after U7: validation, completion, then the remaining mixed units.
   `On` by default after review of the spec; operations that cannot be SPARK go
   behind contracts, and `Off` is limited to those boundaries. Estimate 3 to 8
   days of qualification, plus the new findings.

Every baseline increase, every new `Off` boundary and its trust contract, every
MASKING waiver and every coverage exemption is a human decision.

**Closing measure.** No `libs/cli` unit without an explicit mode; a GNATprove
report tied to the commit listing the analysed and excluded operations; no
unproved check; each remaining `Off` boundary justified.
