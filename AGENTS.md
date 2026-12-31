# PROJECT KNOWLEDGE BASE

**Generated:** 2026-09-23 (commit 3205020)
**Facts refreshed:** 2026-10-07 (Track 1 pass-4; current state in `STATUS.md`)

## OVERVIEW
Aclida — Modern CLI framework for Ada 2022/SPARK. Mono-repo with multi-crate Alire workspace. Inspired by clap-rs, cobra, click.

**Global rules:** the user-level `AGENTS.md` (dotfiles `agents/AGENTS.md`) and the `orchestration-discipline`
skill apply here. This file only gives their project parameters and adds project rules; it **wins on conflict**.
Machine-specific mappings (model per role, Paseo profiles, lean-ctx) live in `~/.agents/local.md`.

## PROJECT STATUS
**Public pre-release, in active development: the repository is public for feedback, but there are no published
versions, no tags and no compatibility promise.**
The global pre-release rule applies (breaking changes free, no shims, no `!` / `BREAKING CHANGE:`, ADRs kept):
delete dead code, rename freely, change field types, restructure packages.
Every commit is signed off with `git commit -s` (DCO, see CONTRIBUTING.md). Agents included: never commit without
the `Signed-off-by` trailer.

## GLOBAL RULES — PROJECT PARAMETERS
- **Oracles ("done")**: per task, the oracle column of `engine/workflow/README.md`; otherwise `gmake build`,
  `gmake test`, `gmake e2e`, `gmake trace-check` (+ `gmake prove-diff`, `gmake check-coverage` when relevant).
  Validation tiers: `CLAUDE.md` § Toolchain.
- **Baselines (ratchets)**: `tools/proof_baseline/<crate>.txt` (`gmake prove-diff`, update via
  `gmake prove-baseline-update`), `tools/coverage_baseline.json` (`gmake coverage-baseline-update`, improvements
  only). Updates in a dedicated commit, at lot closure.
- **References** (survey before proposing an API/behaviour): `existing/frameworks/` (clap, click, cobra, cliffy,
  commander.js, oclif, optparse-applicative, picocli) and `existing/frameworks-analysis/`.
- **Project memory**: lessons `.opencode/ada-lessons-learned.md`; ADRs `docs/adr/`; run state
  `workflow/<feature>/`; current state `STATUS.md`; plan `docs/plans/`.
- **Human-only, in addition to the global list**: `gmake signoff` and `requirements/signoffs.yaml`; extending
  `requirements/conops.md`; changes to the sibling libs (termicap, radix_literals, umwi, functional) and their pins;
  `gh workflow run` (Actions quota). Never edit `config/*_config.*` nor `existing/frameworks/`.
- **Exceptions to the global rules**: Xcov exemptions are allowed only at `SPARK_Mode Off` boundaries, per block,
  human-decided; `pragma Assume` / `Annotate (GNATprove, …)` stays forbidden (ADR-0003).

## AI AGENTS AND CONTRIBUTIONS

Full policy: [AI_POLICY.md](AI_POLICY.md). For agents:
- Never add an AI trailer to a commit: no `Assisted-by`, `Generated-by`, `Co-authored-by` or `Co-Authored-By`.
- Never open an issue or a pull request on your own initiative. A human opens it, and the human declares the AI use
  in the pull request description (AI use section of the template).
- Commit with `git commit -s` (DCO, see CONTRIBUTING.md). The sign-off names the human author of the
  change, never a tool.

## STRUCTURE
```
aclida/
├── libs/
│   ├── cli/              # Core CLI library (253 src files — 137 .ads; 3476 AUnit tests, 301 test source files)
│   │   ├── src/          # All .ads/.adb — flat, dash-encoded package names
│   │   ├── tests/        # AUnit test suites (single binary: bin/aclida_cli_tests)
│   │   ├── scripts/      # run_coverage.sh, …
│   │   └── examples/     # 25 example apps, each with own .gpr + alire.toml (+ aggregate aclida_cli_examples.gpr)
│   ├── common/           # Shared utilities (Results, Containers, Strings)
│   ├── style/            # aclida_style — style-first terminal foundation (208 tests)
│   ├── reflow/           # aclida_reflow — text measurement/reflow (111 tests)
│   ├── layout/           # aclida_layout — composition primitives, tables (skeleton; TERMINAL-LAYOUT pending)
│   ├── aclida_terminal/  # Aclida.Terminal output abstraction (ADR-0019; 56 tests)
│   └── docgen/           # aclida-doc — external man-page/Markdown tool reading the Command IR dump (ADR-0024/0025; 316 tests)
├── meta/aclida/          # Meta-package alire.toml (combines all libs)
├── requirements/         # EARS YAML requirements: conops.md → hlr/ → llr/, backlog/ (688 statements)
├── docs/
│   ├── adr/              # 44 Architecture Decision Records (MADR)
│   ├── architecture/     # arc42 technical architecture
│   ├── requirements/     # Legacy StrictDoc .sdoc — lineage only (docs/requirements-migration-map.md)
│   ├── tech-specs/       # Per-feature technical specifications
│   └── guide/            # User documentation (Diataxis)
├── existing/             # Local analysis area — NOT under git (see .gitignore)
│   ├── frameworks/       # Reference CLI libs: clap, click, cobra, clip/cliffy, commander.js, oclif, optparse-applicative, picocli + analysis docs
│   ├── frameworks-analysis/ # Feature catalog, planning docs, and the canonical roadmap.json
│   └── spec-cli/         # OpenCLI pivot proposal: pivot yaml, schema-delta.md, and the rendering workbench (Deno) — own git repo
├── .opencode/            # Workflow assets: /dev command, agents, skills, ada-lessons-learned.md
└── tools/                # format_code.sh, generate_spec_doc.sh, generate_trace_matrix.sh, roadmap.ts
```

## WHERE TO LOOK
| Task | Location | Notes |
|------|----------|-------|
| Add CLI feature | `libs/cli/src/aclida-cli-*.ads` | Spec first, body second |
| Add shared utility | `libs/common/src/aclida-*.ads` | Used by all libs |
| Write tests | `libs/cli/tests/src/` | AUnit, 3476 in `libs/cli`, single binary |
| Add example app | `libs/cli/examples/` | Copy hello_world scaffold |
| Hooks (lifecycle seams) | `libs/cli/src/aclida-cli-hooks.ads` | 10 named points; example: `examples/hook_points/`, `showcase_app` |
| Design decision | `docs/adr/` | MADR format, 44 existing |
| Requirement | `requirements/` | EARS YAML, CONOPS → HLR → LLR; rules in `requirements/README.md` |
| Build config | `libs/cli/aclida_cli.gpr` | GPRbuild project file |
| Package manifest | `libs/cli/alire.toml` | Alire crate config |
| Roadmap state | `existing/frameworks-analysis/roadmap.json` | Canonical machine-readable roadmap (outside git by policy; snapshot in `existing/spec-cli/snapshots/`) |
| Roadmap tooling | `tools/roadmap.ts` | Canonical non-interactive interface for roadmap queries and updates |
| Dev workflow | `engine/workflow/README.md` | Task chain hlr → llr → architecture → plan → ads → test-generation → example → implementation → [prove] → [coverage] → validate → review, driven by `/dev`; run state in `workflow/<feature>/` |
| Pivot & docs pipeline | `existing/spec-cli/workbench/` | OpenCLI superset validation, man/mdoc/help/markdown/completions/.pot renderers (Deno) |
| Reference impl | `existing/frameworks/{clap,cobra,click,picocli,optparse-applicative,…}` | Compare patterns |
| Coding standards | `existing/CODING_STYLE.md` + `.opencode/ada-style-guide.md` | Ada naming/doc rules |

## CONVENTIONS

### Ada-Specific
- **Ada 2022** mode (`-gnat2022` compiler switch)
- **Line width**: 120 chars (`-gnatyM120`)
- **File naming**: Flat src/, dash-encoded (`aclida-cli-parsing-lexer.adb`)
- **Package hierarchy**: `Aclida` → `Aclida.CLI` → `Aclida.CLI.Parsing.Lexer`
- **Naming**: See `existing/CODING_STYLE.md` — Pascal_Case, UPPER_CONSTANTS, `E_` exceptions, `Is_`/`Has_` predicates
- **Symbolic traceback**: Binder flag `-Es`
- **SPARK**: verification ladder (ADR-0003) — AoRTE (Silver) blanket target on `libs/cli`, Gold on designated core units (lexer first); proof runs per crate (`tools/prove.sh`); `libs/cli` does not pass GNATprove yet (KI-039)
- **Handler API**: captured `Argument_Access`/`Flag_Access` handles only — no name/index lookup (ADR-0015, EXECUTION-CONTEXT-NARROW)

### Project
- **Error handling**: Result pattern (`Aclida.Results`), not exceptions
- **String representation**: one UTF-8 type, `Aclida.UTF_8.UTF_8_String`, no generic string abstraction (ADR-0045; ADR-0006 superseded)
- **Type system**: Generic constrained types (ADR-0009) — integers, floats, enums, modular, fixed_point, constrained strings
- **Parsing**: Lexer→Parser→AST architecture (ADR-0007)
- **Arguments**: Polymorphic hierarchy — Abstract_Argument → Argument/Option/Flag (ADR-0011)
- **Constraints**: typed rules via `Aclida.CLI.Validation.Typed_Relationships` + AdaSAT engine (ADR for constraints); `Root.Add_Constraint` is root-scoped today
- **Dependencies**: functional, gnatprove, sparklib, distance, vaton, radix_literals (front-end to vaton, see ADR-0021)

### Build
- **Build modes**: debug (default), release — `ACLIDA_BUILD_MODE` env var
- **Coverage**: `ACLIDA_COVERAGE=enabled` adds gcov flags
- Each example/test has own `.gpr` + `alire.toml`

### String representation (ADR-0045)
- One string representation: UTF-8. Public text is the subtype `Aclida.UTF_8.UTF_8_String` (`libs/common`);
  stored text is the private `Stored_String` (ADR-0045). Do not use `Ada.Strings.Unbounded` or `String_Type` in
  public specs; the anystrings, uxstrings and vss_text crates are not in the dependency closure of any Aclida crate
  (lot U7, `tools/ci/siblings.txt`).
- There is no backend matrix: no `STRING_TYPE` scenario, no per-backend `obj/`, `lib/` or `bin/` level and no
  backend-matrix gate. `engine/ada_tracer` still pins `vss_text` (`engine/ada_tracer/alire.toml:38`): `prettier_ada` 26.0.0 depends on it, and the tracer is not a distributed crate.
- Test binaries land in `libs/cli/tests/bin/aclida_cli_tests`; `alr run` in `libs/cli/tests` fails with "Too many candidates", so run the binary directly.
- The recurring traps and their fixes live in `.opencode/ada-lessons-learned.md` under **String Types**
  (historical backend-matrix lessons; the current rule is stated at the top of that section).

### Workflow Tooling
- **Roadmap management**: use `tools/roadmap.ts` as the canonical interface for reading and updating `existing/frameworks-analysis/roadmap.json`
- Prefer the script over hand-editing the JSON when changing status, order, dependencies, or `doc_refs`
- Typical usage:
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts next`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts show EXIT-CODE-DECLARATION --pretty`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts move --id HELP-TOPICS --after EXIT-CODE-DECLARATION`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts update <ID> --add-doc-ref "file:section:line"`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts deps`
- The script is designed for LLM-driven workflows: terse output, stable exit codes, and non-interactive mutations. Validate with `deps` after mutations.

### Before asking the human a question
The global protocol applies (references → independent second opinion → only genuine choices). References: see
§ Global rules — project parameters. Advisor models: `~/.agents/local.md`.

## ANTI-PATTERNS (THIS PROJECT)
- Do NOT use exceptions for control flow — use `Aclida.Results`
- Do NOT add source subdirectories — flat `src/` with dash-encoded names
- Do NOT skip package header documentation (mandatory per CODING_STYLE.md)
- Do NOT use abbreviations in identifiers
- Do NOT add dependencies without ADR justification
- Do NOT resolve arguments by name/index at runtime — captured handles only

## Commands

The verification spine runs through the root `Makefile`. It needs GNU make 4+:
macOS ships `/usr/bin/make` 3.81, so install GNU make (`brew install make`) and
run `gmake` (or alias `make=gmake`). `gmake help` lists every public target.

```bash
gmake build            # Build the CLI library (libs/cli)
gmake test             # Build and run every library's AUnit suite
gmake e2e              # bbt end-to-end scenarios (E2E_ARGS)
gmake prove            # SPARK proofs, crate by crate
gmake format           # Reformat the changed Ada sources (pre-review FORMAT selection: BASE...HEAD + worktree); format-all = every source

gmake validate-reqs    # Requirement files + requirements-layer trace + migration lineage
gmake trace-check      # The traceability gate CI runs (needs the Ada inventories)
gmake trace-check-code # Trace gate for the implementation step (CODE + STATIC)
gmake trace-check-proof # Trace gate for the proof step (CODE + STATIC + PROOF)
gmake trace            # Traceability tables for development

gmake all-coverage     # stmt+mcdc coverage of COVERAGE_CRATES under gnatcov (reports/coverage/xml/)
gmake check-coverage   # Fail on coverage violations (COVERAGE_FILES=<base names> narrows the scope)
gmake report           # Regenerate the evidence, then the verification report (reports/report/)
gmake check-workflow   # Check the feature-workflow surface
```

`gmake signoff` and `requirements/signoffs.yaml` are **human only**: they record
that a person read what no tool can check (the trace waivers, the derived
requirements, the CONOPS). Agents never run `gmake signoff` and never write
`signoffs.yaml`.

## Feature workflow

Add a feature as a succession of **tasks**, each delegated to a purpose-built
sub-agent and gated by a **mechanical oracle** (commands that must pass). The
task specs and their oracles are defined once, tool-agnostically, in
[`engine/workflow/`](engine/workflow/README.md) — read it before orchestrating.
`/dev` (`.opencode/commands/dev.md`, `.claude/commands/dev.md`) drives the chain;
`/<task>` runs one task.

| Task | Sub-agent (`.claude/agents/`, `.codex/agents/`, `.opencode/agents/`) | Paseo profile |
|------|------|------|
| hlr | `hlr` | `quotidien` |
| llr | `llr` | `quotidien` |
| architecture | `architecture` | `quotidien` |
| plan | `plan` | `quotidien` |
| ads | `ads` | `codeur-pi` |
| test-generation | `test-generation` | `codeur-pi` |
| example | `example` | `codeur-pi` |
| implementation | `implementation` | `codeur-pi` |
| prove (optional) | `prove` | `quotidien` |
| coverage (optional) | `coverage` | `codeur-pi` |
| validate | `validate` | `codeur-pi` |
| review | `review` | `reviewer-pi` |

Default order: hlr → llr → architecture → plan → ads → test-generation →
example → implementation → [prove] → [coverage] → validate → review. Tests are derived from
the LLRs and the `.ads` contracts before any body exists. **A feature uses only
the subset it needs.**

As the orchestrating (main) session:

1. Slugify the feature and create `workflow/<feature>/` (formats:
   `workflow/README.md`).
2. Write `workflow/<feature>/plan.md`: the selected chain, one status line per
   task (`todo` / `in-progress` / `oracle-passed` / `blocked`).
3. For each task in order, dispatch its sub-agent with the feature slug.
   **Advance only when the task's oracle passes — never take the sub-agent's
   word:** check the evidence (commit hash, exit-code table, `git log`/`status`)
   and have a fresh runner agent re-run the oracle at lot closure
   (`orchestration-discipline`, rule 3).
4. After each sub-agent returns, check `workflow/<feature>/questions.md`; relay
   an unanswered `Q` to the human, write the `A` back, re-dispatch.
5. Update `plan.md`; stop at every human gate (llr review, design approval,
   interface and API checkpoints, merge decision).
6. When every task is `oracle-passed`, present the `gmake report` summary.

Sub-agents cannot prompt the human: `workflow/<feature>/questions.md`
(append-only) is the only escalation channel. The `hlr` task never invents a
CONOPS leaf: when none covers the behavior it proposes one there and blocks
until a human extends `requirements/conops.md`. Running `gmake signoff` and
writing `requirements/signoffs.yaml` are forbidden to every agent.

## Remote hosts

Gate steps can run on the hosts `heziode@paseo-agents` (VPS) and `pc-amd@pc-amd-wsl` (tower) with `tools/remote_gate.sh` (`gmake remote-gate REMOTE_ARGS="..."`; self-test `gmake test-remote-gate`). Full description in the script header.

- Usage: `tools/remote_gate.sh [--dry-run] [--resume] [--detach] <user@host> <branch|commit> <step>...`. It pushes `main` and the commit to the host bare repo `~/git/aclida-next.git`, fast-forwards the host shared clone, runs each step detached in a host worktree `~/workspaces/aclida-<slug>`, and prints `step | RC | duration | host | tested HEAD`. Exit 1 when a step fails.
- Preset `closing` (give it alone) expands to the full project closing line, in order: build-dev, build-style-dev, build-style-release, build-release, build-all-crates, test-cli, test, check-client, probe-help-surface, probe-framework-only, probe-execution-context, e2e, prove, prove-diff-<crate> (one row per proved crate: common, style, reflow, layout, aclida-terminal, cli, docgen), flow, coverage, reqs (validate-reqs and trace-check), pot, dco, pre-review BASE=main. Preset `fast` (give it alone) expands to ci-local-fast, coverage. The table has one row per expanded step.
- `build-all-crates` (`tools/ci/build_all_crates.sh`, heavy) first checks each `libs/` crate's resolved solution
  (`alr -n show --solve`) against the forbidden list `anystrings uxstrings vss_text` (ADR-0045): a match exits 1
  with `<crate>: forbidden dependency <name> in the solution`. Then it builds each `libs/` crate alone, development then
  `--release`, with the CI switches. A failed build of a crate in either mode exits 1 and names the crate and the
  mode (`<crate> (<mode>) build failed`). A failure in the final release normalisation of `libs/cli` and
  `libs/docgen` propagates alr's return code, with no dedicated message. Warnings are errors through each crate's
  `-gnatwe`.
- Steps: the single table `tools/gate_steps.txt` (name|heavy|ARG|command, plus the `preset` lines), read by both `remote_gate.sh` and `local_gate.sh`, so the remote and local closing lines cannot drift; `--help` lists it. `pre-review:BASE=<ref>` passes `BASE`. Heavy steps take `flock /tmp/aclida-heavy.lock` on the host, so one heavy job runs per host. Each step runs with `COLORFGBG` unset. Scratch files of a step go to `$REMOTE_GATE_STATE` (the step's state dir, outside the worktree); the `flow` step's log is there, and a `prove.sh: dependency` line in it fails the step.
- `prove-diff-<crate>` fails (exit 1) when that crate has no usable capture, or its capture has no `Summary logged in` line (the proof run died): see `tools/prove_diff.sh`.
- The `prove` step (in `closing`) proves cold: `tools/prove_cold.sh` moves the VC cache (`.proof-cache`)
  and each crate's `obj/gnatprove` into `$REMOTE_GATE_STATE/proof-archive/<UTC>/` (`moves.txt` lists the
  moves), then runs `prove.sh` with `PROOF_CACHE=off`. No manual `mv` is needed, and a slug does not seed
  `.proof-cache` from the shared clone when `prove` is requested. A `--resume` that reuses a finished
  `prove` result archives nothing. Retention: `prove_cold.sh` keeps the 2 newest archives of `proof-archive/`
  (`REMOTE_GATE_PROOF_ARCHIVES_KEEP`; 0 or a non-integer is refused) and deletes the older ones (rename into
  a fresh private `.pruning.XXXXXX/victim` staging directory, then remove that directory), never `trash`.
  All or nothing per run: any doubt (a conforming-manifest check fails, a writable or mounted place, an
  unreadable mount table, a failed `mktemp`) deletes nothing and prints a WARNING; the proof still runs and
  the step RC is unchanged.
- Proof verdicts: a warm tree replays only the VCs `tools/prove_lib.sh` admits
  (four exact forms: z3 `unsat` with statistics, the same after z3 pattern warnings,
  cvc5 `unsat` with statistics, alt-ergo `Valid` then `unsat`);
  the VC store is scrubbed around every gnatprove run, under `flock`. `-- --clean` keeps the VC cache.
  For a fresh local verdict: `PROOF_CACHE=refresh tools/prove.sh <crate>` after `-- --clean`, or `PROOF_CACHE=off`.
  Residual risk, accepted by the human: a transient false red inside one run, never a false green.
  A cvc5 answer cut inside its statistics, after its complete `unsat`, is still admitted (A-Cache-Q2).
  `PROOF_CACHE=refresh` needs `flock` and a cache root physically inside the repository.
  Details: `docs/guide/how-to/prove-incrementally.md`.
- Slug worktrees never get the shared clone's `alire.lock` files (untracked and stale): each crate resolves its own dependencies at its first `alr build`.
- Local closing line: `gmake local-gate LOCAL_ARGS="closing"` runs the same steps on this machine in this checkout
  (clean tracked tree required, except an unstaged `.serena/project.yml` that Serena rewrote: the run
  goes on with a warning naming it; tested HEAD = checkout HEAD), each step detached in a new POSIX
  session via
  `tools/run_detached.py` (portable Linux/macOS, no `setsid` needed; stdin `</dev/null`), heavy steps under the same
  `/tmp/aclida-heavy.lock`, logs and `.rc` in `<root>/<slug>/` (`<root>` is `LOCAL_GATE_STATE`, else
  `~/.cache/aclida-local-gate`; the slug is the branch in lowercase, each run of non-alphanumerics as `-`, e.g.
  `chore/tooling-gates` → `chore-tooling-gates`).
  Self-test: `gmake test-local-gate`. Agents launch gates only through `gmake remote-gate REMOTE_ARGS="..."` or
  `gmake local-gate LOCAL_ARGS="..."` (foreground, or detached with `DETACH=1`, see below), never
  `timeout ... tools/remote_gate.sh` (blocked for agents by the lean-ctx allowlist).
- Detached mode (`DETACH=1`, `tools/gate_detach.py`): `gmake remote-gate DETACH=1 REMOTE_ARGS="<user@host> <branch>
  <steps>"` and `gmake local-gate DETACH=1 LOCAL_ARGS="<steps>"` validate the arguments in the foreground, print
  `state=accepted run=<id>` and a `wait:` line, and return at once (exit 0; 1 when the pilot did not start; 2 for a
  refusal, with no run created). The pilot runs the gate without `--detach`, with the commit frozen by `--expect-sha`:
  a branch or HEAD that moved before the pilot starts the gate ends the run `failed gate_rc=3`, nothing pushed.
  Read the outcome with `gmake remote-gate-wait RUN=<id> [WAIT_SECONDS=n]` or `gmake local-gate-wait RUN=<id> ...`
  (`WAIT_SECONDS` 0..90, default 90; no ssh). The verdict is the line that starts with `state=`
  (`state=<ok|failed|running|dead|unknown> run=<id> [gate_rc=<n>]`; `grep '^state='`). For a terminal state other
  than `ok`, `make` then prints `gmake: *** [Makefile:…] Error <n>` after it: ignore that line. `make` exits 0 for
  `ok` and `running`, 2 for the others.
- Make expands `$(…)` in `REMOTE_ARGS` and `LOCAL_ARGS` (the recipes use `$(REMOTE_ARGS)`): never put `$(` or a
  backquote in them. Their words are names only (host, branch, steps). If unsure, stop and report to the orchestrator.
- `state=dead`: the pilot ended without `final.rc` and holds no lock. Typical cause: a restart of the Paseo daemon,
  which kills the cgroup of its agents, builds and pilot. Remote: the printed `resume:` command (`--resume`, with a
  new run id) reuses the finished steps and waits for the live ones. Local: no `--resume`; relaunch only the steps
  that have no `<step>.rc`. Runner packet: `engine/workflow/runner.md` § DEAD.
- The foreground mode (no `DETACH`) is unchanged, for humans and scripts. Runners use the detached mode only.
- Waiver (human decision): `pre-review` takes `PRE_REVIEW_ALLOW` as a request argument, e.g. `gmake remote-gate
  REMOTE_ARGS="... pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING"` (categories comma-separated, uppercase; passed to
  `gmake pre-review` as `PRE_REVIEW_ALLOW='MASKING ...'`, the form `tools/pre_review.sh` reads). The value is shown on
  the step's command line, in clear in the host `.runner`/`.meta` files (`command=`; `command_b64` is what runs and what
  `--resume` compares) and as a `waiver:` line under the table. It is never taken
  from the caller's environment: an exported `PRE_REVIEW_ALLOW` reaches no step (the runner unsets it). A `--resume`
  reuses a result only for the same commit and the same command, so a waiver added or dropped reruns the step. Agents
  do not set a waiver on their own.
- Local results contract (`tools/local_gate.sh`): every launched step gets a `<step>.rc`, written once, when the driver
  reaps the step. A `.meta` (start, head, command) is written before the launch, and completed with its end. A SIGINT,
  SIGTERM or SIGHUP to the driver is relayed to the step's whole process group (`tools/run_detached.py`), and the
  driver records the step with RC 128+N (130, 143, 129) only once the group is empty; the partial table is printed and
  the run exits 1. A signal that arrives after the step was reaped does not change its RC: the run stops before the
  next step. A SIGKILL cannot be caught: the next run reports the step as `<step> (lost)` (a `.meta` without `.rc`).
  A lost step fails the run that reports it (exit 1), as on the remote gate; running the step again clears it. A
  refusal (dirty checkout, usage, missing `python3` or `flock`, another run holding the state dir) happens before any
  launch: no `.rc`, exit 2. A `.rc` that cannot be written makes the run exit 1.
- `--resume` after an SSH drop or an interrupted run: a step with a result for the same commit is reused, a running
  step is waited for, the others run. Without it, a step still running on the slug makes the run fail with exit 3.
  The client pid is the second field of `run=<epoch>-<pid>-<rand>` in the host `~/remote-gate/<slug>/.owner`; after a
  client death of a foreground run, rerun with `--resume`. A detached run that dies is read as `state=dead` (above).
- Refusals (exit 3): a sibling HEAD that differs from its pin in `tools/ci/siblings.txt`, or a shared clone whose main cannot fast-forward. Siblings are never modified, and the shared clone is never checked out or reset.
- Two runs on one slug: the second is refused (exit 3) while a detached runner of the slug is alive on the host (whatever the TTL: `--resume` on the same commit takes over without reset and first waits for every live step before launching any requested one, listing an unrequested live step as an extra `<step> (inherited)` table row; on another commit it is refused), or while the first run heartbeats `~/remote-gate/<slug>/.owner` within `REMOTE_GATE_RESERVE_TTL` (default 600 s; past it, with no live runner, the reservation is taken over). Ctrl-C or a lost SSH keeps the reservation while a step runs and prints the `--resume` command; it never kills the step. Preparations on the host are serialised by `/tmp/aclida-shared-clone.lock`. Controller fence: the run id in `.owner` is the controller token (a takeover replaces it); every step launch checks it under `flock ~/remote-gate/<slug>/.lock`, so a superseded run launches nothing more (exit 3, `controller superseded by run <owner>`) and never touches `.owner`.
- The user is always part of the `<user@host>` argument; no default user.
- Supersedes `workflow/session-study/remote-host/sync_to_remote.sh`, which hard-codes `heziode@` and force-checks-out the shared clone.
- Runners launch with `DETACH=1` and call the wait command once per tool call until `state=` is terminal; a runner
  that ends its turn while a gate runs is never woken (one exception: the ceiling handoff). Packet and recipe:
  `engine/workflow/runner.md`. Local `local-gate` has no `--resume`: with `flock`, a relaunch on a state dir that a
  live driver holds is refused (exit 2), and a relaunch after the driver ended reruns the requested steps (without
  `flock` there is no state lock).
- A heavy step stopped by a signal keeps `/tmp/aclida-heavy.lock` until its last descendant ends: the step runs under
  `flock -F` (`tools/local_gate.sh`, `tools/remote_gate.sh`), so the lock fd belongs to the command and its
  descendants. The signal goes to the whole process group, and the driver writes the step's `.rc` only after the group
  is empty; a descendant that ignores the signal is SIGKILLed after `RUN_DETACHED_GRACE_SECONDS` (default 10 s). Limit:
  a descendant that moved to another process group (`setsid`) is not reached; it is not waited for, and it keeps the
  lock until it ends. Wait for the step's `.rc` before relaunching; never delete the lock.
  Operational warning: a forced interruption (the SIGKILL above, or a SIGKILLed driver) can leave gprbuild or GNATprove
  intermediates in `obj/` inconsistent. Report it to the orchestrator, who decides; a rerun covers only the steps
  with no `.rc` (`engine/workflow/runner.md` § DEAD). If a build then fails without explanation, rebuild the
  affected crate from clean.
- `flow` runs `prove.sh cli -- -k --mode=flow` on the default cache (`tools/ci/run_prove_flow.sh:28`). After the cold
  `prove` of the same `closing` line, that cache starts empty (`tools/prove_cold.sh` recreates it, and `prove` runs with
  `PROOF_CACHE=off`, which writes no VC: `tools/prove.sh:533`). So `flow` does not reuse the VCs of `prove`; it is
  incremental across closings.
- `pre-review` MASKING FAILs an added `libs/*/src/` `.ads`/`.adb` that does not state its `SPARK_Mode` explicitly
  (`tools/pre_review.sh:43`). `SPARK_Mode => Off` stays allowed under the human waiver.
- `tools/prove.sh --unit` exits 1 on any finding, even one `tools/proof_baseline/` records (`tools/prove.sh:74-82`);
  `gmake prove-unit` exits 2 for the same case (make reports a failed recipe). Read its `findings = baseline` or
  `NEW findings` line, then take the verdict from `gmake prove-diff`.

## NOTES
- Roadmap: **67/81 features done** (11 pending, 3 skipped); **no feature has status `next`**. Pending: DOC-PIVOT-OPENCLI (T3) and ten T4 features (prompts, progress, terminal integration, Unicode, layout)
- Pre-release campaign (`docs/plans/2026-10-05-pre-release-verification.md`): Track 0 and Track 1 merged; Track 2 (code review) merged, with its remnants study of 2026-11-20 (`workflow/track2-remnants/study.md`); Track 3 (SPARK prep) in progress, S2 lots on main (`docs/plans/2026-10-31-track3-spark-prep.md`). Release target 1.0.0, not 0.1.0 (study § H, 2026-11-20)
- HOOK-POINTS implemented (commit 2fddb93): 10 named points, priority-ordered, Hook_Context KV, per-command scope
- Terminal stack: `style` and `reflow` implemented (STYLED-OUTPUT, TEXT-REFLOW done); `layout` is a skeleton (TERMINAL-LAYOUT pending, Tier 4)
- `existing/` is under `.gitignore` (local analysis area): reference clones under `existing/frameworks/` — do NOT modify; `existing/spec-cli/` is its own git repo (pivot proposal + workbench + roadmap snapshots)
- `meta/aclida/` is a virtual meta-package, not built directly
- Licensed: Apache-2.0 WITH LLVM-exception
- When roadmap work is involved, update roadmap entries through `tools/roadmap.ts` and validate with the script's `deps` command
- `/dev` with no argument picks the roadmap's `next` feature and runs it through the task chain of `engine/workflow/` (see § Feature workflow); per-feature run state lives in `workflow/<feature>/`, `.ai/.dev-state.json` is the orchestrator's untracked mirror
