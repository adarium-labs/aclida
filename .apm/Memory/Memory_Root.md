# Aclida CLI Framework MVP – APM Memory Root
**Memory Strategy:** Dynamic-MD
**Project Overview:** Development of Aclida, a modern Ada/SPARK CLI framework combining safety (Clap), hierarchical architecture (Cobra), and ergonomics (Commander.js) with formal verification. MVP scope includes Tier 1 + selected Tier 2/3 features: core parsing (lexer+parser), generic type system, command structure with multi-level subcommands, validation framework, help generation, and SPARK Gold verification for core modules. Architecture uses shared infrastructure (common/) and CLI-specific modules (libs/cli/).

---

## Phase 1 – Documentation Foundation Summary

**Outcome:** Established comprehensive documentation foundation for MVP implementation. All requirements, architectural decisions, and project status synchronized with expanded MVP scope.

**Deliverables:**
- **Task 1.1**: Expanded `docs/requirements/02-functional.sdoc` from 28 to 35 FUNC-* requirements covering Tier 1 + selected Tier 2/3 MVP features
- **Task 1.2**: Created 5 new ADRs (0006-0010) documenting generic string abstraction, lexer+parser architecture, Vaton integration, generic type system, and functional result types
- **Task 1.3**: Updated arc42 documentation (4 sections + new Deployment View) reflecting modular structure, layer architecture, and SPARK verification boundaries
- **Task 1.4**: Updated STATUS.md with December 24, 2025 date, removed Q1-Q4 2025 deadlines, aligned 8-phase structure with Implementation Plan

**Agents Involved:** Agent_Documentation

**Memory Logs:**
- [Task_1_1_Update_StrictDoc_Requirements.md](Phase_01_documentation-foundation/Task_1_1_Update_StrictDoc_Requirements.md)
- [Task_1_2_Create_ADRs.md](Phase_01_documentation-foundation/Task_1_2_Create_ADRs.md)
- [Task_1_3_Update_Architecture_Documentation.md](Phase_01_documentation-foundation/Task_1_3_Update_Architecture_Documentation.md)
- [Task_1_4_Update_Project_Status_Documentation.md](Phase_01_documentation-foundation/Task_1_4_Update_Project_Status_Documentation.md)

---

## Phase 2 – Foundation Layer Summary

**Outcome:** Established shared infrastructure (common/) and CLI-specific foundation (libs/cli/) with SPARK-compatible packages for strings, results, containers, and type system.

**Deliverables:**
- **Task 2.1**: Created `Aclida.Strings` generic signature package with `Standard_Strings` instantiation using Unbounded_String (Standard.String not usable as generic formal). 10 tests passing.
- **Task 2.2**: Integrated functional library v4.0.0, created `Aclida.Results` wrapper and `Aclida.Errors` for AoRTE-compliant error handling. 19 tests passing.
- **Task 2.3**: Implemented `Aclida.CLI.Types` base package and `Constrained.Integers` generic with validation support, extensible for Phase 4 types. 15 tests passing.
- **Task 2.4**: Integrated SPARKlib containers via gnatprove, created `Integer_Vectors` and `String_Vectors` instantiations. 28 tests passing.

**Key Technical Notes:**
- Unbounded_String used instead of Standard.String (Ada language constraint for generic formals)
- SPARKlib containers are bounded (fixed capacity) for SPARK proof compatibility
- Vaton integration stubbed with 'Value attribute, full integration in Phase 3

**Agents Involved:** Agent_Foundation

**Memory Logs:**
- [Task_2_1_Implement_Generic_String_Abstraction.md](Phase_02_foundation-layer/Task_2_1_Implement_Generic_String_Abstraction.md)
- [Task_2_2_Integrate_Functional_Library.md](Phase_02_foundation-layer/Task_2_2_Integrate_Functional_Library.md)
- [Task_2_3_Implement_Generic_Type_System_Base.md](Phase_02_foundation-layer/Task_2_3_Implement_Generic_Type_System_Base.md)
- [Task_2_4_Setup_SPARKlib_Containers.md](Phase_02_foundation-layer/Task_2_4_Setup_SPARKlib_Containers.md)

---

## Phase 3 – Parsing Infrastructure Summary

**Outcome:** Implemented complete lexer+parser architecture with SPARK Gold partial verification. Vaton library integrated for formally verified numeric conversion.

**Deliverables:**
- **Task 3.1**: Integrated Vaton library v0.1.0 for SPARK-verified numeric conversion, created `Aclida.Conversion` wrapper with Integer/Float support and Fixed_Point via Float wrapper. 44 tests passing. ADR-0008 corrections identified (wrong GitHub URL, API description).
- **Task 3.2**: Implemented lexer (`Aclida.CLI.Parsing.Lexer`) with POSIX/GNU syntax support, token types, state machine, quoted strings, escape sequences. 27 new tests (42 total).
- **Task 3.3**: Implemented parser (`Aclida.CLI.Parsing.Parser`) with AST construction, basic and validated parsing modes, Option definitions following Applicative pattern. 24 new tests (66 total).
- **Task 3.4**: SPARK Gold verification achieved partial results: 260 proofs verified, 77 deferred to Phase 8. Fixed SPARK compatibility issues, documented deferred proofs inline.

**Key Technical Notes:**
- Vaton uses `Append` + `To_Number` pattern (not `Scan_Integer` as documented in ADR-0008)
- Float/Long_Long_Integer have partial SPARK proofs only
- Parser supports two modes: basic (attached/equals values) and validated (space-separated with option definitions)
- SPARK deferred proofs: overflow checks, loop termination, postconditions requiring ghost state

**Agents Involved:** Agent_Parsing

**Memory Logs:**
- [Task_3_1_Research_Integrate_Vaton.md](Phase_03_parsing-infrastructure/Task_3_1_Research_Integrate_Vaton.md)
- [Task_3_2_Implement_Lexer.md](Phase_03_parsing-infrastructure/Task_3_2_Implement_Lexer.md)
- [Task_3_3_Implement_Parser.md](Phase_03_parsing-infrastructure/Task_3_3_Implement_Parser.md)
- [Task_3_4_SPARK_Gold_Verification.md](Phase_03_parsing-infrastructure/Task_3_4_SPARK_Gold_Verification.md)

---

## Phase 4 – Type System & Validation Summary

**Outcome:** Extended type system with complete numeric/enumeration support and comprehensive validation framework including relationship validators and typo suggestions.

**Deliverables:**
- **Task 4.1**: Extended generic type system with `Constrained.Floats`, `Constrained.Fixed_Point`, `Constrained.Enumerations`, `Constrained.Modular`. All integrate with Vaton conversion and follow Integers pattern. 109 tests passing.
- **Task 4.2**: Implemented validation framework with validator chains, aggregate error results, 7 built-in string validators, pattern matching, 3 factory functions, 5 relationship validators (mutually exclusive, requires, conditional). 146 tests passing.
- **Task 4.3**: Integrated distance library for typo suggestions. `Aclida.CLI.Suggestions` provides `Suggest_Command` and `Suggest_Option` with Levenshtein distance ≤3, max 3 suggestions, case-insensitive matching. 167 tests passing.
- **Task 4.4**: Implemented value arity (7 variants: Exactly, At_Least, At_Most, Range, Zero_Or_One, Zero_Or_More, One_Or_More) and delimiter-separated value parsing (comma, colon, semicolon, pipe, custom). Integration with validation framework. 205 tests passing.

**Key Technical Notes:**
- All constrained types use Vaton for string-to-value conversion
- Enumerations use Ada's `T'Value` with case-insensitive matching
- Validation framework supports aggregate error collection
- Typo suggestions ready for integration with error messages (Phase 6)

**Agents Involved:** Agent_TypeSystem

**Memory Logs:**
- [Task_4_1_Extend_Generic_Type_System.md](Phase_04_type-system-validation/Task_4_1_Extend_Generic_Type_System.md)
- [Task_4_2_Implement_Validation_Framework.md](Phase_04_type-system-validation/Task_4_2_Implement_Validation_Framework.md)
- [Task_4_3_Integrate_Distance_Library.md](Phase_04_type-system-validation/Task_4_3_Integrate_Distance_Library.md)
- [Task_4_4_Implement_Value_Arity.md](Phase_04_type-system-validation/Task_4_4_Implement_Value_Arity.md)

---

## Phase 5 – CLI Features Summary

**Outcome:** Implemented complete command system with hierarchical subcommands, advanced options, execution model with hooks/middleware, and direct/hybrid execution modes.

**Deliverables:**
- **Task 5.1**: Implemented `Aclida.CLI.Command` package with hierarchical command structure, `Command_Registry` with index-based references (SPARK-compatible), subcommand resolution from parser AST. Covers FUNC-CMD-001, FUNC-CMD-002, FUNC-CMD-006, FUNC-CMD-008.
- **Task 5.2**: Implemented `Aclida.CLI.Command.Options` with option aliases (short/long + additional), special flags (Standard, Negatable, Version, Help), multiple values support, global flag propagation, option access methods (`Get_Option`, `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain`), hidden/deprecated options.
- **Task 5.3**: Implemented `Aclida.CLI.Context` (execution context with result-based accessors) and `Aclida.CLI.Execution` (handler system, lifecycle hooks with priority ordering, middleware with Next callback pattern). 45 new tests (311 total).
- **Task 5.4**: Implemented command execution modes: Direct (FUNC-CMD-006), Hybrid (FUNC-CMD-007), conflict resolution (FUNC-PARSE-006). 14 new tests (325 total).

**Key Technical Notes:**
- Commands use index-based references to avoid recursive types (SPARK-compatible)
- Execution flow: global pre-hooks → command pre-hooks → middleware chain → handler → post-hooks
- Direct mode skips subcommand resolution; hybrid mode tries subcommand then falls back to positional
- Option visibility: Visible, Hidden, Deprecated, Internal levels

**Agents Involved:** Agent_CLI

**Memory Logs:**
- [Task_5_1_Implement_Command_Structure.md](Phase_05_cli-features/Task_5_1_Implement_Command_Structure.md)
- [Task_5_2_Implement_Aliases_Flags.md](Phase_05_cli-features/Task_5_2_Implement_Aliases_Flags.md)
- [Task_5_3_Implement_Execution_Model.md](Phase_05_cli-features/Task_5_3_Implement_Execution_Model.md)
- [Task_5_4_Direct_Hybrid_Mode.md](Phase_05_cli-features/Task_5_4_Direct_Hybrid_Mode.md)

---

## Phase 6 – User Experience Features Summary

**Outcome:** Implemented comprehensive user experience features including multi-format help generation and contextual error messages with typo suggestions integration.

**Deliverables:**
- **Task 6.1**: Implemented `Aclida.CLI.Help` and `Aclida.CLI.Help.Formatters` with multi-format export (Terminal, Terminal_Color, Man_Page, Markdown), usage examples support, and template customization. Covers FUNC-HELP-001, FUNC-HELP-002, FUNC-HELP-003, FUNC-HELP-004.
- **Task 6.2**: Implemented `Aclida.CLI.Errors` with 8 error categories, factory functions for common errors (Unknown_Command, Unknown_Option, Missing_Required, Arity_Error, etc.), typo suggestions integration ("Did you mean 'X'?"), validation framework integration, custom message templates with placeholder substitution. Covers FUNC-VAL-005. 33 new tests (358 total).

**Key Technical Notes:**
- Help system formats: Terminal (plain text), Terminal_Color (ANSI), Man_Page (ROFF), Markdown
- Error formatting includes command path context, argument names, and optional ANSI colors
- Typo suggestions use `Aclida.CLI.Suggestions` from Task 4.3 (Levenshtein distance ≤3)
- Custom messages support placeholders: `{name}`, `{value}`, `{expected}`, `{got}`

**Agents Involved:** Agent_UX

**Memory Logs:**
- [Task_6_1_Implement_Help_Generation.md](Phase_06_user-experience/Task_6_1_Implement_Help_Generation.md)
- [Task_6_2_Implement_Error_Messages.md](Phase_06_user-experience/Task_6_2_Implement_Error_Messages.md)

---

## Phase 7 – Testing & Examples Summary

**Outcome:** Implemented comprehensive integration test suite, example applications demonstrating all MVP features, and gcov-based coverage reporting achieving 80.63% overall coverage.

**Deliverables:**
- **Task 7.1**: Implemented 70 new integration tests (428 total) validating end-to-end workflows: parse→validate→execute pipelines, subcommand resolution, option parsing, direct/hybrid modes, help system, error formatting, validation, hooks/middleware, and edge cases.
- **Task 7.2**: Created 8 example applications as Alire aggregate project in `libs/cli/examples/`: hello_world, flags_demo, options_demo, subcommands_app, validation_app, help_demo, git_like_app, package_manager_app. Covers minimal demos through real-world applications.
- **Task 7.3**: Implemented gcov-based coverage reporting. Overall coverage: **80.63%** (3,207 lines, 2,586 covered). Created `run_coverage.sh` script and `COVERAGE.md` documentation.

**Key Technical Notes:**
- **gcov Version Compatibility**: Must use `alr exec -- gcov` (not system gcov) for GNAT 15.1 coverage data format compatibility
- Coverage gaps justified: Help formatters (69-74%) are format-specific branches; Lexer (75%) has defensive error recovery paths
- Separate `obj/coverage` directory prevents mixing coverage and non-coverage builds

**Agents Involved:** Agent_CLI

**Memory Logs:**
- [Task_7_1_Implement_Integration_Test_Suite.md](Phase_07_testing-examples/Task_7_1_Implement_Integration_Test_Suite.md)
- [Task_7_2_Create_Example_Applications.md](Phase_07_testing-examples/Task_7_2_Create_Example_Applications.md) *(log incomplete but deliverables verified)*
- [Task_7_3_Implement_Test_Coverage_Reporting.md](Phase_07_testing-examples/Task_7_3_Implement_Test_Coverage_Reporting.md)

---

## Phase 7.5 – API Refactoring & Ergonomics Summary

**Outcome:** Major API refactoring for improved ergonomics. Introduced polymorphic argument hierarchy, Root_Command entry point, command handlers, variadic separator, and enhanced help generation.

**Deliverables:**
- **Task 7.5.1**: Extended `Aclida.Strings` generic with 18 new operations (Hash, Slice, Index, case conversion, prefix/suffix, trim, Latin-1 conversions). Created `String_Types` re-export package. 484 tests passing.
- **Task 7.5.2**: Created polymorphic argument hierarchy (`Abstract_Argument` → `Argument` → `Option`, `Flag`). Added `Typed` generic package. Dispatching `Get_Allowed_Values_Description` and `Get_Default_Value_As_String` for help generation.
- **Task 7.5.3**: Implemented `Root_Command` with `New_Root_Command`, automatic `--help/-h` and `--version/-V` flags, metadata support (`Set_Version`, `Set_Authors`), and `Run()` main entry point. 472 tests passing.
- **Task 7.5.4**: Added command handlers with `Command_Handler` access type, `Set_Handler` registration, enhanced `Execution_Context` with `Get_Argument`, `Get_Flag`, `Get_Option`.
- **Task 7.5.5**: Added `++` variadic separator token for terminating variadic argument collection. 437 tests passing.
- **Task 7.5.6**: Enhanced help generation with arity descriptions, negatable flag display (`--[no-]flag`), deprecation markers. 474 tests passing.
- **Task 7.5.7**: Refactored all 8 examples to use new ergonomic API (Root_Command, handlers, typed arguments).

**Key Technical Notes:**
- `Root_Command.Run()` handles complete CLI lifecycle: parse → resolve → execute
- Handler pattern eliminates if/elsif command dispatch
- Polymorphic arguments enable uniform storage and help generation

**Agents Involved:** Agent_Foundation, Agent_TypeSystem, Agent_CLI, Agent_Parsing, Agent_UX

**Memory Logs:**
- [Task_7_5_1_Extend_Strings_Package.md](Phase_07_5_api-refactoring/Task_7_5_1_Extend_Strings_Package.md)
- [Task_7_5_2_Refactor_Argument_Types.md](Phase_07_5_api-refactoring/Task_7_5_2_Refactor_Argument_Types.md)
- [Task_7_5_3_Root_Command.md](Phase_07_5_api-refactoring/Task_7_5_3_Root_Command.md)
- [Task_7_5_4_Command_Handlers.md](Phase_07_5_api-refactoring/Task_7_5_4_Command_Handlers.md)
- [Task_7_5_5_Variadic_Separator.md](Phase_07_5_api-refactoring/Task_7_5_5_Variadic_Separator.md)
- [Task_7_5_6_Enhanced_Help_Generation.md](Phase_07_5_api-refactoring/Task_7_5_6_Enhanced_Help_Generation.md)
- [Task_7_5_7_Refactor_Examples.md](Phase_07_5_api-refactoring/Task_7_5_7_Refactor_Examples.md)

---

## Phase 7.6 – Critical Fixes Summary

**Outcome:** Fixed 4 critical limitations discovered during example refactoring, ensuring standard CLI conventions work correctly.

**Deliverables:**
- **Task 7.6.1**: Parser now supports space-separated option values (`--port 3000` in addition to `--port=3000`). Handles edge cases: option at end, followed by another option, before delimiters. 483 tests passing.
- **Task 7.6.2**: Fixed short flag resolution in `Root_Command.Run()`. Short flags (`-d`) now correctly resolve to registered long names (`debug`). Combined short flags (`-dvfq`) work. 487 tests passing.
- **Task 7.6.3**: Added nested subcommand support. `Add_Subcommand` works with `Parent_Id` for any command. Recursive resolution in `Run()`. `git_like_app` refactored with true nested subcommands (`remote add/remove/list`). 494 tests passing.
- **Task 7.6.4**: Fixed help display for custom options. Options now show `<VALUE>` placeholder. Alignment updated to 24 chars.

**Key Technical Notes:**
- Short flag resolution uses `Is_Long` field from AST to determine lookup strategy
- Nested subcommands exposed via `Add_Subcommand(Parent_Id, ...)` API
- Pre-existing `Args.New_Option` bug noted (non-blocking, uses local access type incorrectly)

**Agents Involved:** Agent_Parsing, Agent_CLI, Agent_UX

**Memory Logs:**
- [Task_7_6_1_Parser_Space_Separated_Options.md](Phase_07_6_critical-fixes/Task_7_6_1_Parser_Space_Separated_Options.md)
- [Task_7_6_2_Short_Flag_Resolution.md](Phase_07_6_critical-fixes/Task_7_6_2_Short_Flag_Resolution.md)
- [Task_7_6_3_Nested_Subcommand_Support.md](Phase_07_6_critical-fixes/Task_7_6_3_Nested_Subcommand_Support.md)
- [Task_7_6_4_Help_Display_Option_Names.md](Phase_07_6_critical-fixes/Task_7_6_4_Help_Display_Option_Names.md)
