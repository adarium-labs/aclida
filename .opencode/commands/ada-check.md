---
description: Build, format, and test the Ada project using the Alire toolchain
---

# Ada Build & Check

Run the full build, format, and test pipeline for the project.

## Steps

1. **Build the library**:
   ```bash
   cd libs/cli && alr build
   ```

2. **Format code**:
   ```bash
   ./tools/format_code.sh
   ```

3. **Build and run tests**:
   ```bash
   cd libs/cli/tests && alr build && ./bin/aclida_cli_tests
   ```

4. **Build examples** (to catch API breakage):
   ```bash
   cd libs/cli/examples && alr build
   ```

Report the result of each step. If any step fails, show the error and stop.
