-------------------------------------------------------------------------------
--  aclida_docgen - Renderer: format dispatcher (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The single format-discriminated entry point (ADR-0025, tech spec section
--  1.1/4.1): Render_Tree routes a validated Model + Tool_Options to the
--  renderer selected by Tool_Options.Format.  The shared Page/Page_Vectors/
--  Render_Results types are owned by this unit's spec, so Writer.Write_Pages
--  and the exit mapping stay format-blind.

with Aclida_Docgen.Man_Renderer;
with Aclida_Docgen.Markdown_Renderer;

package body Aclida_Docgen.Renderer
  with SPARK_Mode => Off
is

   --  @relation(FUNC-MKDN-001)
   --  @relation(FUNC-MKDN-003)
   --  @relation(REQ-MKDN-001)
   --  @relation(REQ-MKDN-006)
   function Render_Tree
     (Document     : Aclida_Docgen.Model.Document;
      Tool_Options : Aclida_Docgen.Options.Tool_Options) return Render_Results.Result
   is
   begin
      case Tool_Options.Format is
         when Aclida_Docgen.Options.Format_Man =>
            return
              Aclida_Docgen.Man_Renderer.Render_Man_Tree
                (Document, Tool_Options);
         when Aclida_Docgen.Options.Format_Markdown =>
            return
              Aclida_Docgen.Markdown_Renderer.Render_Markdown_Tree
                (Document, Tool_Options);
      end case;
   end Render_Tree;

end Aclida_Docgen.Renderer;
