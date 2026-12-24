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
--    @relation(FUNC-HELP-021) -- delimiter annotation msgids (AC4)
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
--  Call-site sweep (I18N-LOCALIZATION follow-up): the second section of the
--  suite pins the identity goldens (the exact current en-US bytes a call
--  site must keep producing when no callback is active, FUNC-I18N-001) and
--  the raw parameter order (FUNC-I18N-004) of the remaining user-facing
--  message families routed through Tr / Tr_Template in the next phase:
--  arity validation, parser errors, prerequisites, value validation, typed
--  rules, constrained types, shortcuts, and completion install guidance.
--
--  Families deliberately NOT unit-tested here (comment-skipped in the
--  body): the root Run "shortcut add: no provider registered" diagnostic
--  (Run's stderr sink is not byte-capturable in-process; live-checked at
--  Phase 7), the "Constraint violation" typed-rule fallback, the
--  "Validation failed: {0}" wrapper and the "Constraint violated: {0}"
--  typed-rule wrapper (no public path reaches them without the excluded
--  "unconditional failure" internal sentinel, which must stay
--  untranslated).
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

   --  Test that the callback receives exactly Param_Count parameters, none
   --  beyond the count @relation(FUNC-I18N-004)
   procedure Test_Callback_Receives_Exactly_Count_Params (T : in out I18n_Test);

   --  Test that eight parameters (the capacity) added to a request and to a
   --  translated text keep their order and exact octets, non-ASCII included
   --  @relation(FUNC-I18N-004)
   procedure Test_Full_Capacity_Params_Keep_Order_And_Content (T : in out I18n_Test);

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
   --  Test Cases - Call-Site Sweep: Identity Goldens (FUNC-I18N-001)
   --  and Callback Parameter Order (FUNC-I18N-004)
   ---------------------------------------------------------------------------

   --  Test that the arity-validation error messages keep their exact
   --  current en-US bytes for every arity kind (identity default of the
   --  published templates) @relation(FUNC-I18N-001)
   procedure Test_Arity_Validation_Messages_Identity_Exact (T : in out I18n_Test);

   --  Test that Describe_Arity keeps its exact current en-US bytes for the
   --  parameterizable branches of the inventory @relation(FUNC-I18N-001)
   procedure Test_Describe_Arity_Messages_Identity_Exact (T : in out I18n_Test);

   --  Test that the arity mismatch callback receives the published template
   --  and the raw params (Spec_N, Value_Count) in the documented order
   --  @relation(FUNC-I18N-004)
   procedure Test_Arity_Validate_Callback_Params_In_Documented_Order (T : in out I18n_Test);

   --  Test that the parser missing-value message keeps its exact current
   --  bytes, option name composed with dashes @relation(FUNC-I18N-001)
   procedure Test_Parser_Missing_Value_Message_Identity (T : in out I18n_Test);

   --  Test that the parser unknown-option message keeps its exact current
   --  bytes @relation(FUNC-I18N-001)
   procedure Test_Parser_Unknown_Option_Message_Identity (T : in out I18n_Test);

   --  Test that the parser missing-value callback receives the published
   --  template and the option-with-dashes parameter @relation(FUNC-I18N-004)
   procedure Test_Parser_Missing_Value_Callback_Params (T : in out I18n_Test);
   procedure Test_Localized_Unknown_Option_Consults_Seam (T : in out I18n_Test);

   --  Test that the deterministic prerequisite kinds keep their exact
   --  current default-failure-message bytes @relation(FUNC-I18N-001)
   procedure Test_Prerequisite_Default_Messages_Identity (T : in out I18n_Test);

   --  Test that the prerequisite callback receives the published template
   --  and (command name, requirement) in the documented order
   --  @relation(FUNC-I18N-004)
   procedure Test_Prerequisite_Callback_Params_In_Documented_Order (T : in out I18n_Test);

   --  Test that the two value-comparison prerequisite kinds carry the
   --  expected value as a third template parameter under their own msgid
   --  (distinct from the presence kind's), so a translation names the
   --  expected value and a translator can tell the kinds apart
   --  @relation(FUNC-I18N-004)
   procedure Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value (T : in out I18n_Test);

   --  Test that the built-in value validators keep their exact current
   --  en-US failure-message bytes @relation(FUNC-I18N-001)
   procedure Test_Validation_Value_Check_Messages_Identity_Exact (T : in out I18n_Test);

   --  Test that the pattern-validator callback receives the published
   --  template and the raw pattern parameter @relation(FUNC-I18N-004)
   procedure Test_Validation_Pattern_Callback_Params (T : in out I18n_Test);

   --  Test that the Must_Have_One effect description and its evaluation
   --  failure keep their exact current bytes @relation(FUNC-I18N-001)
   procedure Test_Typed_Effect_At_Least_One_Identity (T : in out I18n_Test);

   --  Test that the typed-rule wrapper keeps its exact current
   --  "Constraint violated: <effect>" composition @relation(FUNC-I18N-001)
   procedure Test_Typed_Rule_Wrapper_Identity (T : in out I18n_Test);

   --  Test that the constrained-integer invalid-value message keeps its
   --  exact current bytes including the range description
   --  @relation(FUNC-I18N-001)
   procedure Test_Constrained_Integer_Invalid_Value_Identity (T : in out I18n_Test);

   --  Test that the enumeration close-miss message keeps its exact current
   --  did-you-mean bytes @relation(FUNC-I18N-001)
   procedure Test_Constrained_Enum_Suggestion_Identity (T : in out I18n_Test);

   --  Test that the enumeration far-miss message keeps its exact current
   --  valid-values bytes @relation(FUNC-I18N-001)
   procedure Test_Constrained_Enum_No_Suggestion_Identity (T : in out I18n_Test);

   --  Test that the constrained-string allowed-values message keeps its
   --  exact current bytes @relation(FUNC-I18N-001)
   procedure Test_Constrained_String_Not_In_Allowed_Identity (T : in out I18n_Test);

   --  Test that the constrained-float out-of-range message keeps its exact
   --  current bytes including the range description @relation(FUNC-I18N-001)
   procedure Test_Constrained_Float_Out_Of_Range_Identity (T : in out I18n_Test);

   --  Test that the shortcut Add empty-token rejection keeps its exact
   --  current bytes @relation(FUNC-I18N-001)
   procedure Test_Shortcut_Add_Empty_Token_Message_Identity (T : in out I18n_Test);

   --  Test that the shortcut Remove unregistered-token rejection keeps its
   --  exact current bytes @relation(FUNC-I18N-001)
   procedure Test_Shortcut_Remove_Unregistered_Token_Message_Identity (T : in out I18n_Test);

   --  Test that the PowerShell completion-install unsupported message keeps
   --  its exact current bytes @relation(FUNC-I18N-001)
   procedure Test_Completion_PowerShell_Unsupported_Message_Identity (T : in out I18n_Test);

   --  Test that the shell-catalog Kind_Description getter keeps its exact
   --  current bytes @relation(FUNC-I18N-001)
   procedure Test_Completion_Shell_Descriptions_Identity (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Delimiter annotation messages (ADR-0031)
   ---------------------------------------------------------------------------

   --  Test that the help routes the delimiter annotation through the seam as
   --  msgid "values separated by {0}", ctxt "annotation", with the
   --  quoted character list as its only parameter @relation(FUNC-HELP-021)
   procedure Test_Delimiter_Annotation_Msgid_Through_Seam (T : in out I18n_Test);

   --  Test that the character list is joined through the translatable
   --  msgids "{0}, {1}" and "{0} or {1}" (ctxt "annotation")
   --  @relation(FUNC-HELP-021) @relation(FUNC-I18N-004)
   procedure Test_Delimiter_Joining_Msgids_Through_Seam (T : in out I18n_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for i18n seam tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_I18n_Tests;
