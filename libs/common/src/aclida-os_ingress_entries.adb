-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Entries
  with SPARK_Mode
is

   function Cut (Text : Wide_String) return Entry_Cut is
   begin
      if Text'Length = 0 or else Text (Text'First) = '=' then
         return (Visible => False, Separator => 0);
      end if;

      for I in Text'Range loop
         pragma Loop_Invariant (for all J in Text'First .. I - 1 => Text (J) /= '=');
         if Text (I) = '=' then
            return (Visible => True, Separator => I);
         end if;
      end loop;

      return (Visible => False, Separator => 0);
   end Cut;

end Aclida.OS_Ingress_Entries;
