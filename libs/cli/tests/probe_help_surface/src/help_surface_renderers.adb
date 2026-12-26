-------------------------------------------------------------------------------
--  Help_Surface_Renderers - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Help.Renderer;

with Aclida.UTF_8;

package body Help_Surface_Renderers is

   function Facade_Renderer
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida.Terminal.Terminal_Buffer
   is
      Acc : String_Type := To_String_Type (Aclida.CLI.Help.Title_Of (Document, Section));
   begin
      Acc := Acc & To_String_Type (String'(1 => ASCII.LF));
      for G in 1 .. Aclida.CLI.Help.Group_Count (Document, Section) loop
         for I in 1 .. Aclida.CLI.Help.Entry_Count (Document, Section, G) loop
            Acc :=
              Acc
              & To_String_Type (Aclida.CLI.Help.Left_Column_Of (Aclida.CLI.Help.Entry_At (Document, Section, G, I)))
              & To_String_Type (String'(1 => ASCII.LF));
         end loop;
      end loop;
      return Aclida.Terminal.Plain (Aclida.UTF_8.UTF_8_String (String_Types.To_UTF_8 (Acc)));
   end Facade_Renderer;

end Help_Surface_Renderers;
