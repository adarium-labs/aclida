# CLI TESTS

AUnit test suites.

## STRUCTURE
Flat `src/` directory. Test files named `aclida_*_tests.adb`.

## WHERE TO LOOK
| Test area | File pattern |
|-----------|-------------|

## CONVENTIONS
- One test suite per module, mirroring src/ structure
- AUnit framework — `AUnit.Test_Cases` and `AUnit.Test_Suites`
- Build: `cd libs/cli/tests && alr build && alr run`

## ANTI-PATTERNS
- Do NOT delete failing tests to pass — fix the code
- Do NOT skip writing tests for new public API
