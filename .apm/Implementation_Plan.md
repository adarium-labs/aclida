# Aclida CLI Framework MVP – APM Implementation Plan
**Memory Strategy:** Dynamic-MD
**Last Modification:** Tasks 7.7.12-7.7.13 completed. Added 7.7.14-7.7.18 for FUNC-VAL-003/004/005, FUNC-HELP-003, and alias display. Manager_3.
**Project Overview:** Development of Aclida_CLI, a modern Ada/SPARK CLI framework combining safety, hierarchical architecture, and formal verification. This MVP implementation includes core parsing, type system, command structure, and user experience features with SPARK Gold verification for core modules and comprehensive testing/documentation.

## Phase 1: Documentation Foundation

### Task 1.1 – Update StrictDoc Requirements with MVP Features - Agent_Documentation
**Objective:** Expand functional requirements to cover complete MVP feature set.
**Output:** Updated docs/requirements/02-functional.sdoc with all Tier 1 + selected Tier 2/3 features.
**Guidance:** Reference existing/frameworks-analysis/05_implementation_priority.md for tier definitions and 02_feature_catalog.md for detailed feature descriptions. Maintain StrictDoc grammar and existing FUNC-* UID pattern. MVP features include Tier 1 (essential), selected Tier 2 (multi-level subcommands, value validation, default values, aliases, version flag, negatable flags, multiple values, hidden options, global/persistent flags), and selected Tier 3 (typo suggestions, value arity specifications, delimiter-separated values, subcommand aliases).

- Read existing docs/requirements/02-functional.sdoc to understand current structure, requirement ID scheme, and StrictDoc grammar
- Review existing/frameworks-analysis/05_implementation_priority.md (Tier 1, selected Tier 2/3) and 02_feature_catalog.md for detailed feature descriptions
- Add new functional requirements for missing MVP features, following existing FUNC-* UID pattern, setting STATUS: Draft, PRIORITY based on tier (Must for Tier 1, Should for Tier 2, Could for Tier 3)
- Ensure complete coverage of: multi-level subcommands, value arity specifications, delimiter-separated values, subcommand aliases, and any other gaps identified in current requirements vs MVP feature list

### Task 1.2 – Create New Architecture Decision Records - Agent_Documentation
**Objective:** Document architectural decisions for new technical approaches.
**Output:** Five new ADR files (0006-0010) in docs/adr/ following MADR template.
**Guidance:** **Depends on: Task 1.1 Output**. Follow docs/adr/template.md exactly. ADRs should reference finalized requirement UIDs from Task 1.1 when documenting decisions affecting specific requirements. Number ADRs sequentially starting from 0006. Topics: (1) Generic string abstraction, (2) Lexer+parser architecture, (3) Vaton library integration, (4) Generic type system approach, (5) Functional library for result types.

1. Create ADR-0006 for generic string abstraction: document decision to use generic signature package (Generic_Strings pattern) allowing user-chosen string types (Standard String UTF-8 initially), with rationale about SPARK compatibility and flexibility for VSS/UXStrings later
2. Create ADR-0007 for lexer+parser architecture: document decision to separate lexical analysis from parsing (inspired by Clap's clap_lex and optparse-applicative's parser-as-data), with rationale about SPARK verification benefits and maintainability
3. Create ADR-0008 for Vaton library integration: document decision to use Vaton for formally verified ASCII-to-number conversion, with rationale about AoRTE requirement and SPARK Gold compatibility
4. Create ADR-0009 for generic type system approach: document decision to generalize Constrained.Integers pattern to Floats, Fixed_Point, Enumerations, Modular, with rationale about type safety and user custom type support
5. Create ADR-0010 for functional library adoption: document decision to use functional library for result types (success/failure) to achieve AoRTE without exceptions, with rationale about SPARK compatibility and error handling philosophy

### Task 1.3 – Update Architecture Documentation (arc42) - Agent_Documentation
**Objective:** Update arc42 documentation to reflect modular structure and technical decisions.
**Output:** Updated docs/architecture/ sections (System Context, Building Blocks, Runtime View, Deployment View).
**Guidance:** **Depends on: Task 1.1 Output** and **Task 1.2 Output**. Reference finalized requirements from Task 1.1 and architectural decisions from Task 1.2 ADRs for technical consistency. Document modular structure (libs/cli/ MVP focus, future libs/), package hierarchy (Aclida.CLI.* public, Aclida.CLI.Internal.* implementation), layer architecture (Foundation → Parsing → Type System → CLI Features → UX), SPARK verification boundaries (Gold for core, Silver for features).

1. Update System Context (arc42 Section 3): describe Aclida's position in the Ada CLI ecosystem, relationship to reference frameworks (Clap, Cobra, etc.), and external dependencies (Vaton, functional, distance libraries)
2. Update Building Blocks (arc42 Section 5): document modular structure (libs/cli/ as MVP focus, future libs/prompts/, libs/console/, libs/progress/), internal package hierarchy (Aclida.CLI.* public API, Aclida.CLI.Internal.* implementation), layer architecture (Foundation → Parsing → Type System → CLI Features → UX)
3. Update Runtime View (arc42 Section 6): describe command parsing flow (lexer → parser → type conversion → validation → execution), SPARK verification boundaries (Gold for core parsing/types, Silver for features), error handling flow using result types
4. Update Deployment View (arc42 Section 7): describe Alire package structure (separate alire.toml per lib component), build system integration (alr build, alr exec -- gnatprove), dependency pinning for internal crates

### Task 1.4 – Update Project Status Documentation - Agent_Documentation
**Objective:** Synchronize STATUS.md with current project state and MVP scope.
**Output:** Updated STATUS.md reflecting December 24, 2025 date and Implementation Plan phases.
**Guidance:** Remove outdated timeline commitments (Q1/Q2/Q3/Q4 2025 targets) per user requirement: "no time pressure or deadline for MVP". Update phase breakdown to match Implementation Plan structure. Revise feature lists to reflect expanded MVP scope from updated requirements.

- Update "Last updated" date to December 24, 2025, revise outdated timeline references (Q1/Q2/Q3/Q4 2025) to reflect current state without specific future deadlines (per user: "no time pressure")
- Update feature lists and requirement counts to reflect expanded MVP scope (Tier 1 + selected Tier 2/3 features documented in updated StrictDoc requirements)
- Revise phase breakdown to align with Implementation Plan phases (Documentation Foundation, Foundation Layer, Parsing Infrastructure, Type System & Validation, CLI Features, UX Features, Testing & Examples, SPARK Verification & Documentation)

## Phase 2: Foundation Layer

### Task 2.1 – Implement Generic String Abstraction Package - Agent_Foundation
**Objective:** Create SPARK-compatible generic string abstraction for all Aclida libraries (shared infrastructure).
**Output:** Aclida.Strings generic package in common/ directory, Standard_Strings instantiation, unit tests.
**Guidance:** Base implementation on existing/genstring/src/generic_strings.ads pattern. All Aclida library operations must use this abstraction (not direct String usage). Priority: Standard String with UTF-8 support. Located in ./common/ directory (shared by cli, prompts, console, progress libs). Follow Ada style guide: Pascal_Case naming, comprehensive package headers, SPARK_Mode enabled, full parameter names (String_Type, Character_Type not Str_Type, Char_Type).

1. Create Aclida.Strings generic signature package in common/ directory based on existing/genstring/src/generic_strings.ads pattern, with formal parameters String_Type, Character_Type (full names per style guide), and required operations (Length, Is_Empty, Element, Concat_Strings, Concat_String_Character, Concat_Character_String, equality/comparison operators), following Ada style guide (Pascal_Case, comprehensive package header, SPARK_Mode enabled)
2. Create Aclida.Strings.Standard instantiation package for Standard String with UTF-8 support, providing all formal parameters using Standard.String operations, ensuring SPARK compatibility, located in common/ directory
3. Write unit tests in tests/ directory verifying string operations (length, concatenation, comparison, element access) using the Standard_Strings instantiation, ensuring >80% coverage target for non-provable operations

### Task 2.2 – Integrate Functional Library and Result Types - Agent_Foundation
**Objective:** Integrate functional library for AoRTE-compliant error handling (shared infrastructure).
**Output:** Functional library dependency added, Aclida.Results wrapper package in common/, integration tests.
**Guidance:** **Depends on: Task 2.1 Output**. Use functional library (https://github.com/abitofhelp/functional) for result types (success/failure pattern) to achieve AoRTE (Absence of Run-Time Errors) without exceptions per user requirement. Result error messages use Aclida.Strings from Task 2.1. Located in ./common/ directory (shared infrastructure). Follow Ada style guide. Ensure SPARK compatibility.

1. Add functional library dependency using `alr with functional` in root or libs/cli/ directory (where alire.toml exists), verify dependency resolution completes successfully
2. Create Aclida.Results package in common/ directory wrapping functional library result types, providing Aclida-specific result constructors (Success, Failure) and pattern matching operations (Is_Success, Get_Value, Get_Error), following Ada style guide and SPARK_Mode compatibility, using Aclida.Strings from Task 2.1 for error messages
3. Write unit tests demonstrating result type usage patterns (success path, failure path, error message handling, pattern matching), ensuring integration with functional library works correctly

### Task 2.3 – Implement Generic Type System Base - Agent_Foundation
**Objective:** Establish generic type system architecture for constrained types (CLI-specific in libs/cli/).
**Output:** Aclida.CLI.Types base package, Constrained.Integers generic, tests demonstrating extensibility.
**Guidance:** **Depends on: Task 2.2 Output** and **Task 2.4 Output**. Design extensible architecture supporting Integers (immediate), Floats, Fixed_Point, Enumerations, Modular types (future). Base pattern on existing/aclida-ai-tests/src/aclida-arguments-constrained-integers.ads. Type validation returns Aclida.Results from Task 2.2. Value storage uses SPARKlib Vectors from Task 2.4. Located in libs/cli/src/ (CLI-specific). Note dependency on Vaton (Phase 3) for number conversion - defer integration if needed. Follow Ada style guide.

1. Design type system architecture in Aclida.CLI.Types base package (libs/cli/src/): define common abstractions for all constrained types (validation interfaces, result type integration using Aclida.Results, value access patterns), ensuring extensibility to Floats, Fixed_Point, Enumerations, Modular types, document architecture in package header per Ada style guide
2. Create base type abstraction package defining generic interfaces for type validation (Type_Validator access function pattern), value conversion (using Vaton for number types - note dependency on Phase 3), and value storage (using SPARKlib Vectors)
3. Implement Aclida.CLI.Types.Constrained.Integers generic package based on existing/aclida-ai-tests/src/aclida-arguments-constrained-integers.ads pattern, with generic formal `type T is range <>`, Create_Argument/Create_Option functions, Get_Value/Get_Values retrievers, Add_Validator procedure, following Ada style guide
4. Write unit tests demonstrating Integers generic instantiation with custom range type (e.g., `type Port is range 0 .. 65535`), validation (range checks, custom validators), value retrieval, ensuring pattern is extensible for future Float/Fixed_Point implementations

### Task 2.4 – Setup SPARKlib Containers Integration - Agent_Foundation
**Objective:** Integrate SPARKlib for formally proven containers (shared infrastructure).
**Output:** Aclida.Containers wrapper package in common/, vector operation tests with SPARK verification.
**Guidance:** SPARKlib provided by gnatprove dependency (already in project per Context Synthesis). Create convenient wrappers for SPARKlib.Containers.Vectors. Located in ./common/ directory (shared by all Aclida libraries). SPARK verification target: Gold level for container operations (defer complex proofs to Phase 8 if needed). Follow Ada style guide.

- Verify that gnatprove Alire dependency (already in dependencies per Context Synthesis) provides access to SPARKlib.Containers.Vectors, check imports compile correctly
- Create Aclida.Containers package hierarchy in common/ directory wrapping SPARKlib.Containers.Vectors for common use cases (String vectors, Integer vectors, etc.), configuring SPARK_Mode and providing project-specific instantiations, following Ada style guide
- Implement convenience functions for vector operations (Create, Append, Get_Element, Length, Clear) ensuring SPARK compatibility and proof obligations are satisfiable
- Write unit tests demonstrating vector usage (append, access, iteration) with SPARK verification enabled, ensuring operations meet SPARK Gold level (defer to Phase 8 if proofs are complex)

## Phase 3: Parsing Infrastructure

### Task 3.1 – Research and Integrate Vaton Library - Agent_Parsing
**Objective:** Integrate Vaton for formally verified ASCII-to-number conversion (shared infrastructure).
**Output:** Vaton dependency added, Aclida.Conversion wrapper package in common/, number conversion tests.
**Guidance:** Vaton library (https://github.com/mhatzl/vaton) never used before - requires ad-hoc research delegation. Vaton provides formally verified ASCII-to-number conversion without runtime errors, essential for AoRTE requirement. Located in ./common/ directory (shared infrastructure). Wrapper uses Aclida.Results from Task 2.2 and Aclida.Strings from Task 2.1. Follow Ada style guide. SPARK compatibility required.

1. Ad-Hoc Delegation – Vaton API Research (ref: .claude/commands/apm-7-delegate-research.md): Investigate Vaton library API (https://github.com/mhatzl/vaton), determine conversion functions for Integer/Float/Fixed_Point types, identify SPARK proof requirements, document API usage patterns and integration approach
2. Add Vaton library dependency using `alr with vaton` in root or libs/cli/ directory, verify dependency resolution and that Vaton packages are accessible
3. Create Aclida.Conversion package in common/ directory wrapping Vaton conversion functions, providing type-safe interfaces for String-to-Integer, String-to-Float, String-to-Fixed_Point conversions returning Aclida.Results (success with value, failure with error message using Aclida.Strings), following Ada style guide and SPARK_Mode
4. Write unit tests demonstrating number conversions for various cases (valid integers, floats, invalid input, boundary values, error handling), ensuring SPARK compatibility and integration with Aclida.Results from Task 2.2

### Task 3.2 – Implement Lexer (Tokenization) - Agent_Parsing
**Objective:** Implement lexical analyzer for command-line input tokenization (CLI-specific in libs/cli/).
**Output:** Aclida.CLI.Parsing.Lexer package, token types, lexer state machine with SPARK annotations, unit tests.
**Guidance:** Inspired by Clap's clap_lex for lexical separation pattern. Lexer produces token stream consumed by parser (Task 3.3). SPARK Gold verification target (Task 3.4 validates). Support POSIX/GNU syntax (-f, --flag, --option=value, --delimiter, delimiter-separated values per MVP). Use Aclida.Strings (Task 2.1) and Aclida.Containers (Task 2.4). Located in libs/cli/src/. Follow Ada style guide. Reference existing/frameworks/ for Clap patterns.

1. Define token types in Aclida.CLI.Parsing.Tokens package (libs/cli/src/): create Token_Kind enumeration (Argument, Short_Option, Long_Option, Option_Value, Flag, Delimiter, etc.), Token record type with kind and value fields (using Aclida.Strings from Task 2.1), Token_Vector using Aclida.Containers (SPARKlib Vectors) from Task 2.4, following Ada style guide with comprehensive documentation
2. Implement lexer state machine in Aclida.CLI.Parsing.Lexer package: process input string character-by-character, recognize POSIX/GNU syntax (-f, --flag, --option=value, -- delimiter, positional arguments), build token vector, handle edge cases (quoted arguments, escaped characters, delimiter-separated values per MVP requirements), referencing existing/frameworks/ for Clap clap_lex patterns
3. Add SPARK annotations for Gold level verification: preconditions for Tokenize function (valid input), postconditions (valid token sequence, no runtime errors), loop invariants if needed for character processing loops, defer complex proof obligations with compilation unit comments if necessary per user guidance (track deferred proofs for Phase 8)
4. Write comprehensive unit tests covering: simple arguments, short/long options, option values (= syntax and space-separated), flags, -- delimiter forcing argument interpretation, edge cases (empty input, special characters, quoted strings), ensuring lexer produces correct token sequences

### Task 3.3 – Implement Parser (AST Construction) - Agent_Parsing
**Objective:** Implement parser for AST construction from token streams.
**Output:** Aclida.CLI.Parsing.AST package (AST types), Aclida.CLI.Parsing.Parser package (parsing logic), unit tests.
**Guidance:** **Depends on: Task 3.2 Output**. Inspired by optparse-applicative's parser-as-data approach (Haskell patterns closer to SPARK, may be easier to prove per user insight). Parser consumes tokens from Task 3.2 lexer. SPARK Gold verification target (Task 3.4 validates). Support hierarchical subcommands, options at different levels, positional arguments. Use SPARKlib Vectors (Task 2.4). Follow Ada style guide. Reference existing/frameworks/ for optparse-applicative patterns.

1. Design AST node types in Aclida.CLI.Parsing.AST package: define Command_Node (with subcommands, arguments, options), Argument_Node, Option_Node (short/long, with values), Flag_Node, AST tree structure using SPARKlib containers, following Ada style guide with comprehensive documentation
2. Implement core parsing logic in Aclida.CLI.Parsing.Parser package: consume token vectors from Task 3.2 lexer, build AST by recognizing command structure, handle hierarchical subcommands, associate options/flags with correct command levels, process positional arguments, referencing existing/frameworks/ for optparse-applicative parser-as-data patterns
3. Implement parser composition/combinators if applicable from optparse-applicative approach: modular parser components that can be combined (argument parser, option parser, command parser), enabling flexible parsing strategies and maintaining SPARK compatibility
4. Add SPARK annotations for Gold level verification: preconditions for Parse function (valid token stream), postconditions (valid AST structure, no runtime errors), invariants for tree construction, defer complex proof obligations with compilation unit comments if necessary (track deferred proofs for Phase 8)
5. Write comprehensive unit tests covering: simple command parsing, nested subcommands, options at different command levels, positional arguments with options, -- delimiter handling, edge cases (empty command, unknown tokens per strict mode default), ensuring parser produces correct AST from lexer tokens

### Task 3.4 – SPARK Gold Verification for Parsing Core - Agent_Parsing
**Objective:** Achieve SPARK Gold level verification for parsing core modules.
**Output:** SPARK proof execution results, deferred proof documentation, verification report.
**Guidance:** **Depends on: Task 3.2 Output** and **Task 3.3 Output**. Critical milestone for SPARK Gold target (ADR-0003). Per user: SPARK verification at specific milestones, not blocking for MVP if proofs are complex - track deferred proofs in compilation unit comments. Verification command: `alr exec -- gnatprove --mode=gold --report=all -P <gpr file>`. Focus on core safety: no runtime errors, valid structures. Iterative refinement allowed.

1. Run SPARK Gold level verification: execute `alr exec -- gnatprove --mode=gold --report=all -P <gpr file for libs/cli>` for parsing core modules (Aclida.CLI.Parsing.Lexer, Aclida.CLI.Parsing.Parser, Aclida.CLI.Parsing.AST, Aclida.CLI.Parsing.Tokens), capture proof results and identify failing obligations
2. Iteratively refine proofs: add loop invariants, preconditions, postconditions, assertions to help prover discharge obligations, re-run gnatprove after each refinement, focus on critical safety properties (no runtime errors, valid token/AST structures), referencing existing/frameworks/ for optparse-applicative patterns that may guide provable designs
3. Document deferred proofs: for obligations that cannot be proven within reasonable effort (per user: "not blocking for MVP, implement with SPARK-mode in mind"), add compilation unit level comments tracking deferred proofs (e.g., "-- SPARK Proof Deferred: Complex loop invariant for character escaping, works but not yet proven"), ensure code compiles and functions correctly even with deferred proofs
4. Generate verification report: summarize proof results (proven obligations, deferred obligations, SPARK Gold status), document remaining work for Phase 8 final verification pass, confirm parsing core is functionally correct and SPARK-mode compatible even if some proofs are deferred

## Phase 4: Type System & Validation

### Task 4.1 – Extend Generic Type System (Floats, Fixed_Point, Enumerations, Modular) - Agent_TypeSystem
**Objective:** Complete generic type system for all Ada numeric and enumeration types.
**Output:** Constrained.Floats, Constrained.Fixed_Point, Constrained.Enumerations, Constrained.Modular generic packages with tests.
**Guidance:** **Depends on: Task 3.1 Output by Agent_Parsing** (Vaton conversion) and **Task 2.2 Output by Agent_Foundation** (result types). Extend pattern from Task 2.3 Constrained.Integers. Each type category requires distinct generic formal parameters and conversion logic. Use Vaton from Task 3.1 for number conversion. Return result types for all conversions. Follow Ada style guide. Test with custom user types.

1. Implement Aclida.CLI.Foundation.Types.Constrained.Floats generic package with formal `type T is digits <>`, Create_Argument/Create_Option/Get_Value functions, Vaton float conversion integration, validation support, tests with custom float types (e.g., `type Temperature is digits 6 range -273.15 .. 1_000_000.0`)
2. Implement Aclida.CLI.Foundation.Types.Constrained.Fixed_Point generic package with formal `type T is delta <>`, similar API, Vaton fixed-point conversion, tests with monetary types (e.g., `type Currency is delta 0.01 digits 10`)
3. Implement Aclida.CLI.Foundation.Types.Constrained.Enumerations generic package with formal `type T is (<>)`, string-to-enum conversion (case-insensitive matching), enum validation, tests with custom enums (e.g., `type Log_Level is (Debug, Info, Warning, Error)`)
4. Implement Aclida.CLI.Foundation.Types.Constrained.Modular generic package with formal `type T is mod <>`, Vaton modular conversion, tests with modular types (e.g., `type Hash is mod 2**32`)

### Task 4.2 – Implement Validation Framework - Agent_TypeSystem
**Objective:** Create comprehensive validation infrastructure for arguments and options.
**Output:** Aclida.CLI.Validation package with type-based, custom, and relationship validators.
**Guidance:** **Depends on: Task 4.1 Output**. Support type-based validation (Ada constraints), custom validators (user-defined functions), relationship validation (mutually exclusive options, dependent options, conditional requirements per FUNC-VAL-003). Use result types from Task 2.2 for validation outcomes. Follow Ada style guide. SPARK Silver level target (defer complex relationship proofs if needed).

1. Create Aclida.CLI.Validation base package defining validator interfaces: Validator_Function access type returning result types (success/failure with error), Validation_Result type, validator attachment mechanism for arguments/options
2. Implement type-based validation using Ada's type system: leverage numeric ranges, enum constraints, string patterns (regex if needed for email/URL per FUNC-VAL-001), generate validation errors for constraint violations
3. Implement custom validator support: Allow_Validator procedure for adding user-defined validation functions to arguments/options, validator chaining for multiple validation rules, aggregate validation results
4. Implement relationship validators: Mutually_Exclusive groups (options cannot coexist), Requires relationships (option A requires option B), Conditional_Requirements (option A required only if option B present), tests demonstrating all relationship types

### Task 4.3 – Integrate Distance Library for Typo Suggestions - Agent_TypeSystem
**Objective:** Implement did-you-mean suggestions for misspelled commands and options.
**Output:** Distance library dependency, Aclida.CLI.Suggestions wrapper, typo suggestion tests.
**Guidance:** Use distance library from Alire for Levenshtein/Jaro-Winkler algorithms per user requirement. Levenshtein distance of 2-3 per FUNC-VAL-004. Integrate with error messages (Task 6.3 will consume suggestions for error formatting). Use string abstraction from Task 2.1. Follow Ada style guide. SPARK Silver level acceptable.

- Add distance library dependency using `alr with distance`, verify access to Levenshtein/Jaro-Winkler functions
- Create Aclida.CLI.Suggestions package wrapping distance library: Suggest_Command function comparing input against valid command names (Levenshtein distance ≤ 3), Suggest_Option function for flags/options, return top 3 suggestions, use string abstraction from Task 2.1
- Write unit tests with misspelled commands/options (e.g., "comit" → suggest "commit", "--verbos" → suggest "--verbose"), verify distance threshold works correctly, test edge cases (no close matches, multiple equidistant matches)

### Task 4.4 – Implement Value Arity and Delimiter Support - Agent_TypeSystem
**Objective:** Support value arity specifications and delimiter-separated values (MVP Tier 3).
**Output:** Arity specification API, arity validation logic, delimiter parsing support.
**Guidance:** **Depends on: Task 4.2 Output**. Value arity from FUNC-PARSE-003: exact count, minimum count, maximum count, range constraints. Delimiter-separated values from MVP Tier 3: parse comma/colon-separated values into multiple values. Arity validation uses validation framework from Task 4.2. Follow Ada style guide.

1. Create arity specification API in Aclida.CLI.Arity package: Arity type with variants (Exactly N, At_Least N, At_Most N, Range N..M), arity constraints for arguments/options, following Ada style guide
2. Implement arity validation logic: validate argument/option value counts against arity specifications during parsing (integrate with parser from Task 3.3), generate validation errors for arity violations (e.g., "expected exactly 2 values, got 3"), use validation framework from Task 4.2
3. Implement delimiter-separated value parsing: Delimiter_Spec type specifying delimiter character (comma, colon, semicolon, custom), parse single string value into multiple values using delimiter, integrate with lexer/parser (Task 3.2/3.3), tests with various delimiters and value types

## Phase 5: CLI Features

### Task 5.1 – Implement Command Structure & Subcommands - Agent_CLI
**Objective:** Create hierarchical command system with multi-level nesting.
**Output:** Aclida.CLI.Command package, subcommand support, command hierarchy management.
**Guidance:** **Depends on: Task 3.3 Output by Agent_Parsing** (parser provides AST). Support unlimited nesting depth per FUNC-CMD-001. Commands contain subcommands, arguments, options, flags. Reference Cobra for hierarchical patterns (existing/frameworks/). Use SPARKlib containers (Task 2.4). Follow Ada style guide.

1. Create Aclida.CLI.Command package defining Command type with subcommands vector, arguments/options collections, command metadata (name, description, aliases), parent/child relationships for hierarchy, using SPARKlib containers
2. Implement subcommand registration API: Add_Subcommand procedure building command tree, Get_Subcommand function navigating hierarchy, support unlimited nesting depth, validate no circular dependencies
3. Implement command resolution logic: resolve command path from AST (e.g., "app cmd1 subcmd2"), match command names at each level, handle unknown subcommands (strict mode error), integrate with parser AST from Task 3.3
4. Write unit tests covering: simple commands, nested subcommands (2-3 levels deep), command navigation, subcommand resolution from parsed input, error cases (unknown subcommand)

### Task 5.2 – Implement Aliases, Flags, and Advanced Options - Agent_CLI
**Objective:** Support command/option aliases, version flag, negatable flags, multiple values, hidden options, global flags.
**Output:** Alias system, flag handling, global flag propagation.
**Guidance:** MVP features: command aliases (FUNC-CMD-002), option aliases (Task 1.1 requirements), version flag, negatable flags (--no-flag), multiple values, hidden options, global/persistent flags (FUNC-PARSE-008 chain access). Follow Ada style guide.

1. Implement alias support: command aliases (multiple names for same command per FUNC-CMD-002), option aliases (short/long forms -v/--verbose, plus additional aliases), alias resolution during command/option lookup, tests with alias variations
2. Implement special flags: version flag (--version, auto-generated from project metadata), help flag (--help, integrated with Task 6.1 help generation), negatable flags (--flag/--no-flag toggle pattern), flag storage and access
3. Implement multiple values support: options/arguments accepting multiple values (e.g., --file f1.txt --file f2.txt, or positional args accepting variadic input per FUNC-PARSE-003), value aggregation, integration with type system (Task 4.1) and arity (Task 4.4)
4. Implement global/persistent flags and hidden options: global flags propagated to all subcommands (FUNC-PARSE-008 option access methods: Get_Option, Get_Local_Option, Get_Parent_Option, Get_Root_Option, Get_Option_Chain), hidden options not shown in help but still functional, tests demonstrating flag inheritance and option access levels

### Task 5.3 – Implement Execution Model, Hooks, and Middleware - Agent_CLI
**Objective:** Create command execution system with lifecycle hooks and middleware.
**Output:** Execution engine, pre/post-run hooks, middleware support.
**Guidance:** FUNC-CMD-004 (hooks), FUNC-CMD-005 (middleware). Command handlers receive context with parsed values. Hooks for cross-cutting concerns (logging, auth). Middleware intercepts execution. Follow Ada style guide.

1. Create execution context: Aclida.CLI.Context type containing parsed command, arguments, options, values, execution state, context access functions for handlers (Get_Argument, Get_Option, Get_Flag), using result types for safe access
2. Implement command handler system: Handler_Procedure access type signature receiving Context, Attach_Handler to commands, Execute_Command procedure invoking handler with context, error handling via result types
3. Implement lifecycle hooks: Pre_Run_Hook and Post_Run_Hook procedures for each command (FUNC-CMD-004), hook execution before/after handler, hook chaining for multiple hooks, use cases: validation, logging, cleanup, tests demonstrating hook execution order
4. Implement middleware support: Middleware_Procedure type for intercepting execution (FUNC-CMD-005), middleware registration (global or per-command), middleware chain execution wrapping handler, use cases: authentication, telemetry, request logging, tests with middleware combinations

### Task 5.4 – Implement Direct Mode and Hybrid Mode - Agent_CLI
**Objective:** Support applications without explicit subcommands (direct mode) and hybrid approaches.
**Output:** Direct mode execution, hybrid mode (root arguments + subcommands).
**Guidance:** FUNC-CMD-006 (direct mode), FUNC-CMD-007 (hybrid mode). Direct mode: root command processes arguments/options without subcommands. Hybrid mode: root can have both its own arguments AND subcommands. Ambiguity resolution per FUNC-PARSE-006. Follow Ada style guide.

1. Implement direct mode support: root command with arguments/options but no subcommands (FUNC-CMD-006), direct execution of root handler without subcommand resolution, validation that direct mode commands don't have subcommands, tests with direct mode applications (simple CLI tools)
2. Implement hybrid mode support: root command with both arguments/options AND subcommands (FUNC-CMD-007), ambiguity resolution (prioritize subcommands over positional arguments per FUNC-PARSE-006, -- delimiter forces argument interpretation), tests demonstrating hybrid mode scenarios
3. Implement conflict resolution: Handle cases where input could be subcommand or argument, apply default resolution strategy (subcommands first), respect -- delimiter, generate clear errors for ambiguous cases, tests covering edge cases

## Phase 6: User Experience Features

### Task 6.1 – Implement Help Generation System - Agent_UX
**Objective:** Auto-generate help text in multiple formats (terminal, man pages, markdown).
**Output:** Aclida.CLI.Help package, help formatters for terminal/man/markdown.
**Guidance:** **Depends on: Task 5.1 Output by Agent_CLI** (command structure provides metadata). FUNC-HELP-001 (auto-help), FUNC-HELP-002 (multi-format), FUNC-HELP-003 (usage examples), FUNC-HELP-004 (custom templates). Generate from command structure: usage, arguments, options, subcommands, examples. Follow Ada style guide.

1. Create help text generator: Aclida.CLI.Help.Generator package extracting metadata from command hierarchy (Task 5.1), build help sections (Synopsis, Usage, Arguments, Options, Subcommands, Examples), format text for terminal display (width wrapping, indentation), tests with various command structures
2. Implement multi-format export: Terminal_Formatter (plain text, ANSI colors optional), Man_Page_Formatter (ROFF format per FUNC-HELP-002), Markdown_Formatter (for documentation sites), format selection API, tests verifying format correctness for each output type
3. Implement usage examples support: Add_Example procedure for commands (FUNC-HELP-003), example storage (description, command line), example rendering in help output, tests demonstrating example display
4. Implement custom template support: Template_Customization API allowing override of help layout (FUNC-HELP-004 "could" priority - implement basic version), default template for standard help, custom section ordering, tests with template variations

### Task 6.2 – Implement Error Message System - Agent_UX
**Objective:** Create comprehensive error messages with contextual information and suggestions.
**Output:** Aclida.CLI.Errors package with error formatting and suggestion integration.
**Guidance:** **Depends on: Task 4.3 Output by Agent_TypeSystem** (typo suggestions). FUNC-VAL-005 (error messages). Errors include: context (which command, argument, option), actionable suggestions (did-you-mean from Task 4.3, usage hints), custom message support. Use result types from Task 2.2. Follow Ada style guide.

1. Create error type system: Aclida.CLI.Errors package defining error categories (Parsing_Error, Validation_Error, Unknown_Command, Unknown_Option, Missing_Required, Arity_Mismatch, etc.), Error record with category, message, context (command path, argument name), suggestion field
2. Implement error formatting: Format_Error function generating user-friendly error messages with context (e.g., "Error in command 'git commit': Missing required option --message"), include suggestions from Task 4.3 typo system (did-you-mean), include usage hints where applicable, colorized output optional (ANSI colors), tests with various error types
3. Integrate validation errors: Connect validation framework (Task 4.2) errors to error system, format constraint violation messages (e.g., "Argument 'port': value 70000 exceeds maximum 65535"), custom validator error messages, tests demonstrating validation error formatting
4. Implement custom error message support: Allow_Custom_Error_Message API for overriding default messages per FUNC-VAL-005, custom message templates, message formatting with placeholders (argument name, value, etc.), tests with custom messages

## Phase 7: Testing & Examples

### Task 7.1 – Implement Integration Test Suite - Agent_CLI
**Objective:** Create comprehensive integration tests validating end-to-end functionality.
**Output:** Integration test suite covering all MVP features, >80% coverage for non-provable code.
**Guidance:** Test complete workflows: parsing → validation → execution. Cover MVP feature matrix (Tier 1 + selected Tier 2/3). Integration tests complement unit tests from all phases. Use AUnit or similar testing framework. Follow Ada style guide. Coverage target: >80% per user requirement.

1. Create integration test framework: Setup test harness for CLI applications, test utilities for simulating command-line input, assertion helpers for validating command execution results, test fixture management
2. Implement feature integration tests: Test suites for each MVP feature category (command structure, subcommands, arguments/options, validation, flags, aliases, help, completion, errors, env/config), end-to-end workflows (parse input → validate → execute → verify output), tests combining multiple features
3. Implement test coverage analysis: Configure coverage tools (gcov, gnatcoverage), run coverage analysis with `gnatcoverage` or similar, verify >80% coverage target for non-provable code per user requirement, identify coverage gaps and add tests
4. Create regression test suite: Tests for bug fixes, tests for edge cases discovered during development, continuous regression testing setup, documentation of test scenarios

### Task 7.2 – Create Example Applications (Aggregate Project) - Agent_CLI
**Objective:** Build example applications demonstrating MVP features (aggregate project with sub-crates).
**Output:** examples/ directory as Alire aggregate project with multiple example sub-crates.
**Guidance:** **Depends on: Task 5.4 Output** (CLI features complete) and **Task 6.2 Output by Agent_UX** (UX features complete - examples demonstrate complete feature set). Per user requirement: examples/ should be aggregate project with sub-crates for each use case, both minimal demos and real-world examples. Examples serve as acceptance tests. Follow Ada style guide. Reference README examples.

1. Create aggregate project structure: Setup examples/ as Alire aggregate root with alire.toml listing crate subdirectories, create sub-crates for each example category (hello_world, subcommands_demo, validation_demo, git_like_app, etc.), configure dependencies to aclida_cli (pinned to parent libs/cli), follow Alire aggregate project best practices
2. Implement minimal demonstration examples: hello_world (simple argument), flags_demo (boolean flags), options_demo (value options), positional_args_demo (positional arguments), each demonstrating single feature clearly, comprehensive comments explaining usage
3. Implement intermediate examples: subcommands_app (multi-level subcommands), validation_app (type validation, custom validators), help_demo (custom help, examples section), completion_app (shell completion generation), each combining 2-3 related features
4. Implement real-world example applications: git_like_app (complex subcommand hierarchy like git: clone, commit, push with options), package_manager_app (install, update, remove commands with dependencies), monitoring_tool (daemon with config file, env vars, various output formats), demonstrating production-like usage of all MVP features
5. Create examples documentation: README.md in examples/ explaining how to build and run each example, expected output for each example, feature matrix showing which features each example demonstrates, examples serve as acceptance tests per user requirement

### Task 7.3 – Implement Test Coverage Reporting - Agent_CLI
**Objective:** Generate comprehensive test coverage reports.
**Output:** Coverage reports (HTML, text), coverage badge, coverage analysis.
**Guidance:** Use gnatcoverage or gcov. Coverage target: >80% for non-provable code. Report should identify uncovered lines, branches. Integrate with CI if applicable. Follow Ada style guide.

1. Configure coverage tooling: Setup gnatcoverage or gcov in build system, configure coverage instrumentation, create coverage run scripts (alr exec -- gnatcoverage or similar), establish coverage baseline
2. Generate coverage reports: Run test suite with coverage enabled, generate HTML coverage reports (line/branch coverage), generate text summary reports, identify uncovered code sections
3. Analyze coverage results: Verify >80% coverage target met for non-provable code (excluding SPARK-proven modules where applicable), identify critical uncovered paths, add tests for uncovered scenarios, document coverage exclusions (unreachable code, SPARK-proven sections)
4. Create coverage documentation: Coverage summary in test documentation, coverage badge for README (if >80%), coverage improvement recommendations, integrate coverage into development workflow

## Phase 7.5: API Refactoring & Ergonomics

### Task 7.5.1 – Extend Strings Package - Agent_Foundation
**Objective:** Complete the `Aclida.Strings` generic signature with all required operations.
**Output:** Extended `Aclida.Strings` with full operation set, `String_Types` re-export package, updated `Standard_String_Operations`.
**Guidance:** Reference `existing/aclida-ai-tests/src/aclida-strings.ads` for complete API. Add operations required by framework features (Hash for containers, Slice/Index for parsing, case conversion for matching, etc.). Create `String_Types` package for convenient re-export. Follow Ada style guide.

1. Add Hash operation: `Hash(Key) -> Hash_Type` for use with hashed containers (required for command/argument lookup maps)
2. Add Slice and Index operations: `Slice(Source, Low, High) -> String_Type`, `Index(Source, Pattern) -> Natural`, `Index_Latin_1(Source, Pattern : String) -> Natural` for substring operations
3. Add case conversion: `To_Lower(Source) -> String_Type`, `To_Upper(Source) -> String_Type` for case-insensitive matching
4. Add prefix/suffix checking: `Starts_With(Source, Prefix) -> Boolean`, `Starts_With_Latin_1(Source, Prefix : String) -> Boolean`, `Ends_With(Source, Suffix) -> Boolean`
5. Add utility operations: `Trim(Source) -> String_Type`, `From_Character(C) -> String_Type`
6. Add conversion operations: `To_String_Type(String) -> String_Type`, `To_Latin_1(String_Type) -> String` for Latin-1/UTF-8 interop
7. Add Latin-1 concatenation: `Concat_String_Latin_1(String_Type, String) -> String_Type`, `Concat_Latin_1_String(String, String_Type) -> String_Type`
8. Create `Aclida.String_Types` package that re-exports from `Standard_Strings` (or chosen backend), providing convenient access to `String_Type`, `Empty_String`, and all operations
9. Update `Standard_String_Operations` with implementations for all new operations

### Task 7.5.2 – Refactor Argument Types with Abstract Base - Agent_TypeSystem
**Objective:** Create polymorphic argument type hierarchy with abstract base for all argument types.
**Output:** `Abstract_Argument` base type, refactored `Argument`/`Option`/`Flag` hierarchy, polymorphic `Typed_Argument`/`Typed_Option`.
**Guidance:** **Depends on: Task 7.5.1 Output**. Reference `existing/aclida-ai-tests/src/aclida-arguments.ads` and `aclida-arguments-typed.ads` for hierarchy design. Enable `Add_Argument(Command, Argument_Access)` to work with any argument type. Add dispatching `Get_Allowed_Values_Description` and `Get_Default_Value_As_String` for automatic help generation.

1. Create `Aclida.CLI.Arguments` package with `Abstract_Argument` abstract tagged type defining common interface: `Get_Name`, `Get_Description`, `Is_Required`, `Is_Variadic`, `Get_Arity`, `Is_Set` (abstract), `Add_Value_From_String` (abstract), `Reset` (abstract), `Validate` (abstract)
2. Add dispatching primitives for help generation: `Get_Allowed_Values_Description` returns type-specific allowed values (e.g., "1..65535" for integers, "red|green|blue" for enums), `Get_Default_Value_As_String` returns default value as string
3. Create `Argument` type extending `Abstract_Argument` for positional arguments with string value storage
4. Create `Option` type extending `Argument` for named options with short/long name support
5. Create `Flag` type extending `Abstract_Argument` for boolean flags with negation support (`No_Negation`, `Hide_Default_Value` fields)
6. Create `Aclida.CLI.Arguments.Typed` generic package producing `Typed_Argument` and `Typed_Option` that extend base types, with generic formal parameters for `Value_T`, `From_String`, `To_String`, `Allowed_Image`, `Validate_Value`
7. Refactor `Aclida.CLI.Types.Constrained.Integers` to use `Typed` internally, returning `Argument_Access` (polymorphic), remove independent `Integer_Holder` in favor of extending base types
8. Repeat refactoring for `Floats`, `Fixed_Point`, `Enumerations`, `Modular` - all producing polymorphic `Argument_Access`
9. Update tests to verify polymorphism works (can store different argument types in same collection)

### Task 7.5.3 – Implement Root_Command with Built-in Features - Agent_CLI
**Objective:** Create `Root_Command` type with automatic help/version flags and `Run` function.
**Output:** `Aclida.CLI.Commands.Root_Command` package with `New_Root_Command`, `Set_Version`, `Set_Authors`, `Run`.
**Guidance:** **Depends on: Task 7.5.2 Output**. Reference `existing/aclida-ai-tests/src/aclida-commands-root_command.ads`. The `Run` function is the main entry point that handles everything: reads command-line args, invokes lexer/parser, resolves commands, dispatches handlers, formats errors, handles help/version. User code becomes minimal: create root, add subcommands, call `Run`.

1. Create `Aclida.CLI.Commands.Root_Command` package with `Root_Command` type extending base `Command`
2. Implement `New_Root_Command` factory that automatically adds built-in `--help/-h` flag (with `No_Negation => True`, `Hide_Default_Value => True`) and `--version/-V` flag
3. Add metadata support: `Set_Version(Root, Version)`, `Set_Authors(Root, Authors_Array)`, `Add_Author(Root, Author)`, `Get_Version`, `Get_Authors`
4. Add extensible metadata: `Set_Metadata(Root, Key, Value)`, `Get_Metadata(Root, Key)`, `Has_Metadata(Root, Key)` for custom metadata (license, website, etc.)
5. Implement `Run(Root_Cmd) -> Exit_Code` function that: reads `Ada.Command_Line` arguments, checks for `--version` early exit, adds help flags recursively to all subcommands, initializes lookup maps, invokes `Execute` with context, handles exceptions with formatted error messages
6. Override `Generate_Help` for `Root_Command` to include version and authors metadata at top of help text
7. Add `Add_Builtin_Help_Arg_Recursive` procedure that traverses command tree adding help flag to each command (skip if already present or if command is named "help")
8. Write tests covering: version flag output, help flag output, automatic flag addition, metadata display, error handling

### Task 7.5.4 – Add Command Handlers - Agent_CLI
**Objective:** Replace if/elsif command dispatch with handler procedures attached to commands.
**Output:** `Command_Handler` type, handler registration, automatic dispatch during execution.
**Guidance:** **Depends on: Task 7.5.3 Output**. Reference `existing/aclida-ai-tests/src/aclida-commands.ads` for handler pattern. Handlers receive `Execution_Context` with access to parsed arguments, flags, and command metadata. The framework invokes the handler automatically after successful parsing.

1. Define `Command_Handler` access type: `access procedure (Context : in out Execution_Context)` in `Aclida.CLI.Commands`
2. Add `Handler` parameter to `New_Command` factory: `New_Command(Name, Description, Handler => My_Handler'Access)`
3. Enhance `Execution_Context` record with: `Command_Name`, `Exit_Status`, `Command` (access to resolved command), access to parsed arguments via `Get_Argument(Context, Name)`, `Get_Flag(Context, Name)`, `Get_Option(Context, Name)`
4. Modify `Execute` procedure to invoke handler after successful argument parsing: validate all arguments, populate context, call `Command.Handler(Context)` if not null
5. Add hook integration: execute `Pre_Run_Hooks` before handler, execute `Post_Run_Hooks` after handler (existing from Task 5.3)
6. Add help command auto-generation: if `--help` flag is set, print help and skip handler execution
7. Update examples to demonstrate handler pattern instead of if/elsif dispatch
8. Write tests for handler invocation, context access, hook ordering

### Task 7.5.5 – Add ++ Variadic Separator - Agent_Parsing
**Objective:** Support `++` delimiter to mark end of variadic argument values.
**Output:** `Tok_Variadic_Sep` token, parser support for variadic termination, documentation.
**Guidance:** Reference `existing/aclida-ai-tests/src/aclida-lexer.ads` for token definition. The `++` delimiter allows variadic arguments/options at any position by explicitly marking where their values end. Example: `myapp files a b c ++ --output result.txt` means files gets [a, b, c].

1. Add `Tok_Variadic_Sep` to `Token_Kind` enumeration in `Aclida.CLI.Parsing.Tokens` (or Lexer)
2. Update lexer to recognize `++` as variadic separator token (similar to `--` handling)
3. Update `Token_Kind_Image` to return "variadic separator (++)" for the new token
4. Modify parser to consume values for variadic arguments until `++` or end of input
5. Document behavior: `++` terminates the current variadic argument's value collection, allowing subsequent options/arguments
6. Add tests: variadic argument with `++`, variadic option with `++`, multiple variadics separated by `++`, edge cases (no values before `++`, `++` at end)
7. Update help text to show `++` usage when variadic arguments are present

### Task 7.5.6 – Enhance Help Generation - Agent_UX
**Objective:** Auto-generate rich help text from argument metadata using dispatching operations.
**Output:** Enhanced help formatter using polymorphic `Get_Allowed_Values_Description` and `Get_Default_Value_As_String`.
**Guidance:** **Depends on: Task 7.5.2 Output**. Reference `existing/aclida-ai-tests/src/aclida-commands.adb` Generate_Help function. Help should automatically display all relevant metadata without manual formatting.

1. Update `Format_Argument` to use dispatching `Get_Allowed_Values_Description`: displays range for integers (e.g., "1..65535"), enum values for enumerations (e.g., "red|green|blue|yellow"), custom descriptions for other types
2. Update `Format_Argument` to use dispatching `Get_Default_Value_As_String`: displays "[default: value]" when default exists
3. Implement `Get_Arity_Description` function returning human-readable arity: "(optional)", "(required)", "(optional, up to N values)", "(required, 1 or more values)", "(required, exactly N values)", "(required, M to N values)"
4. Update `Format_Option_Or_Flag` for negatable flags: display as `--[no-]verbose` unless `No_Negation` is set, hide default value if `Hide_Default_Value` is set
5. Add deprecation display: show "(DEPRECATED)" suffix for deprecated arguments/commands, include deprecation message if provided
6. Format allowed values on separate line when present: "Allowed values: red, green, blue, yellow"
7. Update tests to verify all automatic metadata display

### Task 7.5.7 – Refactor Examples with Clean API - Agent_CLI
**Objective:** Rewrite all examples to demonstrate ergonomic API usage.
**Output:** Refactored examples using `Root_Command`, handlers, typed arguments, no manual parsing.
**Guidance:** **Depends on: Tasks 7.5.3, 7.5.4, 7.5.5, 7.5.6 Output**. Examples should serve as documentation showing best practices. Remove all manual parsing loops, if/elsif command dispatch, manual help/version flag creation.

1. Refactor `hello_world`: Use `New_Root_Command`, single handler, typed string argument with default
2. Refactor `flags_demo`: Demonstrate flag with negation (`--[no-]verbose`), flag with hidden default, flag count (`-vvv`)
3. Refactor `options_demo`: Use typed integer option with range validation, typed enum option showing allowed values in help
4. Refactor `subcommands_app`: Use handlers for each subcommand, demonstrate command hierarchy, show `Get_Argument` in handler
5. Refactor `validation_app`: Use `Constrained.Integers` with custom type (`type Port is range 0..65535`), add custom validator, demonstrate validation error output
6. Refactor `help_demo`: Show automatic help generation with all metadata (range, enum values, defaults, arity, deprecation)
7. Refactor `git_like_app`: Complex hierarchy with handlers, typed arguments, demonstrate `++` for variadic, show error suggestions
8. Refactor `package_manager_app`: Production-like structure, multiple typed arguments, relationship validators, comprehensive help
9. Update examples README with before/after comparison showing API improvement

## Phase 7.6: Critical Fixes

### Task 7.6.1 – Fix Parser Space-Separated Option Values - Agent_Parsing
**Objective:** Enable parser to accept `--option value` syntax in addition to `--option=value`.
**Output:** Updated parser supporting both `--port 3000` and `--port=3000` syntaxes.
**Guidance:** Currently only `--option=value` works. Standard CLI convention supports both forms. Modify parser to look ahead for value when option expects one. Ensure backward compatibility with `=` syntax. Update tests to cover both syntaxes.

1. Analyze current parser flow for option value handling in `Aclida.CLI.Parsing.Parser`
2. Modify parser to detect when a long option expects a value and consume next token as value if no `=` present
3. Handle edge cases: option at end of input, next token is another option (starts with `-`), `--` delimiter
4. Update lexer if needed to properly tokenize space-separated option values
5. Add tests covering: `--port 3000`, `--port=3000`, `--output file.txt`, mixed syntax in same command
6. Verify all existing tests still pass

### Task 7.6.2 – Fix Short Flag Resolution in Root_Command - Agent_CLI
**Objective:** Enable short flags like `-d` to work correctly (currently only `--debug` works).
**Output:** Fixed short flag matching in Root_Command execution flow.
**Guidance:** Short flags defined with `New_Flag(Short_Name => 'd', Long_Name => "debug")` should match both `-d` and `--debug`. Investigate why short form fails in `Run()` execution path. Fix flag lookup to check both short and long names.

1. Debug current short flag resolution in `Root_Command.Run()` - trace why `-d` doesn't match
2. Review flag registration in `Add_Flag` - verify short name is stored correctly
3. Fix flag lookup logic to match against both short name (single char) and long name
4. Handle combined short flags if applicable (`-abc` = `-a -b -c`)
5. Add tests covering: `-d`, `--debug`, `-v` vs `--verbose`, combined short flags
6. Verify `flags_demo` example works with short flags

### Task 7.6.3 – Add Nested Subcommand Support to Root_Command - Agent_CLI
**Objective:** Enable Root_Command to support nested subcommands like `git remote add origin`.
**Output:** Updated Root_Command supporting multi-level subcommand hierarchies.
**Guidance:** **Depends on: Task 7.6.1 Output**. Currently `git_like_app` treats `remote add` as positional argument to `remote` command. Should support true nested subcommands. Modify subcommand resolution to traverse multiple levels. Update `Add_Subcommand` to allow adding subcommands to subcommands.

1. Analyze current subcommand resolution in `Root_Command.Run()` - understand single-level limitation
2. Modify `Add_Subcommand` to work on any `Command_Id`, not just root
3. Implement recursive subcommand resolution: after matching first subcommand, check for nested subcommands
4. Update command path tracking for help generation (`app remote add --help`)
5. Handle mixed scenarios: subcommand with both nested subcommands AND positional arguments
6. Refactor `git_like_app` example to use true nested subcommands (`remote add/remove/list`, `stash push/pop/list`)
7. Add tests covering: 2-level nesting, 3-level nesting, help at each level, handler invocation at leaf

### Task 7.6.4 – Fix Help Display for Custom Option Long Names - Agent_UX
**Objective:** Fix help generation to properly display custom option long names.
**Output:** Corrected help formatter showing full option names.
**Guidance:** Custom options added via `Add_Option` don't show long names properly in help output. Review `Format_Option_Or_Flag` and `Generate_Help` to ensure long names are retrieved and displayed correctly.

1. Reproduce issue: create option with custom long name, verify it doesn't display in help
2. Trace help generation flow for custom options in `Generate_Help`
3. Fix `Format_Option_Or_Flag` to properly retrieve and display the long name field
4. Ensure short name, long name, and value placeholder all display correctly
5. Add tests verifying help output includes custom option names
6. Verify `options_demo` help output is correct

## Phase 7.7: POSIX Compliance & Type Safety

### Task 7.7.1 – Fix Option Value Parsing in Root_Command - Agent_CLI
**Objective:** Fix space-separated option values (`--port 1234`, `-p 1234`) which currently fail to parse correctly.
**Output:** Working option value parsing for both long and short options with space-separated values.
**Guidance:** Current bug: `--port 1234` shows error "'true' is not valid" — suggests value "1234" is not being captured. Debug `Run()` to trace how option values flow from parser to context. The parser (Task 7.6.1) was fixed but Root_Command may not be consuming the value correctly.

1. Reproduce and debug: Run `./bin/options_demo --port 1234` and trace execution in `Root_Command.Run()` to see where "1234" is lost and "true" appears
2. Fix value association: Ensure when AST contains `Node_Option` with value, the value is correctly stored in `Extended_Option` and accessible via `Get_Option`
3. Fix short option values: Ensure `-p 1234` also works (short option with space-separated value)
4. Add tests: Cover `--port 1234`, `-p 1234`, `--port=1234`, mixed options and flags
5. Verify options_demo works correctly

### Task 7.7.2 – Implement POSIX-Compliant Short Option Parsing - Agent_Parsing
**Objective:** Implement full POSIX short option syntax per https://pubs.opengroup.org/onlinepubs/9799919799/
**Output:** Lexer/parser supporting `-p1234` (attached value), `-vp1234` (flags then option with value), `-abc` (multiple flags).
**Guidance:** **Depends on: Task 7.7.1 Output**. POSIX allows: `-o value`, `-ovalue`, `-abc` (multiple flags), `-abcovalue` (flags a,b,c then option o with value). Lexer must recognize these patterns. Parser must associate values correctly.

1. Review POSIX spec: Document exact requirements for short option parsing from the specification
2. Update lexer: Recognize `-ovalue` as short option 'o' with attached value "value"
3. Handle combined short options: `-abc` becomes three flags a, b, c; `-abco value` or `-abcovalue` has flags a,b,c and option o with value
4. Distinguish flags from options: Need option definitions to know if `-p` expects a value (is option) or not (is flag)
5. Add tests: `-p1234`, `-vp1234`, `-abc`, `-abcp1234`, edge cases
6. Update help text to show POSIX-style usage hints

### Task 7.7.3 – Implement Type-Safe Handler Values - Agent_CLI
**Objective:** Parser auto-converts option/argument values to their declared types; handlers receive type-safe values, not strings.
**Output:** Handlers access typed values via `Get_Option(Context, "port", Port_Type'Access)` or similar pattern.
**Guidance:** **Depends on: Task 7.7.1 Output**. Currently handler does `Integer'Value(Get_Option(...))` manually. The framework should: (1) parse string to type during parsing, (2) store typed value, (3) handler retrieves typed value directly. Use polymorphic argument hierarchy from Task 7.5.2.

1. Design typed value retrieval API: Options like `Get_Typed_Option(Context, "port") -> Port_Type` or similar. Consider how to handle type mismatch errors at compile time vs runtime
2. Integrate with Typed generic: The `Typed_Argument` and `Typed_Option` already store typed values. Ensure `Run()` invokes `Add_Value_From_String` which does conversion
3. Store converted values: After parsing, each argument/option holds its typed value, not just string
4. Update context accessors: `Get_Option` returns typed value or provides typed accessor pattern
5. Refactor options_demo: Remove manual `Integer'Value` calls; get typed values directly
6. Add tests: Verify typed values are accessible in handlers

### Task 7.7.4 – Validate Before Handler Invocation - Agent_CLI
**Objective:** Ensure handler is NEVER called if any option/flag/argument fails validation.
**Output:** Validation errors displayed and handler skipped when validation fails.
**Guidance:** **Depends on: Task 7.7.3 Output**. Current flow may call handler even with invalid values. Correct flow: parse → convert → validate ALL → if all valid: call handler, else: display errors and exit. Use validation framework from Phase 4.

1. Audit current validation flow: Trace when validation occurs in `Run()`. Identify if handler can be called with invalid values
2. Implement validation gate: After all arguments/options are parsed and converted, run validation on each. Collect all errors
3. Block handler on validation failure: If any validation error exists, format and display errors, return appropriate exit code, do NOT call handler
4. Aggregate errors: Show all validation errors at once, not just the first one
5. Add tests: Invalid option value → handler not called; multiple invalid values → all errors shown
6. Verify behavior with validation_app example

### Task 7.7.5 – Add Long_Description for Commands - Agent_UX
**Objective:** Commands have both short and long descriptions. Help shows long description for current command, short for subcommands.
**Output:** `Set_Long_Description` API, updated help generation logic.
**Guidance:** When showing `app --help`, display long description of app, short descriptions of subcommands. When showing `app remote --help`, display long description of remote, short descriptions of its subcommands. Default: if no long description, use short description.

1. Add Long_Description field: Extend `Command` (or `Root_Command`) with `Long_Description : String_Type` field
2. Add setter API: `Set_Long_Description(Cmd, "Extended description...")`, `Set_Description` remains for short description
3. Update help generation: In `Generate_Help`, display long description for the command being helped, short descriptions for listed subcommands
4. Handle default: If `Long_Description` is empty, fall back to short `Description`
5. Update examples: Add long descriptions to git_like_app and package_manager_app commands
6. Add tests: Verify help output shows correct descriptions at each level

### Task 7.7.6 – POSIX-Compliant Short Option Character Set - Agent_Parsing
**Objective:** Allow any ASCII character as short option name except `-`, `;`, and `:` per POSIX guidelines.
**Output:** Updated lexer/parser accepting extended short option characters, tests for POSIX conformance.
**Guidance:** Current implementation may restrict short options to alphanumeric. POSIX allows broader character set. Common examples: `-?` for help, `-@` for stdin input, `-+` for increment.

1. Review current short option character validation in lexer
2. Update validation to accept any ASCII character except `-` (conflicts with long options), `;` and `:` (shell metacharacters)
3. Ensure `-?` works as valid short option (needed for help fallback in 7.7.7)
4. Add tests for edge cases: `-?`, `-@`, `-+`, `-#`, `-!`
5. Verify POSIX conformance tests pass

### Task 7.7.7 – Fix Numeric Option Ambiguity with Option Definitions - Agent_Parsing
**Objective:** Resolve ambiguous numeric short options (`-1`, `-12`, `-2.5`) using option definitions for POSIX Guideline 5 compliance.
**Output:** Correct parsing of numeric options when option definitions are provided, all POSIX conformance tests passing.
**Guidance:** **Depends on: Task 7.7.6 Output**. Patterns like `-12` are ambiguous: could be flags `-1` and `-2` combined, or option `-1` with value `2`. Resolution requires knowing which options expect values. Use `Tokenize_Args_With_Options` path with option definitions.

1. Analyze failing POSIX tests: Review the 4 failing tests in `aclida_posix_compliance_tests.adb` to understand exact scenarios
2. Ensure option-aware tokenization used: When option definitions are provided, use `Tokenize_Args_With_Options` which can distinguish flags from options-with-values
3. Handle `-1` as option with value: If `-1` is defined as option expecting value, `-12` means `-1` with value `2`
4. Handle `-1` as flag: If `-1` is defined as flag, `-12` means flags `-1` and `-2` combined
5. Handle `-2.5` pattern: Could be option `-2` with value `.5` or invalid depending on definitions
6. Fix all 4 POSIX conformance test failures
7. Document behavior: Numeric options require option definitions for unambiguous parsing

### Task 7.7.8 – Deferred Help/Version with Conflict Resolution - Agent_CLI
**Objective:** Add `help` and `version` subcommands. Move help/version flag addition to `Run()`/`Parse()` time with `-h`/`-?` conflict resolution.
**Output:** `help` and `version` subcommands, deferred flag addition, automatic `-h` → `-?` fallback.
**Guidance:** **Depends on: Task 7.7.6 Output**. Currently help/version flags added in `New_Root_Command`. Move to `Run()` so user-defined options are known. If user already uses `-h`, use `-?` for help instead.

1. Add `help` subcommand: `app help` shows root help, `app help remote` shows remote help
2. Add `version` subcommand: `app version` shows version info
3. Move help/version FLAG addition from `New_Root_Command` to start of `Run()`:
   - Check if `-h` short name is already used by user-defined option/flag
   - If conflict: use `-?` for help flag instead of `-h`
   - If `-V` conflicts: use `--version` only (no short form)
4. Update `Add_Builtin_Help_Arg_Recursive` to run at `Run()` time
5. Add tests: `-h` conflict detection, `-?` fallback, `help` subcommand, `version` subcommand
6. Update examples to demonstrate conflict scenario if applicable

### Task 7.7.9 – Show Allowed Values and Deprecation in Help - Agent_UX
**Objective:** Display allowed values for options (like positional args) and show deprecation status for options/flags/commands in help output.
**Output:** Enhanced help showing option allowed values, deprecation markers for all argument types and commands.
**Guidance:** Task 7.5.6 added allowed values display for positional arguments. Extend this to options. Also ensure deprecation is shown consistently for options, flags, and commands.

1. Extend allowed values to options: Use `Get_Allowed_Values_Description` for options in `Generate_Help`, display like positional args (e.g., "Allowed: json, xml, text")
2. Show deprecation for options/flags: If option/flag is deprecated, show "(DEPRECATED)" marker and deprecation message
3. Show deprecation for commands: If a subcommand is deprecated, show "(DEPRECATED)" in command list
4. Consistent formatting: Ensure deprecation markers are visually consistent across all help sections
5. Add tests: Option with allowed values, deprecated option, deprecated flag, deprecated command
6. Update examples with deprecated items for demonstration

### Task 7.7.10 – Command Categories for Help Organization - Agent_UX
**Objective:** Allow commands to be organized into categories for better help output organization (like Docker's command groups).
**Output:** `Set_Category` API for commands, categorized help output, custom category creation.
**Guidance:** Docker example: "Management Commands:", "Commands:", etc. Default category is empty (uncategorized). Categories are displayed as headers in help, commands sorted under their category.

1. Add category field: Extend command type with `Category : String_Type` field, default empty
2. Add setter API: `Set_Category(Cmd, "Management Commands")`, `Get_Category(Cmd)`
3. Update help generation: Group subcommands by category in `Generate_Help`:
   - Commands with same category grouped under category header
   - Uncategorized commands shown under default "Commands:" header (or at end)
   - Categories sorted alphabetically, or by registration order
4. Handle empty categories: Commands without category appear in default group
5. Add tests: Multiple categories, mixed categorized/uncategorized, category ordering
6. Update package_manager_app example with categories (e.g., "Package Commands:", "Registry Commands:")

### Task 7.7.11 – Add Epilogue Field for Help - Agent_UX
**Objective:** Add epilogue text displayed at the bottom of help output (after all sections).
**Output:** `Set_Epilogue` API, epilogue displayed in help output.
**Guidance:** Epilogue is optional text shown after commands/options sections. Common uses: examples, links to documentation, copyright notice. Empty by default (not displayed).

1. Add epilogue field: Extend command type with `Epilogue : String_Type` field, default empty
2. Add setter API: `Set_Epilogue(Cmd, "Examples:" & LF & "  app init ...")`, `Get_Epilogue(Cmd)`
3. Update help generation: Display epilogue at bottom of help output, after all other sections
4. Preserve formatting: Multi-line epilogues should preserve line breaks
5. Handle empty: If epilogue is empty, don't display anything (no extra blank lines)
6. Add tests: Epilogue display, multi-line epilogue, empty epilogue (no display)
7. Update examples with epilogues showing usage examples or documentation links

### Task 7.7.12 – Option Categories for Help Organization - Agent_UX
**Objective:** Allow options/flags to be organized into categories for better help output organization, similar to command categories (Task 7.7.10).
**Output:** `Set_Category` API for options/flags, categorized options in help output.
**Guidance:** Like command categories, options can be grouped. Examples: "Connection Options:", "Output Options:", "Advanced Options:". Default category is empty (displayed under "Options:").

1. Add category field to options/flags: Extend `Abstract_Argument` or `Option`/`Flag` with `Category : String_Type` field
2. Add setter API: `Set_Option_Category(Opt, "Connection Options")` or extend existing `Set_Category` to work on options
3. Update help generation: Group options by category in `Generate_Help`:
   - Options with same category grouped under category header
   - Uncategorized options shown under default "Options:" header
   - Categories sorted alphabetically (consistent with command categories)
4. Handle flags separately or together: Decide if flags and options share categories or have separate groupings
5. Add tests: Multiple option categories, mixed categorized/uncategorized, category ordering
6. Update an example (e.g., package_manager_app) with option categories

### Task 7.7.13 – Synchronize Technical Documentation with Implementation - Agent_Documentation
**Objective:** Update all technical documentation (except user documentation) to accurately reflect the implemented code, especially functional specifications.
**Output:** Updated docs/requirements/, ADRs, arc42 documentation reflecting actual implementation.
**Guidance:** Review implemented features from Phases 7.5-7.7 and ensure documentation matches. Focus on functional specs (FUNC-*), ADRs, and architecture docs. Do NOT create user documentation (that's Phase 8 Task 8.2).

1. Audit functional requirements: Review `docs/requirements/02-functional.sdoc` against implemented features:
   - Add new FUNC-* entries for features added in Phases 7.5-7.7 (Root_Command, handlers, type-safe values, POSIX compliance, help/version subcommands, categories, etc.)
   - Update existing FUNC-* entries if implementation differs from spec
   - Mark any deferred/not-implemented features clearly
2. Update ADRs: Review ADRs 0001-0010 for accuracy:
   - Update any ADRs that describe features differently than implemented
   - Add new ADRs if major architectural decisions were made in Phases 7.5-7.7
3. Update arc42 documentation: Sync architecture sections with current implementation:
   - Component diagrams match actual package structure
   - Interface descriptions match actual APIs
   - Quality scenarios reflect actual test coverage
4. Update STATUS.md: Reflect current project status, completed phases, test counts
5. Review and fix any inconsistencies: Cross-reference code against documentation, fix discrepancies
6. Do NOT create user documentation: User docs (tutorials, how-tos) are Task 8.2 scope

### Task 7.7.14 – Implement Relationship Validation (FUNC-VAL-003) - Agent_CLI
**Objective:** Implement validation of option relationships: mutually exclusive, dependent, and conditional requirements.
**Output:** Relationship validators integrated into Root_Command validation flow, error messages for relationship violations.
**Guidance:** Implements FUNC-VAL-003. Phase 4 Task 4.2 created relationship validators in `Aclida.CLI.Validation`. Integrate these into `Root_Command.Run()` validation gate (Task 7.7.4).

1. Review existing relationship validators: Check `Aclida.CLI.Validation` for mutually_exclusive, requires, conditional validators from Task 4.2
2. Add relationship registration API to Root_Command:
   - `Add_Mutually_Exclusive(Root, ["verbose", "quiet"])` — options cannot be used together
   - `Add_Requires(Root, "output-file", "format")` — output-file requires format to be set
   - `Add_Conditional(Root, "compress", "output-file")` — compress only valid if output-file is set
3. Integrate into validation gate: During `Run()` validation (before handler), check all registered relationships
4. Generate clear error messages: "Options --verbose and --quiet cannot be used together", "Option --output-file requires --format"
5. Add tests: Mutually exclusive violation, dependency violation, conditional violation, valid combinations
6. Update FUNC-VAL-003 status to Implemented

### Task 7.7.15 – Implement Typo Correction (FUNC-VAL-004) - Agent_CLI
**Objective:** Use Levenshtein distance to suggest corrections for misspelled commands and options/flags.
**Output:** Typo suggestions in error messages using distance library from Task 4.3.
**Guidance:** Implements FUNC-VAL-004. Task 4.3 integrated the distance library with `Aclida.CLI.Suggestions`. Ensure typo suggestions appear in error messages for unknown commands/options.

1. Review existing suggestion support: Check `Aclida.CLI.Suggestions` from Task 4.3 for `Suggest_Command`, `Suggest_Option`
2. Integrate into unknown command errors: When command not found, suggest similar commands (distance ≤ 3)
3. Integrate into unknown option errors: When option not found, suggest similar options (distance ≤ 3)
4. Format suggestions in errors: "Unknown command 'stats'. Did you mean 'status'?"
5. Handle multiple suggestions: If multiple matches, show top 3 ordered by distance
6. Add tests: Command typo suggestion, option typo suggestion, no suggestions when distance > 3
7. Update FUNC-VAL-004 status to Implemented

### Task 7.7.16 – Enhance Error Messages (FUNC-VAL-005) - Agent_CLI
**Objective:** Provide clear, precise error messages with contextual information, actionable suggestions, and custom message support.
**Output:** Enhanced error formatting with context, suggestions, and custom templates.
**Guidance:** Implements FUNC-VAL-005. Build on `Aclida.CLI.Errors` from Task 6.2. Ensure all error messages include command path context and actionable guidance.

1. Review existing error formatting: Check `Aclida.CLI.Errors` from Task 6.2 for current message templates
2. Ensure contextual information: All errors include command path (e.g., "In command 'app remote add':")
3. Add actionable suggestions: Type errors suggest valid format, missing args show usage example
4. Support custom messages: `Set_Error_Message(Arg, "Port must be between 1 and 65535")` overrides default
5. Integrate with validation errors: Validation failures show custom message if set, default otherwise
6. Add tests: Context in errors, custom messages, actionable suggestions
7. Update FUNC-VAL-005 status to Implemented

### Task 7.7.17 – Implement Usage Examples (FUNC-HELP-003) - Agent_UX
**Objective:** Allow defining usage examples that are rendered in help output.
**Output:** `Add_Example` API, examples section in help output.
**Guidance:** Implements FUNC-HELP-003. Examples appear after options, before epilogue. Similar to epilogue but structured as list of example commands with descriptions.

1. Add examples storage: List of `(Command_String, Description)` pairs per command
2. Add API:
   - `Add_Example(Root, "myapp init --name foo", "Initialize a new project named foo")`
   - `Add_Example(Root, "myapp build --release", "Build in release mode")`
   - `Clear_Examples(Root)` for clearing
3. Update help generation: Display "Examples:" section after options, before epilogue
4. Format examples: Each on own line with command and description
5. Handle empty: If no examples, don't show Examples section
6. Add tests: Single example, multiple examples, no examples (section not shown)
7. Update examples with usage examples, update FUNC-HELP-003 status to Implemented

### Task 7.7.18 – Show Aliases in Help Output - Agent_UX
**Objective:** Display command, option, and flag aliases in help output.
**Output:** Aliases shown in dedicated section for commands, below description for options/flags.
**Guidance:** For commands: show aliases section (e.g., "Aliases: st, stat"). For options/flags: show below description line ("Aliases: -v, --verb").

1. Add alias display for commands: In command help, add "Aliases:" section showing all aliases
   - Example: `git status` shows "Aliases: st"
   - Only show if aliases exist
2. Add alias display for options/flags: Below the option description, show aliases line
   - Example: `--verbose` shows "Aliases: -v, --verb" on next line (indented)
   - Only show if aliases beyond primary short/long exist
3. Update `Generate_Help` for command aliases section after description, before usage
4. Update option/flag formatting to include alias line when applicable
5. Add tests: Command with aliases, option with aliases, flag with aliases, no aliases (not shown)
6. Update git_like_app or other example with alias demonstrations

## Phase 8: SPARK Verification & Documentation

### Task 8.1 – Final SPARK Verification Pass - Agent_Parsing
**Objective:** Complete SPARK verification for all modules (Gold for core, Silver for features).
**Output:** Final SPARK verification report, resolved deferred proofs, proof obligation documentation.
**Guidance:** SPARK Gold for core parsing/types (Phases 3-4), SPARK Silver for features (Phases 5-6). Resolve deferred proofs from Task 3.4 and compilation unit comments. Verification command: `alr exec -- gnatprove --mode=gold/silver --report=all -P <gpr>`. Final AoRTE verification. Follow Ada style guide.

1. Run comprehensive SPARK verification: Execute gnatprove Gold mode for core modules (Aclida.CLI.Parsing.*, Aclida.CLI.Foundation.Types.*, Aclida.CLI.Foundation.*), execute gnatprove Silver mode for feature modules (Aclida.CLI.Command.*, Aclida.CLI.Help.*, Aclida.CLI.Completion.*), capture all proof results
2. Resolve deferred proofs: Review compilation unit comments tracking deferred proofs from Task 3.4 and other phases, attempt to prove previously deferred obligations with refined invariants/assertions, document proofs that remain deferred with justification (complexity, time constraints, functionally verified even if not formally proven)
3. Generate final verification report: Summarize SPARK verification status (Gold/Silver levels achieved), list proven obligations, list deferred obligations with justification, confirm AoRTE property (Absence of Run-Time Errors) for library, verification report serves as quality documentation
4. Update ADR for SPARK verification: Update ADR-0003 (SPARK Gold target) with final verification results, document any deviations from original goals, record lessons learned for future SPARK work, finalize SPARK verification status for MVP release

### Task 8.2 – Create User Documentation (Diataxis) - Agent_Documentation
**Objective:** Complete user-facing documentation following Diataxis framework (after implementation per user requirement).
**Output:** docs/guide/ with tutorials, how-tos, reference, explanation sections.
**Guidance:** **Depends on: Task 7.3 Output by Agent_CLI** (testing complete, all features implemented and validated - document implemented features). User documentation AFTER implementation per user requirement. Follow Diataxis quadrants: Tutorials (learning), How-to Guides (problem-solving), Reference (information), Explanation (understanding). Use examples from Task 7.2. Follow Ada style guide for code samples.

1. Create Tutorials (learning-oriented): Getting started tutorial (installation, hello world), building a simple CLI app tutorial, adding subcommands tutorial, working with validation tutorial, each tutorial step-by-step with complete working code, use examples from Task 7.2 as basis
2. Create How-to Guides (problem-solving): How to add custom validators, how to generate shell completions, how to handle configuration files, how to create complex command hierarchies, how to integrate with SPARK verification, practical solutions to common tasks
3. Create Reference Documentation (information): API reference for all public packages (Aclida.CLI.* modules), argument/option/command API reference, validation API reference, help/completion API reference, generated from code documentation headers per Ada style guide, comprehensive function/procedure signatures
4. Create Explanation Documentation (understanding): Architecture overview (layers: Foundation → Parsing → Types → CLI → UX), design decisions (why generic strings, why lexer+parser, why result types), SPARK verification approach, framework comparisons (Aclida vs Clap vs Cobra), background and context for design choices

### Task 8.3 – Prepare MVP Release - Agent_Documentation
**Objective:** Finalize MVP release preparation (version, changelog, release documentation).
**Output:** Version 0.1.0 release artifacts, CHANGELOG.md, release notes.
**Guidance:** MVP completion milestone. Version 0.1.0 per user phasing. Update alire.toml version, create release documentation, prepare for publication to Alire index if desired. Follow semantic versioning.

1. Version finalization: Update version to 0.1.0 in alire.toml, update version references in documentation, verify all dependencies have correct version constraints, ensure internal crate dependencies (tests depending on aclida_cli) use correct version pinning
2. Create CHANGELOG.md: Document all MVP features implemented (Tier 1 + selected Tier 2/3), list breaking changes (initial release, so N/A), document known limitations, reference ADRs for major decisions, follow Keep a Changelog format
3. Create release notes: Highlight major features (generic abstractions, SPARK verification, comprehensive type system, shell completions, etc.), installation instructions, quick start guide, link to documentation (docs/guide/), link to examples (examples/)
4. Final release verification: Run full test suite (unit + integration), verify >80% coverage, run SPARK verification (confirm Gold/Silver status), build all examples successfully, verify documentation completeness, tag release in git (v0.1.0) following gitflow strategy

