-------------------------------------------------------------------------------
--  Translator Failure Example - Translation Callback (spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n;
with String_Types; use String_Types;

--  The translation callback of the example.  While the environment variable
--  TRANSLATOR_FAULT is set it raises on every call, so the framework's
--  containment (ADR-0042) is what the scenarios observe.  Otherwise it returns
--  the identity text.

package Translator_Failure_I18n is

   function Translate (Request : Aclida.CLI.I18n.Translation_Request) return String_Type;

end Translator_Failure_I18n;
