---
agent: Agent_UX
task_ref: Task 7.7.11
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: false
---

# Task Log: Task 7.7.11 - Add Epilogue Field for Help

## Summary
Implemented epilogue text support for help output, displayed at the bottom after all other sections. Includes Set_Epilogue/Get_Epilogue API, multi-line formatting preservation, and tests.

## Details
- Added `Epilogue : String_Type := Empty_String` field to Root_Command record
- Implemented `Set_Epilogue` and `Get_Epilogue` procedures with documentation
- Updated `Generate_Help_Internal` to display epilogue at bottom of help output (only for root command, only if non-empty)
- Multi-line epilogues preserve formatting exactly as provided by user
- Added 4 unit tests covering all requirements
- Updated package_manager_app example with realistic epilogue showing example commands and documentation link

## Output
- Modified: `libs/cli/src/aclida-cli-commands-root_command.ads`
  - Line 346-373: Epilogue API declarations with documentation
  - Line 482-483: Epilogue field in Root_Command record
- Modified: `libs/cli/src/aclida-cli-commands-root_command.adb`
  - Line 559-573: Set_Epilogue/Get_Epilogue implementations
  - Line 1166-1178: Epilogue display in Generate_Help_Internal
- Modified: `libs/cli/tests/src/aclida_root_command_tests.ads`
  - Line 224-238: Test declarations
- Modified: `libs/cli/tests/src/aclida_root_command_tests.adb`
  - Line 1039-1133: Test implementations
  - Line 1275-1286: Test registrations
- Modified: `libs/cli/examples/package_manager_app/src/package_manager_app.adb`
  - Line 107-116: Example epilogue with examples and documentation link

## Issues
None

## Next Steps
None
