-------------------------------------------------------------------------------
--  Framework_Only_Negative_Translator_Failure - Must NOT compile (ADR-0042, T3-11)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  A client names the private package that holds the translator-failure state
--  (the guard, the policy and the observer). It is a private child of
--  Aclida.CLI: only the units under Aclida.CLI can with it, so a translator
--  cannot clear the guard or switch the policy to Fallback.

with Aclida.CLI.Translator_Failure;

procedure Framework_Only_Negative_Translator_Failure is
begin
   Aclida.CLI.Translator_Failure.Set_Translator_Disabled (False);
end Framework_Only_Negative_Translator_Failure;
