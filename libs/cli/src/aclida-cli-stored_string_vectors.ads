-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Vectors of stored argument values (D-T2, A-T2-1): Stored_String elements,
--  with String_Type and UTF-8 reading operations, and the raw copies of the
--  values the ingress replaced something in (ADR-0045 section 4).
--
--  @description
--  Constrained-string arguments keep their typed values here. Elements are
--  Aclida.UTF_8_Storage.Stored_String, so the octets are well-formed UTF-8 by
--  the type invariant. The String_Type operations serve the existing readers;
--  Text_At and First_Text return the text as Aclida.UTF_8.UTF_8_String with a
--  proof of well-formedness (ADR-0045 section 4).
--
--  Appending a String_Type value is a precondition: callers check
--  Aclida.UTF_8.Is_Well_Formed first and reject the value with a message
--  (no truncation, no replacement).
--
--  The ingress seams append with Append_Ingress: the text, already replaced
--  with Aclida.UTF_8.Substitution.To_Well_Formed, and the native octets. The
--  raw octets the ingress stored are kept, possibly ill-formed, only when they differ from the
--  text; Raw_At returns them, or the text when none are kept (Get_Raw_Value).
--  A parallel vector of String holds one entry per text: the kept octets, or
--  empty for "no raw copy". An empty native value has an empty text, so an
--  empty entry is never a kept copy.

with Ada.Containers;
with String_Types; use String_Types;
with Aclida.UTF_8;
with Aclida.UTF_8_Storage;

private with SPARK.Containers.Formal.Unbounded_Vectors;

private package Aclida.CLI.Stored_String_Vectors
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   --  The stored texts, in order, with their raw copies.
   type Vector is private with Default_Initial_Condition => Length (Vector) = 0;

   Empty_Vector : constant Vector;

   --  The number of texts a vector holds at most.
   MAXIMUM_LENGTH : constant Ada.Containers.Count_Type := Ada.Containers.Count_Type (Positive'Last);

   function Length (Container : Vector) return Ada.Containers.Count_Type
   with Global => null;

   function Is_Empty (Container : Vector) return Boolean
   is (Length (Container) = 0)
   with Global => null;

   --  Stored text at Index as String_Type.
   function Element (Container : Vector; Index : Positive) return String_Type
   with Global => null, Pre => Index <= Natural (Length (Container));

   --  First stored text as String_Type.
   function First_Element (Container : Vector) return String_Type
   with Global => null, Pre => not Is_Empty (Container);

   --  Stored text at Index as UTF-8 text (lower bound 1).
   function Text_At (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Text_At'Result'First = 1;

   --  First stored text as UTF-8 text (lower bound 1).
   function First_Text (Container : Vector) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => not Is_Empty (Container), Post => First_Text'Result'First = 1;

   --  Raw value at Index (lower bound 1): the raw octets the ingress stored when a raw copy is kept,
   --  else the stored text.
   function Raw_At (Container : Vector; Index : Positive) return String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Raw_At'Result'First = 1;

   --  Appends Item. Item must be well-formed UTF-8 (checked by the caller).
   procedure Append (Container : in out Vector; Item : String_Type)
   with
     Global => null,
     Pre    => Aclida.UTF_8.Is_Well_Formed (To_UTF_8 (Item)) and then Length (Container) < MAXIMUM_LENGTH;

   --  Appends Item, which is already well-formed UTF-8 (the seams substitute with
   --  Aclida.UTF_8.Substitution.To_Well_Formed first).
   procedure Append_Text (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String)
   with Global => null, Pre => Length (Container) < MAXIMUM_LENGTH;

   --  Appends the ingress value: Text is the well-formed text (the seams substitute
   --  with Aclida.UTF_8.Substitution.To_Well_Formed), Native the octets the ingress
   --  received. The raw copy is kept only when Native differs from Text. An empty
   --  Native has an empty Text (the replacement of nothing is nothing).
   procedure Append_Ingress (Container : in out Vector; Text : Aclida.UTF_8.UTF_8_String; Native : String)
   with
     Global => null,
     Pre    => Length (Container) < MAXIMUM_LENGTH and then (if Native'Length = 0 then Text'Length = 0),
     Post   =>
       Length (Container) = Length (Container)'Old + 1
       and then Raw_At (Container, Natural (Length (Container))) = Native;

   --  Item with lower bound 1 (the raw octets of an ingress value, whatever their bounds).
   function Rebase (Item : String) return String
   with Global => null, Post => Rebase'Result'First = 1 and then Rebase'Result = Item;

   --  Sets the raw octets of the last text, which Append_Text or Append_Ingress has just stored. Raw is
   --  non-empty: a value the ingress received with octets (ADR-0045 section 4).
   procedure Set_Last_Raw (Container : in out Vector; Raw : String)
   with
     Global => null,
     Pre    =>
       Length (Container) in 1 .. MAXIMUM_LENGTH and then Raw'Length > 0,
     Post   => Raw_At (Container, Natural (Length (Container))) = Raw;

   procedure Clear (Container : in out Vector)
   with Global => null, Post => Length (Container) = 0;

private

   --  Equality of the stored texts: an equivalence by construction, for the formal vector.
   function Same_Text (Left, Right : Aclida.UTF_8_Storage.Stored_String) return Boolean
   is (Aclida.UTF_8_Storage.Value (Left) = Aclida.UTF_8_Storage.Value (Right));

   package Stored is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Same_Text);

   --  The raw octets the ingress stored for each text: the octets of a text the ingress replaced
   --  something in, else empty (no raw copy, ADR-0045 section 4).
   package Raw_Strings is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String);

   type Vector is record
      Texts : Stored.Vector;
      Raws  : Raw_Strings.Vector;
   end record
   with Type_Invariant => Raw_Strings.Length (Raws) = Stored.Length (Texts);

   Empty_Vector : constant Vector := (Texts => Stored.Empty_Vector, Raws => Raw_Strings.Empty_Vector);

   function Length (Container : Vector) return Ada.Containers.Count_Type
   is (Stored.Length (Container.Texts));

   function Text_At (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Stored.Element (Container.Texts, Index)));

   --  Item with lower bound 1.
   function Rebased (Item : String) return String
   with Global => null, Post => Rebased'Result'First = 1 and then Rebased'Result = Item;

   function Raw_At (Container : Vector; Index : Positive) return String
   is (if Raw_Strings.Element (Container.Raws, Index)'Length > 0
       then Rebased (Raw_Strings.Element (Container.Raws, Index))
       else Text_At (Container, Index));

end Aclida.CLI.Stored_String_Vectors;
