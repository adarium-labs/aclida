-------------------------------------------------------------------------------
--  Help_Surface_Renderers - Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Help.Renderer;

with Ada.Containers.Indefinite_Holders;
with Aclida.UTF_8;

package body Help_Surface_Renderers is

   function Facade_Renderer
     (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
      return Aclida.Terminal.Terminal_Buffer
   is
      package Text_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);
      Acc : Text_Holders.Holder := Text_Holders.To_Holder (Aclida.CLI.Help.Title_Of (Document, Section));
   begin
      Acc := Text_Holders.To_Holder (Acc.Element & String'(1 => ASCII.LF));
      for G in 1 .. Aclida.CLI.Help.Group_Count (Document, Section) loop
         for I in 1 .. Aclida.CLI.Help.Entry_Count (Document, Section, G) loop
            Acc :=
              Text_Holders.To_Holder
                (Acc.Element
                 & Aclida.CLI.Help.Left_Column_Of (Aclida.CLI.Help.Entry_At (Document, Section, G, I))
                 & String'(1 => ASCII.LF));
         end loop;
      end loop;
      return Aclida.Terminal.Plain (Acc.Element);
   end Facade_Renderer;

end Help_Surface_Renderers;
