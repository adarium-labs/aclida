-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Authors_Tests - Tests for the
--  x-aclida-authors facet of the Command IR JSON Dump
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Command_Serialization_Authors_Tests
--
--  Purpose: AUnit test suite for REQ-IRJSON-011 — the root authors facet of
--           Aclida.CLI.Command.Serialization.  Validates that the emitter
--           carries the Root_Command authors vector (fed through the
--           Dump_Input supplemental feed via Ser.Set_Authors) into the root
--           info object as "x-aclida-authors", in registration order, omitted
--           entirely with zero authors, escaped with the uniform lowercase
--           \uXXXX policy, root-only (never inside subcommand nodes), and
--           participating in the byte-stable golden contract (adding authors
--           changes only the info block bytes).
--
--  Requirements Verification:
--    @relation(REQ-IRJSON-011) primary: emitted/omitted facet, registration
--                     order (Get_Authors), root-only occurrence count, byte
--                     layout, info-only drift, empty-feed no-op.
--    @relation(REQ-IRJSON-009) secondary: author strings escape exactly like
--                     every other emitted string (To_Json_String identity,
--                     lowercase \uXXXX, astral surrogate pairs).
--    @relation(REQ-IRJSON-010) secondary: byte-identity with the pre-facet
--                     pinned two-command golden document when no authors are
--                     fed; envelope prologue + command subtree untouched by
--                     an author addition.
--
--  TDD note: written BEFORE the emitter implements REQ-IRJSON-011.  The
--  package spec of Aclida.CLI.Command.Serialization does NOT yet declare the
--  authors flow; the tests encode the planned shape and are RED at compile
--  time until the emitter lands it:
--
--      Max_Authors : constant := 64;
--
--      procedure Set_Authors (Input : in out Dump_Input;
--                             Authors : Aclida.Containers.String_Vectors.Vector)
--        with Pre => Authors'Length <= Max_Authors;
--
--  i.e. the exact parameter type returned by
--  Aclida.CLI.Commands.Root_Command.Get_Authors, so the __dump-registry
--  handler feed is a one-liner:  Ser.Set_Authors (Input, Root.Get_Authors (R));
--  The registry-only Serialize_To_JSON overload has no feed and therefore
--  never carries the facet.

with AUnit.Test_Suites;

package Aclida_Command_Serialization_Authors_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Command_Serialization_Authors_Tests;
