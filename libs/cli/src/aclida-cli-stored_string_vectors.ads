-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Vectors of stored argument values (D-T2, A-T2-1): Stored_String elements,
--  with String_Type and UTF-8 reading operations.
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

with Ada.Containers;
with SPARK.Containers.Formal.Unbounded_Vectors;
with String_Types; use String_Types;
with Aclida.UTF_8;
with Aclida.UTF_8_Storage;

private package Aclida.CLI.Stored_String_Vectors
  with SPARK_Mode
is

   package Stored is new
     SPARK.Containers.Formal.Unbounded_Vectors
       (Index_Type   => Positive,
        Element_Type => Aclida.UTF_8_Storage.Stored_String,
        "="          => Aclida.UTF_8_Storage."=");

   subtype Vector is Stored.Vector;

   Empty_Vector : constant Vector := Stored.Empty_Vector;

   function Length (Container : Vector) return Ada.Containers.Count_Type
   is (Stored.Length (Container))
   with Global => null;

   function Is_Empty (Container : Vector) return Boolean
   is (Stored.Is_Empty (Container))
   with Global => null;

   --  Stored text at Index as String_Type.
   function Element (Container : Vector; Index : Positive) return String_Type
   with Global => null, Pre => Index <= Natural (Length (Container));

   --  First stored text as String_Type.
   function First_Element (Container : Vector) return String_Type
   with Global => null, Pre => not Is_Empty (Container);

   function Extended_Index (Index : Positive) return Positive
   is (Index)
   with Global => null;

   --  Stored text at Index as UTF-8 text (lower bound 1).
   function Text_At (Container : Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Text_At'Result'First = 1;

   --  First stored text as UTF-8 text (lower bound 1).
   function First_Text (Container : Vector) return Aclida.UTF_8.UTF_8_String
   with Global => null, Pre => not Is_Empty (Container), Post => First_Text'Result'First = 1;

   --  Appends Item. Item must be well-formed UTF-8 (checked by the caller).
   procedure Append (Container : in out Vector; Item : String_Type)
   with Global => null, Pre => Aclida.UTF_8.Is_Well_Formed (To_UTF_8 (Item));

   --  Appends Item, which is already well-formed UTF-8 (the seams substitute with
   --  Aclida.UTF_8.Substitution.To_Well_Formed first).
   procedure Append_Text (Container : in out Vector; Item : Aclida.UTF_8.UTF_8_String)
   with Global => null;

   procedure Clear (Container : in out Vector)
   with Global => null;

end Aclida.CLI.Stored_String_Vectors;
