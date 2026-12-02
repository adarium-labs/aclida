-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Private owned storage for UTF-8 text, with well-formedness as a type
--  invariant.
--
--  @description
--  A Dynamic_Predicate protects parameters and results, not record
--  components. Stored_String is the stored form for text under this
--  contract (Aclida units adopt it lot by lot, ADR-0045): its type invariant
--  states that the octets are well-formed UTF-8
--  (ADR-0045 section 3, option S2). GNATprove assumes the invariant on the
--  inputs of the subprograms below and proves it on their outputs, so Value
--  returns a UTF_8_String with a proof, not a run-time check.
--
--  The package is a private child of Aclida: only bodies and private parts
--  of Aclida units can name it, so the storage model is not part of the
--  public interface (decision D2). The full view is Unbounded_String; its
--  GNAT 16.1.0 content contracts (a-strunb.ads) are trusted, as they are
--  today on the standard anystrings backend.

with Aclida.UTF_8;

private with Ada.Strings.Unbounded;

private package Aclida.UTF_8_Storage
  with SPARK_Mode, Always_Terminates
is

   type Stored_String is private with Default_Initial_Condition => Length (Stored_String) = 0;

   --  Number of octets of the stored text.
   function Length (Item : Stored_String) return Natural
   with Global => null;

   --  The stored text, with lower bound 1.
   function Value (Item : Stored_String) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Value'Result'First = 1 and then Value'Result'Length = Length (Item);

   --  Equality of the stored text (octets). Needed by the generic containers
   --  whose element type is Stored_String (SPARK formal vectors take "=").
   overriding
   function "=" (Left, Right : Stored_String) return Boolean
   with Global => null;

   --  Stores a copy of Item.
   function To_Stored (Item : Aclida.UTF_8.UTF_8_String) return Stored_String
   with Global => null, Post => Value (To_Stored'Result) = Item;

   --  Appends Item to the stored text. The precondition is the length check
   --  of the result; there is no truncation.
   procedure Append (Target : in out Stored_String; Item : Aclida.UTF_8.UTF_8_String)
   with
     Global => null,
     Pre    => Item'Length <= Natural'Last - Length (Target),
     Post   => Value (Target) = Value (Target)'Old & Item;

private

   type Stored_String is record
      Bytes : Ada.Strings.Unbounded.Unbounded_String;
   end record
   with Type_Invariant => Aclida.UTF_8.Is_Well_Formed (Ada.Strings.Unbounded.To_String (Bytes));

   function Length (Item : Stored_String) return Natural
   is (Ada.Strings.Unbounded.Length (Item.Bytes));

end Aclida.UTF_8_Storage;
