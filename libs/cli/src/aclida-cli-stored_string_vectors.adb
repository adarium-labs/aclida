-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Stored_String_Vectors
  with SPARK_Mode
is

   function Element (Container : Vector; Index : Positive) return String_Type is
   begin
      return To_String_Type (Aclida.UTF_8_Storage.Value (Stored.Element (Container, Index)));
   end Element;

   function First_Element (Container : Vector) return String_Type is
   begin
      return To_String_Type (Aclida.UTF_8_Storage.Value (Stored.First_Element (Container)));
   end First_Element;

   function Text_At (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Stored.Element (Container, Index));
   end Text_At;

   function First_Text (Container : Vector) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8_Storage.Value (Stored.First_Element (Container));
   end First_Text;

   procedure Append (Container : in out Vector; Item : String_Type) is
   begin
      Stored.Append (Container, Aclida.UTF_8_Storage.To_Stored (Ada.Strings.Unbounded.To_String (Item)));
   end Append;

   procedure Clear (Container : in out Vector) is
   begin
      Stored.Clear (Container);
   end Clear;

end Aclida.CLI.Stored_String_Vectors;
