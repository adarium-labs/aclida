-------------------------------------------------------------------------------
--  Defaults Demo Example - Translation Callback
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Defaults_Demo_I18n
--
--  Purpose:
--    A library-level translation callback for the defaults demo.  The
--    framework stores the access value, so the callback must outlive the
--    root command and be declared at library level (ADR-0015 captured-handle
--    discipline); it renames the help section title "Options:" and delegates
--    every other message to Aclida.CLI.I18n.Compose_Identity.
--
--  External Effects: None
--  Thread Safety: Pure function
--  SPARK Status: Not Applicable (example application)
-------------------------------------------------------------------------------

with String_Types; use String_Types;
with Aclida.CLI.I18n;

package Defaults_Demo_I18n is

   --  Rename "Options:" to "Flags:"; every other request is composed by
   --  Compose_Identity (plural pick plus {k} substitution).
   --
   --  @param Request The translation request
   --  @return The renamed or composed message
   function Rename_Options (Request : Aclida.CLI.I18n.Translation_Request) return String_Type;

end Defaults_Demo_I18n;
