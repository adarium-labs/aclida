-------------------------------------------------------------------------------
--  Showcase App I18n — French Stub Translation Catalog (I18N Demo)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Application-side demonstration of the Aclida.CLI.I18n translation seam
--  (I18N-LOCALIZATION / FUNC-I18N-003, FUNC-I18N-004): a tiny French stub
--  catalog and the matching translation callback, installed by the main
--  program via Root_Command.Set_Translation_Function.
--
--  Declared at LIBRARY LEVEL (a package, not the main procedure's
--  declarative part) because the captured-handle discipline (ADR-0015)
--  requires the callback to outlive the root command it is installed on —
--  GNAT rejects 'Access from deeper accessibility levels, exactly like the
--  hook callbacks in Showcase_App_Handlers.
--
--  The framework embeds no i18n machinery: no gettext linkage, no catalog
--  loader, no placeholder engine — this stub IS the host's job, in
--  miniature.  msgid is the canonical en-US source string, never an
--  invented key (FUNC-I18N-001); the "{N}" slots of parameterized
--  templates are expanded HERE, host-side (FUNC-I18N-004).
--
--  Requirements Coverage:
--    - FUNC-I18N-003: translation callback seam @relation(FUNC-I18N-003)
--    - FUNC-I18N-004: parameters passed AS-IS, host expands slots
--      @relation(FUNC-I18N-004)
--
-------------------------------------------------------------------------------

with String_Types; use String_Types;
with Aclida.CLI.I18n;

package Showcase_App_I18n is

   --  Install-ready translation callback with the exact
   --  Aclida.CLI.I18n.Translation_Func signature (FUNC-I18N-003).  Looks
   --  the request up in the French stub catalog; unknown msgids are
   --  returned verbatim (the gettext posture: the untranslated msgid IS
   --  the en-US fallback).  The framework renders the result verbatim —
   --  no post-processing (FUNC-I18N-004).
   --
   --  @param Request The translation request (Kind, Msgid and — per Kind —
   --                 Msgctxt / Msgid_Plural + N / ordered Params)
   --  @return The French text to render, or Request.Msgid when the
   --          catalog has no entry
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-004)
   function French_Translate
     (Request : Aclida.CLI.I18n.Translation_Request) return String_Type;

end Showcase_App_I18n;
