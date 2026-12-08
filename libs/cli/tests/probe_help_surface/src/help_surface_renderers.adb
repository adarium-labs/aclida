-------------------------------------------------------------------------------
--  Help_Surface_Renderers - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Help.Renderer;

with Aclida_Test_Terminal;

package body Help_Surface_Renderers is

   function Facade_Renderer
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida_Test_Terminal.Terminal_Buffer
   is
      Acc : String_Type := Aclida.CLI.Help.Title_Of (Document, Section);
   begin
      Acc := Acc & To_String_Type (String'(1 => ASCII.LF));
      for G in 1 .. Aclida.CLI.Help.Group_Count (Document, Section) loop
         for I in 1 .. Aclida.CLI.Help.Entry_Count (Document, Section, G) loop
            Acc :=
              Acc
              & Aclida.CLI.Help.Entry_At (Document, Section, G, I).Left_Column
              & To_String_Type (String'(1 => ASCII.LF));
         end loop;
      end loop;
      return Aclida_Test_Terminal.Plain (Acc);
   end Facade_Renderer;

end Help_Surface_Renderers;
