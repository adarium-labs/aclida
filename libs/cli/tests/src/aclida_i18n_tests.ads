-------------------------------------------------------------------------------
--  Aclida_I18n_Tests - Unit Tests for the i18n Translation Seam
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-I18N-001) -- gettext-friendly extension point, msgid =
--                                source string
--    @relation(FUNC-I18N-002) -- locale detection, override, normalization
--    @relation(FUNC-I18N-003) -- translation callback seam, identity by
--                                default
--    @relation(FUNC-I18N-004) -- parameters passed AS-IS, framework never
--                                formats
--
--  @summary
--  Unit tests for Aclida.CLI.I18n (translation seam + locale metadata) and
--  the Root_Command builder wiring of the seam.
--
--  @description
--  This package provides unit tests covering the I18N-LOCALIZATION feature:
--    - Identity by default: with no callback installed, Translate returns
--      the msgid unchanged (never msgid_plural), the seam reports inactive,
--      and Root_Command's default callback is null (FUNC-I18N-003).
--    - Callback round-trip: an installed callback receives the request
--      (Kind, Msgid, Msgctxt, Msgid_Plural, N, Params) exactly as sent and
--      its return value is rendered verbatim (FUNC-I18N-003, FUNC-I18N-004).
--    - Plural tuple transmission: (msgid, msgid_plural, n) travels as-is;
--      the framework never pre-selects a plural form (FUNC-I18N-004).
--    - Parameter passing: parameters arrive AS-IS in the documented order;
--      params beyond Param_Count are not repacked (FUNC-I18N-004).
--    - Locale: Normalize_Locale table, environment detection precedence
--      (read-only), and the Set_Locale / Get_Locale override contract
--      (FUNC-I18N-002).
--
--  The Run / Generate_Help pipeline-entry activation and the byte-identical
--  help goldens are Phase-6 integration concerns covered by the existing
--  help golden tests; this suite asserts the unit-level seam contracts only.
--
--  NOTE: the suite never mutates the process environment (no Set_Env /
--  Clear_Env through String_Types.Environment, which cannot be sandboxed
--  per-process).  Detection expectations are computed by a test-side
--  replica of the documented precedence algorithm, so they hold in bare CI
--  environments (LC_ALL/LC_MESSAGES/LANG all unset -> "") and on developer
--  machines alike.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_I18n_Tests is

   --  Test fixture for i18n seam tests
   type I18n_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Identity by Default (FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  Test that Translate returns the msgid unchanged with no callback
   --  installed @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_When_No_Callback_Installed (T : in out I18n_Test);

   --  Test that the identity mapping returns Msgid, never Msgid_Plural,
   --  even for a plural-shaped request @relation(FUNC-I18N-003)
   procedure Test_Translate_Identity_Returns_Msgid_Never_Msgid_Plural (T : in out I18n_Test);

   --  Test that Active_Translation_Installed is False with no callback
   --  @relation(FUNC-I18N-003)
   procedure Test_Active_Translation_Installed_False_By_Default (T : in out I18n_Test);

   --  Test that Get_Active_Locale is empty when no seam is active
   --  @relation(FUNC-I18N-002)
   procedure Test_Active_Locale_Empty_When_No_Seam_Active (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Callback Round-Trip with a Stub fr Catalog
   --  (FUNC-I18N-003, FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  Test that Translate invokes the installed callback and renders its
   --  result verbatim for a simple (msgid-only) message
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   procedure Test_Translate_Invokes_Installed_Callback_Simple_Msgid (T : in out I18n_Test);

   --  Test that a contextual message matches on (msgctxt, msgid)
   --  @relation(FUNC-I18N-001) @relation(FUNC-I18N-003)
   procedure Test_Translate_Contextual_Matches_Msgctxt_And_Msgid (T : in out I18n_Test);

   --  Test that a (msgctxt, msgid) pair absent from the catalog falls back
   --  to the msgid verbatim (host-side pass-through convention)
   --  @relation(FUNC-I18N-003)
   procedure Test_Translate_Context_Mismatch_Returns_Msgid_Verbatim (T : in out I18n_Test);

   --  Test that an unknown msgid returns the msgid verbatim (host-side
   --  pass-through convention, gettext fallback) @relation(FUNC-I18N-003)
   procedure Test_Translate_Unknown_Msgid_Returned_Verbatim (T : in out I18n_Test);

   --  Test that Deactivate restores the identity mapping
   --  @relation(FUNC-I18N-003)
   procedure Test_Deactivate_Restores_Identity_Mapping (T : in out I18n_Test);

   --  Test that Activate with a null Translator behaves as identity
   --  (Deactivate equivalent per the .ads contract) @relation(FUNC-I18N-003)
   procedure Test_Activate_Null_Translator_Behaves_As_Identity (T : in out I18n_Test);

   --  Test that Activate installs the seam and exposes the locale metadata
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-002)
   procedure Test_Active_Translation_Installed_True_After_Activate (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Plural Tuple Transmission (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  Test that a plural request carries (msgid, msgid_plural, n) exactly
   --  as sent to the callback @relation(FUNC-I18N-004)
   procedure Test_Plural_Tuple_Transmitted_Exactly_As_Sent (T : in out I18n_Test);

   --  Test that the count n travels as-is for several values and the
   --  framework never pre-selects a plural form @relation(FUNC-I18N-004)
   procedure Test_Plural_Count_Forwarded_As_Is_For_All_Values (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Parameter Passing (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  Test that parameters arrive AS-IS in the documented order
   --  @relation(FUNC-I18N-004)
   procedure Test_Params_Arrive_As_Is_In_Documented_Order (T : in out I18n_Test);

   --  Test that params beyond Param_Count are not repacked and only the
   --  meaningful prefix travels @relation(FUNC-I18N-004)
   procedure Test_Unset_Params_Beyond_Count_Not_Repacked (T : in out I18n_Test);

   --  Test that the callback's return value is rendered verbatim with no
   --  {N}/%s token expansion @relation(FUNC-I18N-004)
   procedure Test_Callback_Return_Rendered_Verbatim_No_Token_Expansion (T : in out I18n_Test);

   --  Test that every field of a simple request is forwarded without
   --  post-processing (empty msgctxt included) @relation(FUNC-I18N-001)
   --  @relation(FUNC-I18N-004)
   procedure Test_Simple_Request_Fields_Forwarded_Without_Post_Processing (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Locale Detection, Override, Normalization (FUNC-I18N-002)
   ---------------------------------------------------------------------------

   --  Test the Normalize_Locale primary-language-subtag table
   --  @relation(FUNC-I18N-002)
   procedure Test_Normalize_Locale_Primary_Subtag_Table (T : in out I18n_Test);

   --  Test that Detect_Locale follows the documented LC_ALL > LC_MESSAGES >
   --  LANG precedence with normalization (read-only environment access)
   --  @relation(FUNC-I18N-002)
   procedure Test_Detect_Locale_Follows_Documented_Precedence (T : in out I18n_Test);

   --  Test that Set_Locale overrides the effective locale as stored
   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Override_Roundtrip (T : in out I18n_Test);

   --  Test that Set_Locale with an empty value restores environment
   --  detection @relation(FUNC-I18N-002)
   procedure Test_Root_Set_Locale_Empty_Restores_Detection (T : in out I18n_Test);

   --  Test that a fresh root's effective locale matches the documented
   --  environment contract ("" in a bare CI environment)
   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Default_Locale_Matches_Environment_Contract (T : in out I18n_Test);

   --  Test that the locale override lives on the root that set it
   --  @relation(FUNC-I18N-002)
   procedure Test_Root_Locale_Override_Is_Per_Root (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Root_Command Wiring (FUNC-I18N-002, FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  Test that Get_Translation_Function is null by default
   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Get_Translation_Function_Default_Null (T : in out I18n_Test);

   --  Test that the translation callback handle round-trips through
   --  Set/Get, and null clears @relation(FUNC-I18N-003)
   procedure Test_Root_Set_Get_Translation_Function_Roundtrip (T : in out I18n_Test);

   --  Test that Clear_Translation_Function restores the null (identity)
   --  default @relation(FUNC-I18N-003)
   procedure Test_Root_Clear_Translation_Function_Restores_Null (T : in out I18n_Test);

   --  Test that Set_Translation_Function alone does not activate the
   --  process-wide seam before the Run / Generate_Help pipeline entry
   --  @relation(FUNC-I18N-003)
   procedure Test_Root_Set_Translation_Function_Does_Not_Activate_Seam_Yet (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for i18n seam tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_I18n_Tests;
