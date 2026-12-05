-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Anystrings_UTF_8_Replace;

package body Aclida.CLI.Stored_String_Vectors
  with SPARK_Mode
is

   --  Decodes stored octets into the backend text. The stored text is well-formed by the
   --  Stored_String invariant, so Decode_Replacing replaces nothing: it is the exact decode,
   --  and it is total (no failure branch to assume away).
   function Decode_Stored (Text : Aclida.UTF_8.UTF_8_String) return String_Type
   is (From_Wide_Wide_String (Anystrings_UTF_8_Replace.Decode_Replacing (Text)));

   function Element (Container : Vector; Index : Positive) return String_Type is
   begin
      return Decode_Stored (Text_At (Container, Index));
   end Element;

   function First_Element (Container : Vector) return String_Type is
   begin
      return Decode_Stored (Text_At (Container, 1));
   end First_Element;

   function First_Text (Container : Vector) return Aclida.UTF_8.UTF_8_String is
   begin
      return Text_At (Container, 1);
   end First_Text;

   function Rebased (Item : String) return String is
      subtype Result_Range is String (1 .. Item'Length);
   begin
      return Result_Range (Item);
   end Rebased;

   procedure Append_Ingress (Container : in out Vector; Text : Aclida.UTF_8.UTF_8_String; Native : String) is
   begin
      if Native = Text then
         Raw_Strings.Append (Container.Raws, "");
      else
         Raw_Strings.Append (Container.Raws, Native);
      end if;
      Stored.Append (Container.Texts, Aclida.UTF_8_Storage.To_Stored (Text));
   end Append_Ingress;

   --  A text appended with no ingress keeps no raw copy: it is its own native value.
   procedure Append_Text (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Append_Ingress (Container, Item, Item);
   end Append_Text;

   procedure Append (Container : in out Vector; Item : String_Type) is
   begin
      Append_Text (Container, To_UTF_8 (Item));
   end Append;

   function Rebase (Item : String) return String is
      subtype Result_Range is String (1 .. Item'Length);
   begin
      return Result_Range (Item);
   end Rebase;

   procedure Set_Last_Raw (Container : in out Vector; Raw : String) is
      Index : constant Positive := Positive (Length (Container));
   begin
      Raw_Strings.Replace_Element (Container.Raws, Index, Raw);
   end Set_Last_Raw;

   procedure Clear (Container : in out Vector) is
   begin
      Stored.Clear (Container.Texts);
      Raw_Strings.Clear (Container.Raws);
   end Clear;

end Aclida.CLI.Stored_String_Vectors;
