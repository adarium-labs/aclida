-------------------------------------------------------------------------------
--  Aclida_Suggestion_Policy_Tests - Per-root suggestion policy (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Suggestion_Policy_Tests
--
--  Purpose:
--    Verify the per-root Suggestion_Policy: the record and default, the
--    distance/count filtering of Suggest_Command / Suggest_Option, and the
--    reach of a root's policy into the rendered diagnostic suggestions.
--
--  Responsibilities:
--    * Verify the Suggestion_Policy defaults (llr_19_config.8)
--    * Verify Max_Count / Max_Distance filtering (llr_19_config.8,
--      llr_9_val.5)
--    * Verify a root's policy reaches the rendered diagnostic
--      (llr_15_diagnostics.8)
--    * Verify the standalone Errors factories keep the default policy
--    * Verify the record stays within the 8 KiB public bound

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Suggestion_Policy_Tests is

   --  Test fixture.
   type Suggestion_Policy_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Verifies Default_Max_Levenshtein_Distance, Default_Max_Suggestions and
   --  Default_Suggestion_Policy, plus the range subtypes.
   procedure Test_Default_Suggestion_Policy_Values (T : in out Suggestion_Policy_Test);

   --  Verifies Max_Count caps the number of returned candidates.
   procedure Test_Suggest_Respects_Max_Count (T : in out Suggestion_Policy_Test);

   --  Verifies Max_Distance = 0 yields no suggestion, exact match included.
   procedure Test_Suggest_Max_Distance_Zero_Yields_None (T : in out Suggestion_Policy_Test);

   --  Verifies a candidate at the policy limit is kept and dropped below it.
   procedure Test_Suggest_Respects_Max_Distance (T : in out Suggestion_Policy_Test);

   --  Verifies the root's Max_Distance reaches the rendered diagnostic.
   procedure Test_Suggestion_Policy_Distance_Reaches_Report (T : in out Suggestion_Policy_Test);

   --  Verifies the root's Max_Count reaches the rendered diagnostic.
   procedure Test_Suggestion_Policy_Count_Reaches_Report (T : in out Suggestion_Policy_Test);

   --  Verifies the root's policy reaches the unknown-option diagnostic.
   procedure Test_Suggestion_Policy_Option_Reaches_Report (T : in out Suggestion_Policy_Test);

   --  Verifies two roots keep their own policies.
   procedure Test_Suggestion_Policy_Roots_Isolated (T : in out Suggestion_Policy_Test);

   --  Verifies the standalone Errors factories use the default policy.
   procedure Test_Errors_Factories_Use_Default_Policy (T : in out Suggestion_Policy_Test);

   --  Verifies the Suggestion_Policy record stays within 8 KiB.
   procedure Test_Suggestion_Policy_Size (T : in out Suggestion_Policy_Test);

   --  Returns the suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Suggestion_Policy_Tests;
