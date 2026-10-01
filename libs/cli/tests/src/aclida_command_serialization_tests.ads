-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Tests - Tests for the Command IR JSON Dump
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Command_Serialization_Tests
--
--  Purpose: AUnit test suite for Aclida.CLI.Command.Serialization and the
--           hidden "__dump-registry" root subcommand (roadmap ID
--           COMMAND-IR-JSON-DUMP).  Validates the emitted OpenCLI + Aclida
--           superset JSON document: envelope, command-node mapping, exit
--           codes, categories, env bindings, x-aclida namespace discipline,
--           self-exclusion, JSON escaping / UTF-8 normalization, structural
--           validity + determinism (golden byte-equality), and the
--           end-to-end Run dispatch.
--
--  Requirements Verification:
--    @relation(REQ-IRJSON-001) through @relation(REQ-IRJSON-010)
--    @relation(REQ-IRJSON-018)
--
--  Coverage map:
--    REQ-IRJSON-001 : Serialize_To_JSON entry points, Make_Dump_Input,
--                     Add_Dump_Arg / Add_Excluded_Command feed builders,
--                     marker constants, D3 unmatched-entry emission.
--    REQ-IRJSON-002 : envelope opencli/schema/info/command members in fixed
--                     order; info identity block; minimal-registry envelope.
--    REQ-IRJSON-003 : command-node field mapping (name, description,
--                     longDescription, aliases order, hidden, deprecated,
--                     deprecationMessage), the four parsingMode values,
--                     recursive subcommands in registration order.
--    REQ-IRJSON-004 : exitCodes[] in declaration order; omitted when none.
--    REQ-IRJSON-005 : x-aclida-categories[] (command level) and per-option
--                     x-aclida-category; all-or-none discipline.
--    REQ-IRJSON-006 : explicit env names, prefix-derived effective names
--                     (D4), allow-empty toggle, x-aclida-envNames[] roll-up,
--                     unbound options carry no env keys.
--    REQ-IRJSON-007 : x-aclida-topic facet and parsingMode "topic"; no plain
--                     (non-x-aclida) topic key; x-aclida-unknown-params
--                     override facet (collector/permissive) and omission
--                     without an override.
--    REQ-IRJSON-008 : Add_Excluded_Command removes the captured Id from the
--                     walk (the registry-only overload, by documented
--                     contract, still emits it); __dump-registry registers
--                     HIDDEN via Add_Builtin_Dump_Subcommand and therefore
--                     stays out of help sections and completion candidates;
--                     Run ("__dump-registry") exits 0.
--    REQ-IRJSON-009 : To_Json_String structural escapes (quote, backslash,
--                     \n \t \r \b \f, control chars as lowercase \uXXXX) and
--                     uniform \uXXXX normalization of non-ASCII code points
--                     (incl. surrogate pairs where the backend can hold
--                     astral points).
--    REQ-IRJSON-010 : structural balance of every emitted document; golden
--                     byte-exact pinning of a two-command document (shared
--                     literal across all four backend binaries); the
--                     registry-only overload equals the empty-feed form.
--    REQ-IRJSON-018 : option value surface on the holder ("required": false
--                     + x-aclida-implicit-value for an optional value,
--                     x-aclida-delimiter / -alternatives / -word-capture,
--                     member order, real per-occurrence minimum) and
--                     x-aclida-default-hint on option and environment
--                     objects; none on positional objects.
--
--  TDD note: written BEFORE the serialization body exists (tests encode the
--  .ads contract + the D1..D8 tech-spec decisions).  The suite MUST COMPILE
--  under every backend once the body lands.  End-to-end Run tests are RED
--  until Root_Command.Add_Builtin_Dump_Subcommand (declared "is null" until
--  Phase 6) is implemented: they assert the FINAL contract — running the app
--  with argument "__dump-registry" dispatches the hidden builtin, keeps it
--  out of help/completions, and exits 0.

with AUnit.Test_Suites;

package Aclida_Command_Serialization_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Command_Serialization_Tests;
