---
description: (opencode-project) (opencode-project) Run full validation — build,
  format, test, and traceability check
---

<command-instruction>
<command-instruction>
# Full Validation Pipeline

Run the complete validation pipeline across every `libs/<lib>` crate: build, format, tests, examples, and traceability matrix.

## Steps

1. **Build every library**:
   For each `libs/<lib>/` directory with an `alire.toml`:
   ```bash
   ( cd libs/<lib> && alr build )
   ```
   Stop on the first failure.

2. **Format code** (covers all libs automatically):
   ```bash
   ./tools/format_code.sh
   ```

3. **Build and run tests** for every library that has a `tests/` directory:
   ```bash
   ( cd libs/<lib>/tests && alr build && alr run )
   ```
   Confirm `Successful Tests == Total Tests Run` and `Failed Assertions: 0` for each crate.

4. **Build examples** (catch API breakage) for every library that has an `examples/` directory:
   ```bash
   ( cd libs/<lib>/examples && alr build )
   ```

5. **Run examples** (verify they execute correctly):
   - List all example binaries in `libs/*/examples/*/bin/`
   - Run each example with `--help` (or its declared entry point) to verify it starts and produces output
   - If the feature being validated has a dedicated example, run it with representative arguments (check the `alire.toml` header comment for suggested usage commands)
   - Report any example that crashes or produces unexpected output

5b. **Run the end-to-end scenarios** (bbt, KI-010 layer 3) on the default backend:
   ```bash
   bash tools/run_e2e.sh
   ```
   Scenarios live in `libs/<lib>/examples/<example>/tests/*.md` and
   `libs/docgen/tests/e2e/*.md`; the script builds each program, then runs
   bbt 0.3.0 (`$BBT`, PATH or `~/.alire/bin/bbt`, install with
   `alr install bbt=0.3.0`). Every line must read `ok`. The thorough mode
   `bash tools/run_e2e.sh --all-backends` runs them on the five anystrings
   backends (slow: wipes and rebuilds between backends). Examples without a
   scenario are still covered by step 5.

6. **Generate traceability matrix**:
   ```bash
   ./tools/generate_trace_matrix.sh
   ```

7. **Check for test drift** (if in implementation phase):
   ```bash
   git diff --name-only HEAD -- '**/tests/src/'
   ```
   If test files were modified, warn the user — tests should only change during the `spec-to-test` phase.

8. **Report results**:
   - Read and summarize `output/traceability-matrix.md`
   - Highlight requirements with missing coverage (Spec only / Test only / None) belonging to the feature under validation
   - Report any build/test/format failures
   - Flag any test file modifications during implementation
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>
</command-instruction>

<user-request>
$ARGUMENTS
</user-request>