-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Call_Sites - Seam Consultation Helpers for Call Sites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.I18n.Call_Sites
--
--  Purpose: The two consultation shapes every framework call site needs
--  when routing a user-visible literal through the translation seam
--  (ADR-0027): plain literals and parameterized canonical templates.
--
--  Responsibilities:
--    * Tr — route a non-parameterized framework-owned literal through
--      Aclida.CLI.I18n.Translate: identity (msgid unchanged) when no
--      callback is active — the byte-identical default (FUNC-I18N-003) —
--      otherwise the callback's result, rendered verbatim by the caller
--      (FUNC-I18N-004).
--    * Tr_Template — the canonical-template rule (tech-spec i18n.md §4.4,
--      decision D4) for parameterized messages: with no callback active
--      the framework composes the message exactly as today (the Default
--      argument — the current string-building code, byte-identical; the
--      template is never surfaced); with a callback installed the request
--      (template + ordered params) is forwarded and the callback's result
--      is rendered verbatim.  The framework never substitutes {N} tokens
--      or post-processes the result (FUNC-I18N-004).
--
--  Design Notes:
--    * One shared home instead of per-body copies: the msgid set is the
--      published message inventory (tech-spec i18n.md §4.6); centralizing
--      the request construction keeps Kind/Msgctxt wiring uniform.
--    * Contexts are the msgctxt values of the published inventory
--      (e.g. "section-title", "error", "annotation", "app-text").
--    * Msgid templates are written with {N} positional placeholders
--      (0-based) matching the inventory rows; parameters travel in the
--      fixed per-msgid order (FUNC-I18N-004), unformatted.
--    * Redaction (llr_16_i18n.11, study section 3.9): a parameter that EQUALS a
--      registered sensitive value, or holds one as a whole delimited occurrence
--      (ignoring case), reaches the translator as the marker "<redacted>"; a value
--      inside a word is passed as it is. Opaque text (a user callback's message,
--      a join of tokens) loses every occurrence. Only the translator call is
--      redacted: with no translator installed the default text is unchanged, and
--      the parameters kept beside a Translated_Text (Tr_Text) stay as read.
--
--  External Effects: None beyond Aclida.CLI.I18n.Translate (the active
--                    seam consultation) and Active_Translation_Installed.
--  Thread Safety:   Not thread-safe — inherits the process-wide active
--                   seam posture of Aclida.CLI.I18n.
--  SPARK Status:    SPARK_Mode Off (consults the Off-island seam state;
--                   no proof obligations).
--
--  Requirements Coverage:
--    - FUNC-I18N-003: identity by default, callback when installed
--      @relation(FUNC-I18N-003)
--    - FUNC-I18N-004: parameters unformatted (sensitive values redacted), never formatted by the framework
--      @relation(FUNC-I18N-004)
--
--  Architecture:
--    - ADR-0027: Framework-Agnostic Translation Seam (primary)
--    - ADR-0006: String_Type-only public API

with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.I18n.Call_Sites
  with SPARK_Mode => Off
is

   --  One ordered parameter: UTF-8 text in the seam's private storage
   --  (ADR-0045).  A string array element must be constrained, so UTF-8 text
   --  reaches the helpers through To_Param, never as a bare unconstrained string.
   type Param_Value is private;

   --  The UTF-8 parameter Text (total: To_Stored stores a copy of it).
   function To_Param (Text : Aclida.UTF_8.UTF_8_String) return Param_Value;

   --  Ordered parameters for one translated message (FUNC-I18N-004):
   --  values, counters, names — unformatted, unlocalized, in the fixed
   --  per-msgid order of the published message inventory.
   type Param_Array is array (Positive range <>) of Param_Value;

   ---------------------------------------------------------------------------
   --  Consultation Helpers  @relation(FUNC-I18N-003)
   ---------------------------------------------------------------------------

   --  Route a non-parameterized framework-owned literal through the active
   --  seam.  With no callback installed the result is Msgid unchanged
   --  (identity — byte-identical default, FUNC-I18N-003); with a callback
   --  the result is the callback's return value, to be rendered VERBATIM
   --  by the caller (FUNC-I18N-004).
   --
   --  @param Msgid The canonical en-US source string
   --  @param Ctxt The published msgctxt of the inventory row
   --  @return The text the caller must render verbatim
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr (Msgid : Aclida.UTF_8.UTF_8_String; Ctxt : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Canonical-template consultation (decision D4, tech-spec §4.4).
   --  With no callback active, Default (the call site's historical
   --  composition — byte-identical) is returned and the template is never
   --  surfaced.  With a callback installed, a Message_Contextual request
   --  carrying (Template, ordered Params) is forwarded and the callback's
   --  result returned for verbatim rendering; the framework never
   --  substitutes {N} tokens itself (FUNC-I18N-004).
   --
   --  @param Msgid The published template with {N} slots
   --  @param Ctxt The published msgctxt of the inventory row
   --  @param Params Ordered parameters, inventory per-msgid order (sensitive ones redacted)
   --  @param Default The historical identity composition
   --  @return The text the caller must render verbatim
   --  @pre Params'Length <= Max_Translation_Params
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   --  The msgid is the published literal (§4.4), also when it is carried in a
   --  String_Type fragment (the IR-carried pass-through sites): such a call
   --  passes Message_Text_Of of the fragment.  Msgid, Ctxt, Default and the
   --  result are UTF-8 (ADR-0045).
   function Tr_Template
     (Msgid   : Aclida.UTF_8.UTF_8_String;
      Ctxt    : Aclida.UTF_8.UTF_8_String;
      Params  : Param_Array;
      Default : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Pre => Params'Length <= Max_Translation_Params;

   --  Plural consultation (ngettext shape, FUNC-I18N-006).  With no callback
   --  active, Default — the call site's historical count-driven composition —
   --  is returned and the plural tuple is never surfaced.  With a callback
   --  installed, a Message_Plural request carrying (Msgctxt, Msgid,
   --  Msgid_Plural, N, ordered Params) is forwarded and the callback's
   --  result returned for verbatim rendering; the framework never selects
   --  plural forms or substitutes {N} tokens (FUNC-I18N-004) — per-language
   --  plural rules stay the host's responsibility (master constraint,
   --  FUNC-I18N-001; no plural-rule tables in the framework).
   --
   --  @param Msgid The canonical en-US singular template with {N} slots
   --  @param Msgid_Plural The canonical en-US plural template
   --  @param Ctxt The published msgctxt of the inventory row
   --  @param N The count driving the message, AS-IS (never used to select)
   --  @param Params Ordered parameters, inventory per-msgid order (sensitive ones redacted)
   --  @param Default The historical identity composition (count-driven)
   --  @return The text the caller must render verbatim
   --  @pre Params'Length <= Max_Translation_Params
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004) @relation(FUNC-I18N-006)
   function Tr_Plural
     (Msgid        : Aclida.UTF_8.UTF_8_String;
      Msgid_Plural : Aclida.UTF_8.UTF_8_String;
      Ctxt         : Aclida.UTF_8.UTF_8_String;
      N            : Natural;
      Params       : Param_Array;
      Default      : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Pre => Params'Length <= Max_Translation_Params;

   ---------------------------------------------------------------------------
   --  Translated Text Builders  @relation(FUNC-DIAG-001)
   ---------------------------------------------------------------------------

   --  Tr_Template, keeping the untranslated msgid, msgctxt and parameters
   --  beside the text (a diagnostic stores both, FUNC-DIAG-001).  The
   --  msgid literal stays at this call, so the .pot extractor reads it.
   --
   --  @param Msgid The published template with {N} slots
   --  @param Ctxt The published msgctxt of the inventory row
   --  @param Params Ordered parameters, as read: kept raw beside the text (the
   --      redaction applies to the translator call only, see Redaction above)
   --  @param Default The identity composition
   --  @return Msgid, Ctxt, Params and Text = Tr_Template (...)
   --  @pre Params'Length <= Max_Translation_Params
   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-004)
   function Tr_Text
     (Msgid   : Aclida.UTF_8.UTF_8_String;
      Ctxt    : Aclida.UTF_8.UTF_8_String;
      Params  : Param_Array;
      Default : Aclida.UTF_8.UTF_8_String) return Translated_Text
   with Pre => Params'Length <= Max_Translation_Params;

   --  Tr_Plural, keeping the singular msgid, msgctxt and parameters.
   --  @relation(FUNC-DIAG-001) @relation(FUNC-I18N-006)
   function Tr_Text_Plural
     (Msgid        : Aclida.UTF_8.UTF_8_String;
      Msgid_Plural : Aclida.UTF_8.UTF_8_String;
      Ctxt         : Aclida.UTF_8.UTF_8_String;
      N            : Natural;
      Params       : Param_Array;
      Default      : Aclida.UTF_8.UTF_8_String) return Translated_Text
   with Pre => Params'Length <= Max_Translation_Params;

   --  An application text (With_Message, a validator message): shown as
   --  is, never sent to the framework seam; the Msgid stays empty.
   --  @relation(FUNC-DIAG-001)
   function App_Text (Text : Aclida.UTF_8.UTF_8_String) return Translated_Text;

   --  A text the framework does not format, to be passed as a parameter (the
   --  message of a user callback, a join of tokens): every occurrence of a
   --  registered sensitive value is replaced by the redaction marker, whatever
   --  the case and wherever it stands (llr_16_i18n.11).  The identity when no run
   --  registered a sensitive value.  Call it where the text is taken, before it
   --  is cut, quoted or joined.  UTF-8 in, UTF-8 out (ADR-0045).
   function Opaque (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

private

   type Param_Value is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

end Aclida.CLI.I18n.Call_Sites;
