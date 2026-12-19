-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Vectors - Provable vectors of UTF-8 texts
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Value_Vectors
--
--  Purpose: The ordered texts of a one-of description (Aclida.CLI.Validation.Descriptions),
--    as a vector of Aclida.UTF_8.UTF_8_String with the provable part of the
--    Ada.Containers.Vectors surface (decision A-U5b-42).
--
--  Design Notes:
--    * Indexes are Positive and lengths Ada.Containers.Count_Type, as in
--      Ada.Containers.Vectors.  Each text is stored as a Stored_String, so the
--      octets are well-formed UTF-8 by the type invariant.
--    * A cursor is a position, as an Ada.Containers.Vectors cursor designates
--      an index.  A cursor that no longer lies within the vector does not
--      hold an element (Has_Element is False); the library never raises on a
--      stale cursor, because the Ada tampering check is not modelled.
--    * Provided: iteration (for V of, for V of reverse, cursors), Element by
--      index and by cursor, Replace_Element, the four concatenation operators
--      "&", Clear, First_Element, Last_Element, Find, Contains, Insert,
--      Delete, Append, Prepend, Empty_Vector, Length, Is_Empty.
--    * Not provided: Ada.Iterator_Interfaces, the Constant_Indexing and
--      Variable_Indexing aspects (no V (I)), the Reference types and the
--      generic sorting.
--
--  SPARK Status: SPARK (verified by GNATprove; the storage is the SPARK formal
--    Unbounded_Vectors instance of Stored_String, with the equality of the stored
--    texts as its element equality).

with Ada.Containers;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;
private with SPARK.Containers.Formal.Unbounded_Vectors;

package Aclida.CLI.Value_Vectors
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   --  The texts of the vector, in order.  Empty by default.
   type Vector is private
   with
     Default_Initial_Condition => Length (Vector) = 0,
     Iterable                  =>
       (First       => First,
        Next        => Next,
        Last        => Last,
        Previous    => Previous,
        Has_Element => Has_Element,
        Element     => Element);

   --  A position in a vector.  No_Element designates no position.
   type Cursor is private;

   No_Element : constant Cursor;

   function Empty_Vector return Vector
   with Global => null, Post => Length (Empty_Vector'Result) = 0;

   function Length (Container : Vector) return Ada.Containers.Count_Type
   with Global => null;

   function Is_Empty (Container : Vector) return Boolean
   with Global => null, Post => Is_Empty'Result = (Length (Container) = 0);

   ---------------------------------------------------------------------------
   --  Cursors and iteration
   ---------------------------------------------------------------------------

   --  True when Position designates an element of Container.
   function Has_Element (Container : Vector; Position : Cursor) return Boolean
   with Global => null;

   --  The index, within 1 .. Length (Container), of the text Position designates; 0 when Position designates no
   --  text (No_Element, or a position outside Container).  A ghost function: it states the contracts below and
   --  is not executable.
   function Position_Index (Container : Vector; Position : Cursor) return Natural
   with
     Ghost  => True,
     Global => null,
     Post   =>
       Position_Index'Result <= Natural (Length (Container))
       and then (Position_Index'Result /= 0) = Has_Element (Container, Position)
       and then (if Position = No_Element then Position_Index'Result = 0);

   --  The first position (index 1), or No_Element for an empty vector.
   function First (Container : Vector) return Cursor
   with
     Global => null,
     Post   =>
       Has_Element (Container, First'Result) = (Length (Container) > 0)
       and then (if Length (Container) > 0 then Position_Index (Container, First'Result) = 1);

   --  The last position (index Length), or No_Element for an empty vector.
   function Last (Container : Vector) return Cursor
   with
     Global => null,
     Post   =>
       Has_Element (Container, Last'Result) = (Length (Container) > 0)
       and then (if Length (Container) > 0 then Position_Index (Container, Last'Result) = Natural (Length (Container)));

   --  The position after Position (its index plus one), or No_Element past the last one.
   function Next (Container : Vector; Position : Cursor) return Cursor
   with
     Global => null,
     Post   =>
       Has_Element (Container, Next'Result)
       = (Has_Element (Container, Position)
          and then Position_Index (Container, Position) < Natural (Length (Container)))
       and then (if Has_Element (Container, Next'Result)
                 then Position_Index (Container, Next'Result) = Position_Index (Container, Position) + 1);

   --  The position before Position (its index minus one), or No_Element before the first one.
   function Previous (Container : Vector; Position : Cursor) return Cursor
   with
     Global => null,
     Post   =>
       Has_Element (Container, Previous'Result) = (Position_Index (Container, Position) > 1)
       and then (if Has_Element (Container, Previous'Result)
                 then Position_Index (Container, Previous'Result) = Position_Index (Container, Position) - 1);

   ---------------------------------------------------------------------------
   --  Element access
   ---------------------------------------------------------------------------

   --  The text at Index.
   function Element (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Index <= Natural (Length (Container));

   --  The text at Position: the text at its index.
   function Element (Container : Vector; Position : Cursor) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => Has_Element (Container, Position),
     Post   => Element'Result = Element (Container, Position_Index (Container, Position));

   --  Replaces the text at Index; the length is unchanged.
   procedure Replace_Element (Container : in out Vector; Index : Positive; New_Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Index <= Natural (Length (Container)),
     Post   =>
       Length (Container) = Length (Container)'Old
       and then Element (Container, Index) = New_Item
       and then (for all I in 1 .. Natural (Length (Container)) =>
                   (if I /= Index then Element (Container, I) = Element (Container'Old, I)));

   --  Replaces the text at Position; the length is unchanged, and the text at every other index is unchanged.
   procedure Replace_Element (Container : in out Vector; Position : Cursor; New_Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Has_Element (Container, Position),
     Post   =>
       Length (Container) = Length (Container)'Old
       and then Has_Element (Container, Position)
       and then Element (Container, Position) = New_Item
       and then (for all I in 1 .. Natural (Length (Container)) =>
                   (if I /= Position_Index (Container'Old, Position)
                    then Element (Container, I) = Element (Container'Old, I)));

   --  The first and the last text; the vector is not empty.
   function First_Element (Container : Vector) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => not Is_Empty (Container), Post => First_Element'Result = Element (Container, 1);

   function Last_Element (Container : Vector) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Pre    => not Is_Empty (Container),
     Post   => Last_Element'Result = Element (Container, Natural (Length (Container)));

   ---------------------------------------------------------------------------
   --  Searching
   ---------------------------------------------------------------------------

   --  The position of the first text equal to Item, or No_Element: no text before the result is equal to Item.
   function Find (Container : Vector; Item : Aclida.UTF_8.UTF_8_String) return Cursor
   with
     Global => null,
     Post   =>
       (if Has_Element (Container, Find'Result)
        then
          Element (Container, Find'Result) = Item
          and then (for all I in 1 .. Position_Index (Container, Find'Result) - 1 => Element (Container, I) /= Item))
       and then (if not Has_Element (Container, Find'Result)
                 then (for all I in 1 .. Natural (Length (Container)) => Element (Container, I) /= Item));

   --  True when some text of the vector is equal to Item (the position of Find is held).
   function Contains (Container : Vector; Item : Aclida.UTF_8.UTF_8_String) return Boolean
   with Global => null, Post => Contains'Result = Has_Element (Container, Find (Container, Item));

   ---------------------------------------------------------------------------
   --  Modification
   ---------------------------------------------------------------------------

   procedure Clear (Container : in out Vector)
   with Global => null, Post => Length (Container) = 0;

   --  Inserts Count copies of New_Item before Before (Length + 1 appends).
   procedure Insert
     (Container : in out Vector;
      Before    : Positive;
      New_Item  : Aclida.UTF_8.UTF_8_String;
      Count     : Ada.Containers.Count_Type := 1)
   with
     Global => null,
     Pre    =>
       Natural (Count) <= Natural'Last - Natural (Length (Container))
       and then Before - 1 <= Natural (Length (Container)),
     Post   =>
       Length (Container) = Length (Container)'Old + Count
       and then (for all I in 1 .. Before - 1 => Element (Container, I) = Element (Container'Old, I))
       and then (for all I in 1 .. Natural (Length (Container)) =>
                   (if I >= Before and then I - Before < Natural (Count) then Element (Container, I) = New_Item))
       and then (for all I in 1 .. Natural (Length (Container'Old)) =>
                   (if I >= Before then Element (Container, I + Natural (Count)) = Element (Container'Old, I)));

   --  Deletes Count texts from Index, or up to the last one.
   procedure Delete (Container : in out Vector; Index : Positive; Count : Ada.Containers.Count_Type := 1)
   with
     Global => null,
     Pre    => Index <= Natural (Length (Container)),
     Post   =>
       Length (Container) <= Length (Container)'Old
       and then Natural (Length (Container)) >= Index - 1
       and then (for all I in 1 .. Index - 1 => Element (Container, I) = Element (Container'Old, I))
       and then (for all I in Index .. Natural (Length (Container)) =>
                   Element (Container, I)
                   = Element (Container'Old, I + (Natural (Length (Container'Old)) - Natural (Length (Container)))));

   --  Appends Count copies of New_Item at the end.
   procedure Append
     (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String; Count : Ada.Containers.Count_Type := 1)
   with
     Global => null,
     Pre    => Length (Container) <= Ada.Containers.Count_Type'Last - Count,
     Post   =>
       Length (Container) = Length (Container)'Old + Count
       and then (for all I in 1 .. Natural (Length (Container'Old)) =>
                   Element (Container, I) = Element (Container'Old, I))
       and then (for all I in 1 .. Natural (Length (Container)) =>
                   (if I > Natural (Length (Container'Old)) then Element (Container, I) = New_Item));

   --  Inserts Count copies of New_Item at the start.
   procedure Prepend
     (Container : in out Vector; New_Item : Aclida.UTF_8.UTF_8_String; Count : Ada.Containers.Count_Type := 1)
   with
     Global => null,
     Pre    => Length (Container) <= Ada.Containers.Count_Type'Last - Count,
     Post   =>
       Length (Container) = Length (Container)'Old + Count
       and then (for all I in 1 .. Natural (Count) => Element (Container, I) = New_Item)
       and then (for all I in 1 .. Natural (Length (Container'Old)) =>
                   Element (Container, I + Natural (Count)) = Element (Container'Old, I));

   ---------------------------------------------------------------------------
   --  Concatenation
   ---------------------------------------------------------------------------

   --  The texts of Left come first, in order, then the texts of Right.
   function "&" (Left, Right : Vector) return Vector
   with
     Global => null,
     Pre    => Length (Left) <= Ada.Containers.Count_Type'Last - Length (Right),
     Post   =>
       Length ("&"'Result) = Length (Left) + Length (Right)
       and then (for all I in 1 .. Natural (Length (Left)) => Element ("&"'Result, I) = Element (Left, I))
       and then (for all I in 1 .. Natural (Length (Right)) =>
                   Element ("&"'Result, Natural (Length (Left)) + I) = Element (Right, I));

   --  Left, then the text Right at index Length (Left) + 1.
   function "&" (Left : Vector; Right : Aclida.UTF_8.UTF_8_String) return Vector
   with
     Global => null,
     Pre    => Length (Left) < Ada.Containers.Count_Type'Last,
     Post   =>
       Length ("&"'Result) = Length (Left) + 1
       and then (for all I in 1 .. Natural (Length (Left)) => Element ("&"'Result, I) = Element (Left, I))
       and then Element ("&"'Result, Natural (Length (Left)) + 1) = Right;

   --  The text Left at index 1, then the texts of Right, in order.
   function "&" (Left : Aclida.UTF_8.UTF_8_String; Right : Vector) return Vector
   with
     Global => null,
     Pre    => Length (Right) < Ada.Containers.Count_Type'Last,
     Post   =>
       Length ("&"'Result) = Length (Right) + 1
       and then Element ("&"'Result, 1) = Left
       and then (for all I in 1 .. Natural (Length (Right)) => Element ("&"'Result, I + 1) = Element (Right, I));

   --  The text Left at index 1, then the text Right at index 2.
   function "&" (Left, Right : Aclida.UTF_8.UTF_8_String) return Vector
   with
     Global => null,
     Post   => Length ("&"'Result) = 2 and then Element ("&"'Result, 1) = Left and then Element ("&"'Result, 2) = Right;

private

   function Same_Text (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Stored is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Text);

   type Vector is record
      Texts : Stored.Vector;
   end record;

   --  A position: 0 for No_Element, else the index it designates.
   type Cursor is new Natural;

   No_Element : constant Cursor := 0;

end Aclida.CLI.Value_Vectors;
