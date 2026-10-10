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
--    * Expose the number of sections and each section by reference (no
--      12-31 MB Section_Vector copy and no exposure of the private
--      Section_Vector type)
--    * Expose the document Width and App_Name
--    * Expose the live-document and live-merged-list counters so the release
--      tests can assert no object survives a raising section renderer
--
--  Design Notes:
--    This package is deliberately undocumented in the user guide, is not
--    re-exported publicly, and — since Track 2 / A23 (W2-RL3) — is compiled
--    by the TEST project (`libs/cli/tests/src`), not shipped in the library.
--    It is a child of Aclida.CLI.Help, so it can see the package private part
--    (the full IR record and the private Section_Vectors).  Its visible part
--    names only public types (Help_Section, Help_Document, String_Type), so a
--    `with` of this unit in the test suite needs no private visibility.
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

   --  A section of a built document, by reference (bounded to one section,
   --  not the whole document).
   type Help_Section_Access is access constant Aclida.CLI.Help.Help_Section;

   --  Number of sections in a built document.
   --  @param Document A built (or being-built) document handle
   --  @return The number of sections
   function Section_Count (Document : Aclida.CLI.Help.Help_Document) return Natural;

   --  The section at Index, by reference.
   --  @param Document A built (or being-built) document handle
   --  @param Index    A section position, 1 .. Section_Count (Document)
   --  @return The indexed section
   function Section_Reference
     (Document : Aclida.CLI.Help.Help_Document; Index : Positive) return Help_Section_Access;

   --  The document's target rendering width.
   function Width (Document : Aclida.CLI.Help.Help_Document) return Positive;

   --  The program name carried by the document.
   function App_Name (Document : Aclida.CLI.Help.Help_Document) return String_Type;

   --  Number of help IRs currently allocated but not freed.  The builder
   --  increments it, Help.Free decrements it.  A Root_Command.Generate_Help
   --  call, normal or raising, must leave it unchanged.
   function Live_Document_Count return Natural;

   --  Number of renderer merged definition lists currently allocated but not
   --  freed.  Help.Renderer increments it per entries section / group and
   --  decrements it when the temporary list is released.  A render, normal
   --  or raising, must leave it unchanged.
   function Live_Merged_List_Count return Natural;

end Aclida.CLI.Help.Test_Seam;
