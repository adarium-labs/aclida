---
description: Build, format, and test the Ada project using the Alire toolchain
allowed-tools: Bash, Read, Glob
---

# Ada Build & Check

Run the full build, format, and test pipeline for the project.

## Steps

1. **Build the library**:
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli && alr build
   ```

2. **Format code**:
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida && ./tools/format_code.sh
   ```

3. **Build and run tests**:
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli/tests && alr build && ./bin/aclida_cli_tests
   ```

4. **Build examples** (to catch API breakage):
   ```bash
   cd /Volumes/Data/programmation/Ada/Ada_CLI_Framework/project/aclida/libs/cli/examples && alr build
   ```

Report the result of each step. If any step fails, show the error and stop.
