-------------------------------------------------------------------------------
--  Aclida_I18n_Failure_Tests - Unit Tests for Translator Failure Containment
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-I18N-003) -- translation callback seam; a failing callback
--                                does not leak out of a run

--  @summary
--  Unit tests for the record-and-contain rule of ADR-0042 at the helper
--  level: the default text each helper returns when the translator raises,
--  the identity after the first failure, the observer, the propagation under
--  Propagate, and the run-scoped guard that Activate does not reset.
--
--  @description
--  The state is process-wide, so every test starts and ends with a reset
--  (Deactivate, Propagate, no observer, guard cleared) in Tear_Down.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_I18n_Failure_Tests is

   --  Test fixture: resets the process-wide failure state after each test.
   type I18n_Failure_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   overriding
   procedure Tear_Down (T : in out I18n_Failure_Test);

   --  Each helper returns its own Default when the translator raises under
   --  Fallback (Tr: msgid; Tr_Template / Tr_Template_ST: expanded Default;
   --  Tr_Plural: count-driven Default for N = 1 and N = 2; Tr_Text and
   --  Tr_Text_Plural carry the Default) @relation(FUNC-I18N-003)
   procedure Test_Fallback_Defaults_Per_Helper (T : in out I18n_Failure_Test);

   --  After the first failure of the run the translator is not called again
   --  and the observer is told once @relation(FUNC-I18N-003)
   procedure Test_Fallback_Failure_Disables_Later_Calls (T : in out I18n_Failure_Test);

   --  The observer receives at most the bounded message length
   --  @relation(FUNC-I18N-003)
   procedure Test_Fallback_Observer_Message_Is_Bounded (T : in out I18n_Failure_Test);

   --  Under Propagate the translator's exception reaches the caller and the
   --  guard is not set (standalone Generate_Help) @relation(FUNC-I18N-003)
   procedure Test_Propagate_Reraises_Translator_Failure (T : in out I18n_Failure_Test);

   --  Activate does not reset the guard: a later install does not re-enable
   --  a translator that failed earlier in the run @relation(FUNC-I18N-003)
   procedure Test_Activate_Does_Not_Reset_Guard (T : in out I18n_Failure_Test);

   --  An exception with no message: the observer gets empty text, the default is returned
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Empty_Exception_Message (T : in out I18n_Failure_Test);

   --  The 200-character bound on the observer text, through the seam and a long raise
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Bounds_Long_Message (T : in out I18n_Failure_Test);

   --  The bound applies after redaction: an expanded redacted text keeps its first 200 characters
   --  @relation(FUNC-I18N-003)
   procedure Test_Contain_Bounds_Redacted_Expansion (T : in out I18n_Failure_Test);

   --  An observer that raises is ignored: default returned, guard set first and kept
   --  @relation(FUNC-I18N-003)
   procedure Test_Observer_That_Raises_Is_Ignored (T : in out I18n_Failure_Test);

   --  No observer installed: the failure is contained silently
   --  @relation(FUNC-I18N-003)
   procedure Test_No_Observer_Installed_Contains_Silently (T : in out I18n_Failure_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_I18n_Failure_Tests;
