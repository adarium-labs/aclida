-------------------------------------------------------------------------------
--  Aclida.CLI.Native_Vectors - Vectors of native argument octets
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Native_Vectors
  with SPARK_Mode
is

   function Rebase (Item : String) return String is
      Result : constant String (1 .. Item'Length) := Item;
   begin
      return Result;
   end Rebase;

   function Empty_Vector return Vector is
   begin
      return (Items => Octets.Empty_Vector);
   end Empty_Vector;

   procedure Append (Container : in out Vector; Item : String) is
   begin
      Octets.Append (Container.Items, Item);
   end Append;

end Aclida.CLI.Native_Vectors;
