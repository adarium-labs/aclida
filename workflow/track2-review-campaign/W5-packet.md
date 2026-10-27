# W5 — documentation authoring packet (Track 2)

## GOAL
Bring the user-facing and design documentation in line with the code on `track2/w2-integration`
(`28b7624`). Every API name, signature, example and behaviour you document must exist in the code
at that commit. This is an AUTHORING task. You change docs and Ada comments only: no executable
Ada code, no tests, no requirements YAML.

## WORKSPACE
Your worktree: branch `track2/w5-docs` off `28b7624`. Sibling checkouts (anystring, functional,
radix_literals, termicap, umwi, vss_text) are symlinked next to the worktree. Toolchain: Alire
only (`alr build` / `alr exec`; never invoke the GNAT project builder directly). Never touch
anything outside the repository (no toolchain, no `~/.config`, no Alire cache edits). Do not
merge anything. Do not push.
Code access: use the Serena MCP tools for Ada sources (`activate_project` on your worktree first,
then `initial_instructions`, `get_symbols_overview`, `find_symbol`, `find_referencing_symbols`).
Use plain file tools for markdown, builds and git.
Style: `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md` (comments
included). Strings in examples: `String_Type` from anystrings, per the project rules
(`CLAUDE.md`).

## SCOPE (do all of it, in this order)

### 1. Guide rewrite from code reality — `docs/guide/`
The guide documents a fluent API that does not exist (e.g. `Create ("hello").Description (...)
.Add_Argument (Named ("name")...)`, `Ctx.Get_Argument ("name")`, `App.Execute`). Rewrite it from
the real API:
- `tutorials/01-getting-started.md`: derive it from `libs/cli/examples/hello_world` (and
  `positional_args_demo`, `options_demo`, `flags_demo`). The tutorial program MUST be a real,
  complete program that compiles and runs. Put it in the guide verbatim. Steps: `alr init`,
  `alr with` (state the real crate name from `libs/cli/alire.toml`; if the crate is not
  published, say so and show the path pin), declare a root command, arguments, a handler using
  captured `Argument_Access` / `Flag_Access` handles (ADR-0015, no name / index lookup), `Run`,
  exit status, and the generated `--help`.
- `reference/api-command.md`: the real public surface of the root command / command / execution
  context (signatures from the `.ads`), the HELP HANDLE API (owning `Help_Document` handle, pull
  facade, `Renderer_Func` returning `Terminal_Buffer`, `Render_Section`, `Example_Count` /
  `Example_At`; ADR-0036, `docs/tech-specs/help-extension-contract-v2.md`), the EXIT CODES
  (declaration, `Add_Exit_Code` + its reserved-code Pre and the non-failing overload with
  `Exit_Code_Declaration_Status`, styles plain / sysexits, the reserved set 2/3/4 and 64/78,
  hook rejection class; `docs/tech-specs/exit-code-declaration.md`, llr_7_exit_codes), and the
  I18N SEAM (ADR-0027, `docs/tech-specs/i18n.md`). Add a reference page per area if one page gets
  too long, and link the new pages from `reference/README.md` and `docs/guide/README.md`.
  Remove "(planned)" links you fill, and keep the ones you do not fill.
- `how-to/validate-input.md`: the real validation API, i.e. relationships / conditions, the
  validator chain, `Validation_Result` (A34), collect-by-default with `Fatal` / `As_Fatal`
  short-circuit (ADR-0030, llr_9_val.16/.17), and the generic message for sensitive sources.
  Derive the examples from `libs/cli/examples/validation_app` and `relationships_demo`.
- The other how-tos (`shell-completions.md`, `man-pages.md`, `markdown-docs.md`) and
  `explanation/design-philosophy.md`: check every API mention against the code and fix the drift.
  Shell completions must reflect A39 (application-registered backends, ADR-0038, example
  `custom_shell`).
- "Contract v2 categories": document the help categories as implemented (option / env reserved
  categories, `Set/Get_Option_Env_Category_Display_Priority`, `Set/Is_..._Pinned_First`,
  `Set/Is_..._Hidden`; `docs/tech-specs/category-descriptions.md`, ENV-FIX A54).
- `docs/contributing/diagnostic-messages.md`: check it against the code (sensitive redaction in
  excerpts with spans kept, KI-041 limits) and fix the drift. Consider moving it under
  `docs/guide/how-to/` if that fits Diátaxis; if you move it, update every link.

### 2. Stale package headers (W1 N7) + W1 N3
Fix stale header comments in `libs/*/src/*.ads` / `.adb`: the parser described as "future", the
retired `Aclida.Strings`, old SPARK status claims, references to deleted units (legacy help
surface, `Help_Template`, `With_Help_Hint`, `Aclida.Defaults.Config`, `Format_Argument`,
`Format_Option_Or_Flag`, `Get_Option (Ctx, Name)`). Comments only. Builds must stay
zero-message under `-gnatwe`.
W1 N3: container equality comments that claim "all fields" while `=` ignores fields. Make each
comment state exactly which fields are compared. Do not change the code.

### 3. Merge the two terminal-layout tech-specs
`docs/tech-specs/terminal-layout.md` (Rev 2, 949 lines) and `v3-terminal-layout.md` (Rev 3,
145 lines) describe the same crate (`libs/layout`). Produce ONE `docs/tech-specs/terminal-layout.md`
that describes what `libs/layout/src` actually implements (check with Serena). Keep the design
history as a short revision table. Content that describes nothing implemented goes in a
clearly marked "Not implemented / future" section. Delete `v3-terminal-layout.md` and fix every
reference to it (grep the repo, excluding `existing/`).

### 4. Remaining doc drift (W2-RL-006 class)
grep `docs/` (excluding `docs/requirements/` legacy StrictDoc and `docs/plans/`), `README.md`,
`libs/*/README*`, and `libs/cli/examples/README.md` for present-tense instructions on deleted or
renamed APIs (the list in §2, plus anything you find). Fix `docs/tech-specs/*.md`,
`docs/features.md` and `docs/architecture/*.md`. Historical sections (revision history,
"superseded by ADR-…") may keep old names if they are clearly marked as past.

## GATE (all required; report each with its exit status)
1. Every Ada snippet in `docs/guide/` that claims to be a complete program compiles. Put each
   in a scratch crate under `/tmp/w5-snippets/<name>` that pins the worktree's `libs/cli` by path
   (`alr with --use`), `alr build` exit 0, run it, and paste the output into the guide where the
   guide shows output. List the snippets and results in the report. Fragments (not full
   programs) must be marked as fragments, and each must name the example file it comes from.
2. `cd libs/cli && alr build` exit 0 and zero messages (only comments changed); the same for
   every other lib whose sources you touched.
3. `./tools/format_code.sh` → no drift on the files you touched.
4. `gmake validate-reqs` and `gmake trace-check` unchanged (0 errors; the only warning W-RS3
   llr_1_cmd.17).
5. Link check: every relative markdown link in `docs/guide/`, `docs/tech-specs/terminal-layout.md`
   and any file you edited resolves (write a small check in /tmp; lean-ctx blocks inline
   interpreters in project paths).
6. `git diff --stat` shows only `*.md`, `*.ads` / `*.adb` comment lines, and nothing under
   `requirements/`, `config/`, `existing/` or tests.

## OUTPUT
- Commits on `track2/w5-docs`: Conventional Commits `docs(...)`. NO Co-Authored-By trailer.
  Group them per scope item 1-4.
- Report `workflow/track2-review-campaign/W5-report.md` on YOUR branch: per scope item what
  changed, every API claim you could NOT verify (left out, with the reason), the gate table, and
  doc questions for the human (do not guess on design intent: ask).
- Stop rules: if the real API makes a tutorial step impossible or misleading (e.g. no published
  crate, an awkward required pattern), document the real state honestly and list it under
  "questions". Never invent API. Never change code to make the docs nicer.
