-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Private owned storage of well-formed UTF-8 text with a length bound
--  (private, SPARK, ADR-0045, human decisions A-U5b-2 and O-U5b-23).
--
--  @description
--  Two stores: Failure_Store holds one failure text (at most
--  MAX_FAILURE_TEXT_LENGTH octets), Key_Store holds the dedupe key of the later
--  texts (at most MAX_REPORTED_TEXTS_LENGTH octets). The length bound is the
--  type invariant of each store, and it is proved here, in this small unit:
--  Aclida.CLI.Context keeps its texts in these stores and reaches them only
--  through the contracts below, so the bound does not spread into the records
--  of the context. The unit is a private child of Aclida.CLI: the stores are
--  not part of the public interface.

with Aclida.UTF_8;
with Aclida.UTF_8_Storage;

private package Aclida.CLI.Bounded_Stored_Text
  with SPARK_Mode => On, Always_Terminates
is

   MAX_STORED_FAILURE_OCTETS : constant := 65_536;
   MAX_STORED_KEY_OCTETS     : constant := 262_144;

   ---------------------------------------------------------------------------
   --  Failure_Store: at most MAX_STORED_FAILURE_OCTETS octets.
   ---------------------------------------------------------------------------

   --  A failure text. The default is the empty text.
   type Failure_Store is private with Default_Initial_Condition => Failure_Length (Failure_Store) = 0;

   --  Number of octets of the stored text; never more than MAX_STORED_FAILURE_OCTETS.
   function Failure_Length (Item : Failure_Store) return Natural
   with Global => null, Post => Failure_Length'Result <= MAX_STORED_FAILURE_OCTETS;

   --  The stored text, with lower bound 1 and the length of the store.
   function Failure_Value (Item : Failure_Store) return Aclida.UTF_8.UTF_8_String
   with
     Global => null,
     Post   => Failure_Value'Result'First = 1 and then Failure_Value'Result'Length = Failure_Length (Item);

   --  A store holding a copy of Item. Item must fit in MAX_STORED_FAILURE_OCTETS.
   function To_Failure_Store (Item : Aclida.UTF_8.UTF_8_String) return Failure_Store
   with
     Global => null,
     Pre    => Item'Length <= MAX_STORED_FAILURE_OCTETS,
     Post   => Failure_Value (To_Failure_Store'Result) = Item;

   --  Appends Item to the stored text. Item must fit in what is left of the bound.
   procedure Append_Failure (Target : in out Failure_Store; Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Item'Length <= MAX_STORED_FAILURE_OCTETS - Failure_Length (Target),
     Post   => Failure_Value (Target) = Failure_Value (Target)'Old & Item;

   ---------------------------------------------------------------------------
   --  Key_Store: at most MAX_STORED_KEY_OCTETS octets.
   ---------------------------------------------------------------------------

   --  A dedupe key. The default is the empty text.
   type Key_Store is private with Default_Initial_Condition => Key_Length (Key_Store) = 0;

   --  Number of octets of the stored key; never more than MAX_STORED_KEY_OCTETS.
   function Key_Length (Item : Key_Store) return Natural
   with Global => null, Post => Key_Length'Result <= MAX_STORED_KEY_OCTETS;

   --  The stored key, with lower bound 1 and the length of the store.
   function Key_Value (Item : Key_Store) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Key_Value'Result'First = 1 and then Key_Value'Result'Length = Key_Length (Item);

   --  A store holding a copy of Item. Item must fit in MAX_STORED_KEY_OCTETS.
   function To_Key_Store (Item : Aclida.UTF_8.UTF_8_String) return Key_Store
   with Global => null, Pre => Item'Length <= MAX_STORED_KEY_OCTETS, Post => Key_Value (To_Key_Store'Result) = Item;

   --  Appends Item to the stored key. Item must fit in what is left of the bound.
   procedure Append_Key (Target : in out Key_Store; Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Item'Length <= MAX_STORED_KEY_OCTETS - Key_Length (Target),
     Post   => Key_Value (Target) = Key_Value (Target)'Old & Item;

private

   type Failure_Store is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record
   with Type_Invariant => Aclida.UTF_8_Storage.Length (Text) <= MAX_STORED_FAILURE_OCTETS;

   function Failure_Length (Item : Failure_Store) return Natural
   is (Aclida.UTF_8_Storage.Length (Item.Text));

   type Key_Store is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record
   with Type_Invariant => Aclida.UTF_8_Storage.Length (Text) <= MAX_STORED_KEY_OCTETS;

   function Key_Length (Item : Key_Store) return Natural
   is (Aclida.UTF_8_Storage.Length (Item.Text));

end Aclida.CLI.Bounded_Stored_Text;
