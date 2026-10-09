-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Test_Seam - Internal full-IR view for the test suite
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Test_Seam
--
--  Purpose:
--    Internal seam (same convention as Aclida.CLI.Help.Builder.Test_Seam):
--    it exposes the full IR of an opaque Help_Document handle to the AUnit
--    suite only.  Applications never see the components of the document —
--    they reach help through Root_Command.Generate_Help and custom section
--    renderers (Help_Section).
--
--  Responsibilities:
--    * Hand the public Section_Vector of a built document to the tests by
--      reference (no 12-31 MB copy)
--    * Expose the document Width and App_Name
--    * Expose the live-document counter so the release tests can assert no
--      document survives a raising section renderer
--
--  Design Notes:
--    This package is deliberately undocumented in the user guide and not
--    re-exported publicly.  It is a child of Aclida.CLI.Help, so it can see
--    the package private part (the full IR record).  The returned
--    Section_Vector is the public vector type, so the tests do not depend on
--    the private record shape at all.
--
--  External Effects: None
--  Thread Safety: Not applicable (test seam, single-threaded tests)
--  SPARK Status: Not applicable (test seam, SPARK_Mode => Off)
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)

package Aclida.CLI.Help.Test_Seam
  with SPARK_Mode => Off
is

   --  Reference to the ordered section vector of a built document.
   type Section_Vector_Access is access constant Aclida.CLI.Help.Section_Vector;

   --  The document's sections, by reference.
   --  @param Document A built (or being-built) document handle
   --  @return The ordered section vector
   function Sections (Document : Aclida.CLI.Help.Help_Document) return Section_Vector_Access;

   --  The document's target rendering width.
   function Width (Document : Aclida.CLI.Help.Help_Document) return Positive;

   --  The program name carried by the document.
   function App_Name (Document : Aclida.CLI.Help.Help_Document) return String_Type;

   --  Number of help IRs currently allocated but not freed.  The builder
   --  increments it, Help.Free decrements it.  A Root_Command.Generate_Help
   --  call, normal or raising, must leave it unchanged.
   function Live_Document_Count return Natural;

end Aclida.CLI.Help.Test_Seam;
