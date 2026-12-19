-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Vectors - Provable vectors of UTF-8 texts (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Value_Vectors
  with SPARK_Mode
is

   package Storage renames Aclida.UTF_8_Storage;

   function Empty_Vector return Vector
   is (Texts => Stored.Empty_Vector);

   function Length (Container : Vector) return Ada.Containers.Count_Type
   is (Stored.Length (Container.Texts));

   function Is_Empty (Container : Vector) return Boolean
   is (Stored.Is_Empty (Container.Texts));

   function Position_Index (Container : Vector; Position : Cursor) return Natural
   is (if Natural (Position) in 1 .. Natural (Length (Container)) then Natural (Position) else 0);

   function Has_Element (Container : Vector; Position : Cursor) return Boolean
   is (Natural (Position) in 1 .. Natural (Length (Container)));

   function First (Container : Vector) return Cursor
   is (if Length (Container) = 0 then No_Element else Cursor (1));

   function Last (Container : Vector) return Cursor
   is (if Length (Container) = 0 then No_Element else Cursor (Natural (Length (Container))));

   function Next (Container : Vector; Position : Cursor) return Cursor
   is (if Has_Element (Container, Position) and then Natural (Position) < Natural (Length (Container))
       then Cursor (Natural (Position) + 1)
       else No_Element);

   function Previous (Container : Vector; Position : Cursor) return Cursor
   is (if Has_Element (Container, Position) and then Natural (Position) > 1
       then Cursor (Natural (Position) - 1)
       else No_Element);

   function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Stored.Element (Container.Texts, Index)));

   function Element (Container : Vector; Position : Cursor) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Stored.Element (Container.Texts, Positive (Natural (Position)))));

   procedure Replace_Element (Container : in out Vector; Index : Positive; New_Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Stored.Replace_Element (Container.Texts, Index, Storage.To_Stored (New_Item));
   end Replace_Element;

   procedure Replace_Element (Container : in out Vector; Position : Cursor; New_Item : Aclida.UTF_8.UTF_8_String) is
   begin
      Stored.Replace_Element (Container.Texts, Positive (Natural (Position)), Storage.To_Stored (New_Item));
   end Replace_Element;

   function First_Element (Container : Vector) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Stored.First_Element (Container.Texts)));

   function Last_Element (Container : Vector) return Aclida.UTF_8.UTF_8_String
   is (Storage.Value (Stored.Last_Element (Container.Texts)));

   function Find (Container : Vector; Item : Aclida.UTF_8.UTF_8_String) return Cursor
   is (Cursor (Stored.Find_Index (Container.Texts, Storage.To_Stored (Item))));

   function Contains (Container : Vector; Item : Aclida.UTF_8.UTF_8_String) return Boolean
   is (Has_Element (Container, Find (Container, Item)));

   procedure Clear (Container : in out Vector) is
   begin
      Stored.Clear (Container.Texts);
   end Clear;

   procedure Insert
     (Container : in out Vector;
      Before    : Positive;
      New_Item  : Aclida.UTF_8.UTF_8_String;
      Count     : Ada.Containers.Count_Type := 1) is
   begin
      Stored.Insert (Container.Texts, Before, Storage.To_Stored (New_Item), Count);
   end Insert;

   procedure Delete (Container : in out Vector; Index : Positive; Count : Ada.Containers.Count_Type := 1) is
   begin
      Stored.Delete (Container.Texts, Index, Count);
   end Delete;

   procedure Append
     (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String; Count : Ada.Containers.Count_Type := 1) is
   begin
      Stored.Append (Container.Texts, Storage.To_Stored (New_Item), Count);
   end Append;

   procedure Prepend
     (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String; Count : Ada.Containers.Count_Type := 1) is
   begin
      Stored.Prepend (Container.Texts, Storage.To_Stored (New_Item), Count);
   end Prepend;

   function "&" (Left, Right : Vector) return Vector is
      Result : Vector := Left;
   begin
      Stored.Append_Vector (Result.Texts, Right.Texts);
      return Result;
   end "&";

   function "&" (Left : Vector; Right : Aclida.UTF_8.UTF_8_String) return Vector is
      Result : Vector := Left;
   begin
      Stored.Append (Result.Texts, Storage.To_Stored (Right));
      return Result;
   end "&";

   function "&" (Left : Aclida.UTF_8.UTF_8_String; Right : Vector) return Vector is
      Result : Vector := Right;
   begin
      Stored.Prepend (Result.Texts, Storage.To_Stored (Left));
      return Result;
   end "&";

   function "&" (Left, Right : Aclida.UTF_8.UTF_8_String) return Vector is
      Result : Vector := Empty_Vector;
   begin
      Stored.Append (Result.Texts, Storage.To_Stored (Left));
      Stored.Append (Result.Texts, Storage.To_Stored (Right));
      return Result;
   end "&";

end Aclida.CLI.Value_Vectors;
