-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Stored_String_Vectors
  with SPARK_Mode
is

   --  Decodes stored octets into the backend text. The stored text is well-formed by
   --  the Stored_String invariant, so the decode succeeds; there is no fallback.
   function Decode_Stored (Text : Aclida.UTF_8.UTF_8_String) return String_Type is
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (Text);
   begin
      pragma Assert (Is_Ok (Decoded), "stored text is well-formed UTF-8");
      return Get_Value (Decoded);
   end Decode_Stored;

   function Element (Container : Vector; Index : Positive) return String_Type is
   begin
      return Decode_Stored (Aclida.UTF_8_Storage.Value (Stored.Element (Container, Index)));
   end Element;

   function First_Element (Container : Vector) return String_Type is
   begin
      return Decode_Stored (Aclida.UTF_8_Storage.Value (Stored.First_Element (Container)));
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
      Stored.Append (Container, Aclida.UTF_8_Storage.To_Stored (To_UTF_8 (Item)));
   end Append;

   procedure Append_Text (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Stored.Append (Container, Aclida.UTF_8_Storage.To_Stored (Item));
   end Append_Text;

   procedure Clear (Container : in out Vector) is
   begin
      Stored.Clear (Container);
   end Clear;

end Aclida.CLI.Stored_String_Vectors;
