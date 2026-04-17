# CLI TESTS

AUnit test suites — 590+ tests, 100% passing.

## STRUCTURE
Flat `src/` directory. Test files named `aclida_*_tests.adb`.

## WHERE TO LOOK
| Test area | File pattern |
|-----------|-------------|
| Parsing | `aclida_parsing_*_tests.adb`, `aclida_posix_compliance_tests.adb` |
| Arguments | `aclida_argument*_tests.adb` |
| Validation | `aclida_validation_*_tests.adb` |
| Help | `aclida_help_tests.adb` |
| Commands | `aclida_command*_tests.adb` |
| Types | `aclida_type*_tests.adb` |

## CONVENTIONS
- One test suite per module, mirroring src/ structure
- AUnit framework — `AUnit.Test_Cases` and `AUnit.Test_Suites`
- Build: `cd libs/cli/tests && alr build && alr run`

## ANTI-PATTERNS
- Do NOT delete failing tests to pass — fix the code
- Do NOT skip writing tests for new public API
