-------------------------------------------------------------------------------
--  I18n_Extract.Walk - Seam Call Scan of One Analysis Unit
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: I18n_Extract.Walk
--
--  Purpose: One analysis unit in: traverse its tree and record every
--  Aclida.CLI.I18n.Call_Sites consultation the tree carries.
--
--  Responsibilities:
--    * Recognize the four consultations (Tr, Tr_Template, Tr_Template_ST,
--      Tr_Plural) through any qualification and local renames: the callee
--      prefix resolves syntactically (P_Referenced_Decl) to the Call_Sites
--      declaration, which P_Fully_Qualified_Name names canonically.
--    * Map the actuals to the formals by name or position (the same
--      parameter orders as the Call_Sites specs).
--    * Certify string actuals static: unwrap To_String_Type calls,
--      String'(...) qualifiers and "&" chains down to string literals.
--    * Classify: a static framework msgid feeds the skeleton; a dynamic
--      msgid is application-catalogue only when by design (pass-through
--      app-text or a Config-derived Tr_Template_ST) and an extraction
--      failure otherwise.

with Libadalang.Analysis; use Libadalang.Analysis;

package I18n_Extract.Walk is

   procedure Unit (Base_Dir : String; Source : Analysis_Unit);
   --  Scan one successfully parsed analysis unit into the skeleton.
   --  @param Base_Dir The directory the #: references are relative to
   --  @param Source The unit to scan

   function Extraction_Failed return Boolean;
   --  Whether any extraction failure was met so far.
   --  @return True when at least one call failed extraction

   procedure Report_Failures;
   --  Write every failure so far to the standard error stream.

end I18n_Extract.Walk;
