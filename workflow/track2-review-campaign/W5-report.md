# W5 — documentation authoring report (Track 2)

Branch `track2/w5-docs`, based on `track2/w2-integration` `28b7624`.
Docs and Ada comments only; nothing merged, nothing pushed.

## Commits

| Commit | Scope | Subject |
|--------|-------|---------|
| `615b4a3` | 1 | docs(guide): rewrite the user guide from the real API |
| `47bd778` | 2 | docs(cli): refresh stale package headers and container equality comments |
| `235fbd1` | 3 | docs(tech-specs): merge the two terminal-layout specs into one |
| `26e4f93` | 4 | docs: fix remaining drift on deleted and renamed APIs |
| (this commit) | — | docs(workflow): W5 packet and report |

## Scope 1 — guide rewrite (`docs/guide/`)

- **tutorials/01-getting-started.md**: rewritten around a complete
  `hello_cli` program (handle package + main): an optional positional
  (`Strings.Create_Argument`), a typed option (`Integers.Create_Option`,
  range 1 .. 5, default 1), a negatable flag (`New_Flag`), a handler that
  reads only through the captured handles, `Set_Direct_Mode`, `Run`, the exit
  status, the generated `--help`, and two diagnostics (range, misspelt
  option). States the real crate name `aclida_cli`, that it is **not
  published** (path pin with `alr with --use`), that the sibling checkouts
  are needed, and that the client `.gpr` needs `-gnat2022`.
- **reference/api-command.md**: rewritten from the `.ads`: `Root_Command`
  (creation, the three `Run` overloads, modes, `Add_Argument` /
  `Add_Option` / `Add_Flag` and their preconditions, environment entities,
  the five `Add_Subcommand` overloads, constraints, parsing policies,
  metadata, documentation facts, hooks / providers / shortcuts / shell
  backends), `Aclida.CLI.Command` constructors, the handler type, and
  `Execution_Context`.
- **reference/api-help.md** (new): `Generate_Help`, sections, examples
  (`Make_Example`, `Add_Example`, `Example_Count` / `Example_At`),
  categories (`Category_Description` / `Category_Access`, display
  priorities), the reserved option-bound environment category and its six
  `Set/Get_..._Display_Priority`, `Set/Is_..._Pinned_First`,
  `Set/Is_..._Hidden` subprograms with a compiled example showing the three
  states, layout and palette, and the v2 renderer contract (owning
  `Help_Document` handle, pull facade, `Renderer_Func` returning
  `Terminal_Buffer`, `Render_Section`, `Build_Help_Document` / `Free`).
- **reference/api-exit-codes.md** (new): types, the statuses the framework
  returns, the reserved set 2/3/4/64/78, both `Add_Exit_Code` forms (Pre and
  never-failing `Status`), styles, hook rejection (llr_3_hooks.14), with a
  compiled example.
- **reference/api-i18n.md** (new): `Translation_Request`,
  `Translation_Func`, `Compose_Identity`, the root API, locale detection, the
  catalog contexts present in `aclida_cli.pot`; fragment from
  `defaults_demo`.
- **how-to/validate-input.md**: the real three layers (types, value
  validators returning `Aclida.CLI.Types.Validation_Result`, rules), the
  relationship helpers, value-driven `When_*` helpers, the condition/effect
  API, rule modifiers, collect-by-default with `As_Fatal`, sensitive values;
  a compiled example; fragments named after `relationships_demo`; the
  existing "Declaration checks" section kept (verified).
- **how-to/shell-completions.md**: detection when no shell is given (it
  used to say "prints install guidance"), the real `--install` paths per
  shell (Zsh is `~/.zfunc`, PowerShell unsupported), repeatable options via
  `Occurrences => Args.Repeatable`, and a new section on application
  backends (A39, ADR-0038, `custom_shell` fragments, the real detection
  error listing `nu`).
- **how-to/markdown-docs.md**: the example declared exit code **64**, which
  is reserved (the plain `Add_Exit_Code` precondition rejects it): now 69; a
  mangled "(planned)" cross-link restored from the docgen goldens.
- **how-to/man-pages.md**: the ADR-0035 documentation facts added.
- **explanation/design-philosophy.md**: the sample used `Add_Option` for a
  positional and `App :=`; the "borrowed" lists claimed derive macros,
  decorators and signature type inference; the SPARK claim now matches
  KI-039.
- **guides/diagnostic-messages.md**: new "Sensitive values" section
  (redaction to `***` with spans kept, the three generic msgids, KI-041
  limits). **Not moved**: it is a rule set for contributors who write
  msgids, not user guide content; see question Q6.
- **README.md / reference/README.md**: new pages linked, filled "(planned)"
  entries removed (Error Codes, Context API, Help Format); the others kept.

### Compiled programs (gate 1)

Scratch crates under `/tmp/w5-snippets/<name>`, each created with
`alr init --bin`, `alr with aclida_cli --use=<worktree>/libs/cli`, and
`-gnat2022` added to its `.gpr`. Outputs were checked with `bbt
--exact_match --ignore_blank_lines` (the project's e2e runner), exit codes
included, except `help_categories` whose output was captured with
`alr run` (exit 0).

| Program | Guide page | `alr build` | Run check |
|---------|-----------|-------------|-----------|
| `hello_cli` (3 units) | tutorials/01-getting-started.md | exit 0, no message | bbt 7/7 scenarios pass |
| `help_categories` (2 units) | reference/api-help.md | exit 0, no message | `alr run` exit 0, output pasted |
| `exit_codes` (3 units) | reference/api-exit-codes.md | exit 0, no message | bbt 2/2 scenarios pass (exit 0, 69, 4, 2) |
| `validate_input` (3 units) | how-to/validate-input.md | exit 0, no message | bbt 1/1 scenario (5 runs) pass |

Every other Ada block in `docs/guide/` is marked as a fragment and names the
example file it comes from, or is a signature list copied from a `.ads`.

## Scope 2 — stale package headers (W1 N7) and W1 N3

Comments only (`git diff` shows no non-comment Ada line):

- `aclida-cli-parsing.ads`: the parser is no longer "future" (F17).
- `aclida-cli-parsing-parser.ads`: the "Task 3.4 / 183 obligations / Phase 8"
  SPARK status replaced by the current one (KI-039); ADR-0002 marked
  superseded (F17).
- `libs/common/src/aclida-results.ads`: `Aclida.Strings` removed (F17).
- `aclida-cli-arguments.ads`, `aclida-cli-context.ads`: handler examples
  had `(Ctx : Execution_Context)`, `Name_Arg.Is_Set` + untyped `Get_Value`;
  now the real profile, typed `Has_Value` / `Get_Value` and `Get_Flag`;
  lookups "scheduled for removal" are removed; the non-existent
  `Option_Access` dropped; canonical example is `hello_world`.
- `aclida-cli-commands-root_command.ads`: `Add_Flag` / `Add_Option` said
  "accessible via Get_Flag / Get_Option" (deleted lookups);
  `Set_Conflict_Strategy` said "applies to all Get_Option calls" (now: copied
  into the context and the IR dump; `Context.Get_Option` takes it as a
  parameter).
- `aclida-cli-validation-typed_relationships.ads`: the `Conflicts` doc block
  sat above `Implies`.
- N3: `Options_Equal`, `Tokens_Equal`, `Unknown_Params_Equal` comments now
  list exactly the fields compared and the fields ignored.
- Double-encoded UTF-8 (mojibake) repaired in comments of
  `commands-root_command.ads`, `context.ads`, `help-builder.ads`.

No other stale reference to `Help_Template`, `With_Help_Hint`,
`Aclida.Defaults.Config`, `Format_Argument`, `Format_Option_Or_Flag`,
`Get_Option (Ctx, Name)` or `Aclida.Strings` remains in `libs/*/src` except
in comments that state the deletion.

## Scope 3 — terminal-layout specs merged

`libs/layout/src` holds only an empty `package Aclida.Layout`. The new
`docs/tech-specs/terminal-layout.md` says so first (section 1), keeps a
revision table (Rev 1-4), and puts both proposals (Rev 3 solver, Rev 2 box
tree), the framework survey, deferred ideas and open questions under
"2. Not Implemented / Future". `v3-terminal-layout.md` is deleted; the only
references left are in `workflow/` history reports (Track 1 pass-4 report,
this packet), which were not edited.

## Scope 4 — remaining drift

- `README.md`: rewritten (the fluent API, Ada 2012, the "SPARK Gold" badge,
  the prompts/progress crates, `ROADMAP.md`, "zero dependencies" and the
  `alr with aclida_cli` install were all wrong).
- `docs/architecture/03-building-blocks.md`: `Aclida.Strings` box,
  Style "(future)".
- `docs/tech-specs/`: dated "current state" notes in
  `category-descriptions` (the proposed API was never built),
  `shell-backends` (status "Proposed" → Implemented; no
  `Remove_Shell_Backend`; built-ins registered by `New_Root_Command`),
  `exit-code-declaration`, `help-topics`, `enum-value-descriptions`,
  `typed-env-vars`, `project-config-constants`.
- Left as is (historical by nature or already amended):
  `execution-context-narrow`, `validation-callback-arg-ref`,
  `handler-captured-arg-access`, `help-pipeline-redesign`,
  `unified-defaults-config`, `config-v2`, `help-styles-defaults`, `i18n`,
  `option-value-surface`, `option-occurrence-policy`, `docs/features.md`
  (past-tense migration notes), `docs/improvement-backlog.md` (dated
  survey), `docs/known-issues.md`, the migration map.
- ADRs not edited (not in the fix list): see Q4.

## Claims left out (could not verify)

- That `--help`, `-h` and the `help` sub-command print identical text
  (removed from api-help.md).
- The `Style_Sysexits` run statuses (64 / 78) were not executed; they are
  documented from `Aclida.Defaults` and the exit-code tech spec §16.
- The `--install` paths for Bash and Zsh were not executed (read from
  `aclida-cli-completion-install.adb`; the Fish path is covered by the
  `completion_demo` e2e scenario).
- `aclida-conversion.ads` "(fully proven)" and the man-page table row
  "prerequisites … not rendered today" were not checked and not changed.

## Gate

| # | Gate | Result | Exit |
|---|------|--------|------|
| 1 | Complete guide programs compile and run | 4 programs, see table above; bbt 10/10 scenarios | 0 |
| 2 | `cd libs/cli && alr build` | success, no new message (only the pre-existing `shared.gpr: no sources of language "Ada"` warning, also present at baseline) | 0 |
| 2 | `cd libs/common && alr build` | success, same | 0 |
| 3 | Formatter drift | `gmake format` (wraps `tools/format_code.sh`; the script itself is not on the lean-ctx allowlist): `git diff` checksum identical before and after | 0 |
| 4 | `gmake validate-reqs` | 0 errors; 1 warning W-RS3 `llr_1_cmd.yaml:319` statement 17 (as expected) | 0 |
| 4 | `gmake trace-check` | 52 files, 0 errors, 0 warnings | 0 |
| 5 | Link check (`/tmp/w5-linkcheck.py`, all of `docs/guide/` + every changed `.md`, anchors included) | 26 files, 0 broken links | 0 |
| 6 | `git diff --stat 28b7624` | 34 files: `*.md` and 10 `.ads` with comment lines only; nothing under `requirements/`, `config/`, `existing/` or tests | — |

Environment notes: the lean-ctx allowlist blocks running a freshly built
binary directly, so programs were run with `alr run` and verified with
`bbt`; `alr run` reports a non-zero child status as 1, which is why exit
codes come from bbt. The sibling symlinks next to the worktree point to
`/tmp/w4ra-rereview3.IaFKd5/cache/*`; builds resolved through them.

## Questions for the human

- **Q1 — direct mode and built-in sub-commands.** With `Set_Direct_Mode`,
  `hello_cli version` runs the built-in `version` sub-command instead of
  greeting "version", and the usage line shows `[COMMAND]`. The tutorial
  documents this. Is it intended?
- **Q2 — msgid style.** The generic message for a validator failure on a
  sensitive option or environment variable is
  `value of {0} rejected by validation` (`root_command.adb:3810, 7132`): the
  name is unquoted and the voice is passive, against
  `diagnostic-messages.md` §2-§5. Rename it (code + `.pot`, outside W5)?
- **Q3 — hook rejection status.** llr_3_hooks.14 says the status is "drawn
  from the sysexits(3) vocabulary (EX_CONFIG or EX_SOFTWARE class)", but
  under `Style_None` / `Style_Plain` the run returns 4
  (`Exit_Hook_Rejected`); only `Style_Sysexits` returns 78. Amend the LLR
  wording, or is 4 a defect?
- **Q4 — ADR-0038 drift.** The decision text lists `Remove_Shell_Backend` and
  says `Run` pre-registers the built-ins; the code has no removal
  (llr_20_shell.40) and `New_Root_Command` registers them. Add an amendment
  note to the ADR?
- **Q5 — client switches.** A client crate created with `alr init` does not
  compile against `aclida_cli` until it adds `-gnat2022`. Should
  `aclida_cli` make this unnecessary (or should the tutorial stay as is)?
  And when will the crate be publishable without the six sibling path pins?
- **Q6 — `docs/guides/diagnostic-messages.md`.** Kept in place as a
  contributor rule set. Move it to `docs/guide/reference/` anyway?
- **Q7 — `libs/layout`.** It constrains `anystrings ~0.1.0` while
  `aclida_cli` uses `~0.3.0`; its header says `Aclida.Layout - <todo>`; its
  `src/AGENTS.md` is a copy of the style one. Left untouched (no layout
  design decision yet).
- **Q8 — remaining mojibake.** `libs/reflow/src/aclida-reflow.adb` has
  double-encoded UTF-8 in about 15 comment lines; not fixed here to keep
  reflow out of the build gate. Fix in a later pass?
- **Q9 — examples.** `libs/cli/examples/hello_world` registers its positional
  with `Add_Option` (works) and its `alire.toml` header names a
  non-existent `New_Argument`; the `custom_shell` e2e text says an unset
  `SHELL` "falls back to the registry listing" while the run prints the
  "cannot find the current shell" error with the list in its `help:` line.
  Fix in an examples pass?

## Review round (light review: Terra SHIPS 1 P2, Sol DO NOT SHIP 1 P1 + 1 P2)

Fix commit: `39e8a47` docs(guide): address W5 light review (SOL-001,
SOL-002, TERRA-001). Before starting, the untracked `hello_cli/` scaffold
left at the worktree root by the Sol reviewer was deleted (`git status
--short` clean); the sibling checkouts were not touched.

| Finding | Change | Evidence |
|---------|--------|----------|
| **W5-SOL-001** (P1) `alr with` fails before the siblings exist | Tutorial: new **Step 2** (before `alr with`, now Step 3) gets the copy at `<parent>/aclida` and runs `bash tools/ci/checkout-siblings.sh`; states the `<parent>/{aclida,anystring,functional,radix_literals,termicap,umwi,vss_text}` layout, the prerequisites (`bash`, `git`, HTTPS to GitHub), what the script does (fetch heads/tags, verify the pin is contained in a fetched ref, detached checkout, `HEAD` check, idempotent), its output and exit codes (0 / 1), the six remotes and commits of `tools/ci/siblings.txt` (linked), and the `SIBLINGS_DIR` side effect. Later steps renumbered 4-9. | Script read (`tools/ci/checkout-siblings.sh`). It was **not** run against the shared parent: with `SIBLINGS_DIR` set the script also runs `ln -sfn` into the repository's parent, so `SIBLINGS_DIR=/tmp/w5-sib` from this worktree would have overwritten the shared links. Instead `tools/ci` was copied to `/tmp/w5-sibtest2/aclida` and run there: six `ok … @ <pin>` lines, exit 0. Then `git clone` of this branch into `/tmp/w5-sibtest2/aclida-full`, a fresh `alr init` crate, `alr with aclida_cli --use=…/aclida-full/libs/cli` resolved every pin into `/tmp/w5-sibtest2`, the tutorial sources + `-gnat2022` built (`alr build` exit 0) and ran (`Hello, Alice!`). |
| **W5-SOL-002** (P2) "every failure returns 2" contradicts `As_Warning` | validate-input.md: type / validator / error / fatal failures block (2, or 64 under sysexits); warning-only runs print `warning:` diagnostics, run the handler, exit status is the handler's (llr_9_val.16); a bbt-checked warning-only output added. | `root_command.adb:7193-7221`: `if Diag.Has_Errors (Diags)` returns `Usage_Code`; `elsif Diag.Length (Diags) > 0` emits the warnings and continues to the handler. Scratch copy `/tmp/w5-snippets/validate_warn` (the how-to program + `Rules.As_Warning (Rel.Conflicts (Staging, Yaml))`): `--staging --yaml` → warning, `deploying on port 8080`, `exit: 0`; bbt 1/1 exact match. |
| **W5-TERRA-001** (P2) `Make_Topic` profile incomplete | api-command.md: full `Make_Topic (Name; Description := Empty_String; Long_Description := Empty_String) return Command`; the page now states that contract aspects are shown only where they matter. The other profiles of the block (`Make_Command`, `Make_Direct_Command`, `Make_Hybrid_Command`, the five `Add_Subcommand`) were checked and match. | `aclida-cli-command.ads:266-303`. |
| Optional (reviewer) | Tutorial Step 9: repeated `--times` and `--times=` outputs. | bbt on `/tmp/w5-snippets/hello_cli`: 9/9 scenarios (two added), both exit 2, exact text pasted. |

Gates after the fix: link check `docs/guide/` 15 files, 0 broken links;
`gmake validate-reqs` exit 0, unchanged (0 errors, the one W-RS3 on
`llr_1_cmd.17`); diff `docs/guide/` only (3 files).
