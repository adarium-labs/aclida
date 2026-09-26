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
--      (0-based) matching the inventory rows; parameters travel AS-IS in
--      the fixed per-msgid order (FUNC-I18N-004).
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
--    - FUNC-I18N-004: parameters AS-IS, framework never formats
--      @relation(FUNC-I18N-004)
--
--  Architecture:
--    - ADR-0027: Framework-Agnostic Translation Seam (primary)
--    - ADR-0006: String_Type-only public API

with String_Types; use String_Types;

package Aclida.CLI.I18n.Call_Sites with SPARK_Mode => Off is

   --  Ordered parameters for one translated message (FUNC-I18N-004):
   --  values, counters, names — unformatted, unlocalized, in the fixed
   --  per-msgid order of the published message inventory.
   type Param_Array is array (Positive range <>) of String_Type;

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
   function Tr (Msgid : String_Type; Ctxt : String) return String_Type;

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
   --  @param Params Ordered parameters, AS-IS, inventory per-msgid order
   --  @param Default The historical identity composition
   --  @return The text the caller must render verbatim
   --  @pre Params'Length <= Max_Translation_Params
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr_Template
     (Msgid   : String;
      Ctxt    : String;
      Params  : Param_Array;
      Default : String_Type) return String_Type with Pre => Params'Length <= Max_Translation_Params;

   --  String_Type-msgid variant for templates composed at run time from
   --  String_Type fragments (e.g. Aclida.Defaults.Config accessors — §4.4:
   --  an application overriding a Config fragment changes its own en-US
   --  source text, hence its own msgid).
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function Tr_Template_ST
     (Msgid   : String_Type;
      Ctxt    : String;
      Params  : Param_Array;
      Default : String_Type) return String_Type with Pre => Params'Length <= Max_Translation_Params;

end Aclida.CLI.I18n.Call_Sites;
