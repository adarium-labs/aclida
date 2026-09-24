-------------------------------------------------------------------------------
--  Aclida_Env_Prefix_Runtime_Tests - Environment Prefix Runtime Binding
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Env_Prefix_Runtime_Tests
--
--  Purpose: AUnit test suite for the Environment Prefix Runtime Binding
--           feature (roadmap ID ENV-PREFIX-RUNTIME-BINDING).  Validates that
--           the root command's configured environment prefix is consulted at
--           RUNTIME (option-bound environment reading) and that every surface
--           displaying an effective environment name resolves it through the
--           shared Aclida.CLI.Environment.Resolve_Effective_Name function.
--
--  Requirements Verification:
--    @relation(REQ-ENVPREF-001)
--    @relation(REQ-ENVPREF-002)
--
--  Cross-referenced normative semantics (Approved, unchanged):
--    @relation(FUNC-SHELL-002-A) explicit mapping binds at runtime
--    @relation(FUNC-SHELL-002-B) prefix derivation rules
--    @relation(FUNC-SHELL-002-C) value-source precedence (CLI > env > provider > default)
--    @relation(FUNC-SHELL-002-D) env-attributed conversion/validation errors
--    @relation(FUNC-SHELL-002-E) help annotation
--    @relation(FUNC-SHELL-002-F) unset-vs-empty string handling
--    @relation(FUNC-SHELL-002-G) sensitive-value redaction
--    @relation(FUNC-SHELL-002-H) multi-value decoding
--    @relation(FUNC-ENV-004)     standalone entities stay explicit-name-only
--    @relation(REQ-IRJSON-006)   IR dump env facet agreement
--
--  Coverage map:
--    REQ-ENVPREF-001 (runtime consultation of the configured prefix):
--      * prefix configured + env var present + option absent from argv ->
--        option bound, value correct, Value_Source = Environment.
--      * CLI value wins over env (both present) -> CLI value, Value_Source = CLI.
--      * env value wins over declared default; default-count entity with no
--        env falls to Value_Source = Default.
--      * explicit Set_Env_Name wins over prefix derivation.
--      * empty prefix disables derivation (no env read; fall-through chain).
--      * unset env variable leaves the entity Unset.
--      * env set to "" binds only with Allow_Empty_Env (FUNC-SHELL-002-F).
--      * malformed env value -> env-attributed aggregate error, Run reports
--        Exit_Usage_Error, handler not dispatched (FUNC-SHELL-002-D).
--      * sensitive option with malformed env value -> message contract keeps
--        the env NAME and never the raw value (FUNC-SHELL-002-G).
--      * variadic option bound from env with ':' delimiter splitting, order
--        preserved (FUNC-SHELL-002-H).
--      * flag with env var set becomes Set with Value_Source = Environment;
--        with no env var stays unset.
--      * named positional Argument bound from the derived env name.
--      * registered Value_Provider NOT consulted for an entity filled by the
--        environment phase (Unset gate; FUNC-SHELL-002-C slot 3).
--      * standalone Environment_Variable entities keep explicit-name-only
--        binding; prefix derivation never applies to them (FUNC-ENV-004).
--
--    REQ-ENVPREF-002 (single source of truth):
--      * help [env: NAME] annotation equals Resolve_Effective_Name output.
--      * Environment Variables help section (option pass) lists the same
--        effective names for explicit and derived mappings.
--      * Command IR JSON dump x-aclida-env facets equal Resolve_Effective_Name
--        results (regression guard: explicit mappings unchanged, prefix-
--        derived names = PREFIX_UPPER_LONG).
--      * Resolve_Effective_Name unit pins: explicit wins (also with an empty
--        prefix), empty prefix -> Empty_String, empty long name ->
--        Empty_String, derivation upper-cases and replaces '-' with '_'.
--
--  TDD note: written BEFORE the runtime body exists (tech-spec
--  docs/tech-specs/env-prefix-runtime-binding.md section 10).  The suite MUST
--  COMPILE against the unchanged public API; the REQ-ENVPREF-001 cases are
--  EXPECTED-RED until Root_Command grows the environment-binding phase, and
--  the REQ-ENVPREF-002 cases are regression guards that must already be green
--  (help builder / dump agreement for uppercase prefixes).

with AUnit.Test_Suites;

package Aclida_Env_Prefix_Runtime_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Env_Prefix_Runtime_Tests;
