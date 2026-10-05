# Task: Example

## Purpose

Write or update usage examples under `libs/cli/examples/` that exercise the
feature's public API the way a real user would — before the bodies exist. The
examples are the API usability gate and living documentation.

## Inputs

- `workflow/<feature>/implementation.md` (examples to add) and `notes.md`.
- The `.ads` specs of the feature and the tech spec `docs/tech-specs/<slug>.md`
  (intended usage).
- The `hello_world` scaffold (own `.gpr` + `alire.toml`) and the aggregate
  `libs/cli/examples/aclida_cli_examples.gpr`.

## Outputs

- New or updated `libs/cli/examples/<example>/` (sources, `.gpr`,
  `alire.toml` with a header comment listing suggested usage commands), and
  its registration in the aggregate project when new.
- The API usability findings in `workflow/<feature>/notes.md` (each awkward
  usage with its offending line).

## Procedure

1. Copy the `hello_world` scaffold for a new example, or edit the existing one.
2. Write idiomatic, minimal code against the public API.
3. Build: compilation must pass; a link failure for missing bodies is expected.
4. Record every compile error or warning as an API usability finding.

## Oracle

```bash
cd libs/cli/examples/<example> && alr build   # compiles; link failure expected
```

**Done when every changed example compiles**; the link step may fail for missing
bodies.

**Checkpoint:** the orchestrator asks the human whether the API usage feels
natural; an awkward API sends the chain back to `ads`.

## Escalation

Append a question to `workflow/<feature>/questions.md` and stop if the API cannot
express the intended usage without a workaround (an `ads` / `architecture`
change, which a human decides).

## Paseo dispatch

- **Profile:** `codeur-pi`; `codeur-omp` as the fallback for fine-grained edit
  trouble.
- **Workspace:** the feature worktree workspace.
- **Agent:** `title: "[example] <feature>"`, `notifyOnFinish: true`; the prompt
  names the feature slug, the `.ads` files, the tech spec and this spec.
- **DO NOT:** read `libs/*/src/*.adb`; modify `.ads`, tests or the aggregate
  project beyond registering the example; write `requirements/signoffs.yaml`
  or run `gmake signoff`.
- **Verification:** the orchestrator re-runs the oracle itself and reads the raw
  output; it never trusts the agent's word.
