-------------------------------------------------------------------------------
--  Aclida_Enum_Description_Help_Tests - Pipeline Regression Tests
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Enum_Description_Help_Tests
--
--  Purpose:
--    Pipeline-level regression suite for FUNC-CE-002 (per-enumeration-value
--    help descriptions).  Phase 6 wired the detailed rendering through the
--    legacy aclida-cli-help.adb formatter, but the REAL --help output for
--    most applications flows through the help IR pipeline
--    (Builder -> Renderer / Layout).  These tests build a command with an
--    enum option carrying value descriptions, render it via the same
--    Root.Generate_Help entry point real applications use, and assert that
--    the aligned per-value block (labels + descriptions) appears — and that
--    an enum option WITHOUT descriptions still renders the single-line
--    "Allowed:" fallback.
--
--  Requirements Coverage:
--    @relation(FUNC-CE-002)
--
--  External Effects: None (test suite definition only)
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (test code)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Enum_Description_Help_Tests is

   type Enum_Desc_Help_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  A single value's description text appears in the rendered --help.
   --  @relation(FUNC-CE-002)
   procedure Test_Descriptions_Appear_In_Pipeline_Help (T : in out Enum_Desc_Help_Test);

   --  Every value label appears in the rendered --help, including the value
   --  that carries no description.
   --  @relation(FUNC-CE-002)
   procedure Test_All_Labels_Appear_In_Pipeline_Help (T : in out Enum_Desc_Help_Test);

   --  An enum option with NO registered descriptions still renders the
   --  single-line "Allowed: a, b, c" fallback through the pipeline.
   --  @relation(FUNC-CE-002)
   procedure Test_No_Descriptions_Single_Line_Fallback (T : in out Enum_Desc_Help_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Enum_Description_Help_Tests;
