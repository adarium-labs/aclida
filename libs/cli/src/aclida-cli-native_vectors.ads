-------------------------------------------------------------------------------
--  Aclida.CLI.Native_Vectors - Vectors of native argument octets
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  A vector of arguments as the process received them: arbitrary octets.
--
--  @description
--  Each element holds the octets of one argument, with no UTF-8 predicate: an
--  element may hold ill-formed sequences, as an operating-system argument may.
--  This is the argument type of the explicit-argv overloads of
--  Aclida.CLI.Commands.Root_Command.Run. The text value of an argument is
--  derived from its octets by the same ingress code as the process argv
--  (each ill-formed subpart replaced by U+FFFD, ADR-0045 section 4). The raw
--  value is given by Get_Raw_Value (Aclida.CLI.Types.Constrained.Strings)
--  (rule: ADR-0045 section 4).
--
--  The vector is private (ADR-0045 section 4, decision A2): it is backed by a
--  SPARKlib formal vector, so only the operations below are visible. An
--  element comes back with lower bound 1.
--
--  External Effects: None
--  Thread Safety: As Ada.Containers.Indefinite_Vectors
--  SPARK Status: SPARK_Mode => On (proved, no unproved check)

with Ada.Containers;

private with SPARK.Containers.Formal.Unbounded_Vectors;

package Aclida.CLI.Native_Vectors
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   --  The arguments, in order, as octets.
   type Vector is private with Default_Initial_Condition => Length (Vector) = 0;

   --  The number of arguments a vector holds at most.
   MAXIMUM_LENGTH : constant Ada.Containers.Count_Type := Ada.Containers.Count_Type (Positive'Last);

   --  An empty vector.
   function Empty_Vector return Vector
   with Global => null, Post => Length (Empty_Vector'Result) = 0;

   --  The number of arguments.
   function Length (Container : Vector) return Ada.Containers.Count_Type
   with Global => null;

   --  The octets of the argument at Index, with lower bound 1.
   function Element (Container : Vector; Index : Positive) return String
   with Global => null, Pre => Index <= Natural (Length (Container)), Post => Element'Result'First = 1;

   --  Appends Item after the last argument. The vector must not be full.
   procedure Append (Container : in out Vector; Item : String)
   with
     Global => null,
     Pre    => Length (Container) < MAXIMUM_LENGTH,
     Post   =>
       Length (Container) = Length (Container'Old) + 1
       and then Element (Container, Positive (Length (Container))) = Item
       and then (for all I in 1 .. Natural (Length (Container'Old)) =>
                   Natural (I) <= Natural (Length (Container))
                   and then Element (Container, Positive (I)) = Element (Container'Old, Positive (I)));

private

   package Octets is new SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => String);

   type Vector is record
      Items : Octets.Vector;
   end record;

   function Length (Container : Vector) return Ada.Containers.Count_Type
   is (Octets.Length (Container.Items));

   --  Item with lower bound 1 (the octets of an argument, whatever their bounds).
   function Rebase (Item : String) return String
   with Global => null, Post => Rebase'Result'First = 1 and then Rebase'Result = Item;

   --  An expression function, so that proof sees the stored octets of Append.
   function Element (Container : Vector; Index : Positive) return String
   is (Rebase (Octets.Element (Container.Items, Index)));

end Aclida.CLI.Native_Vectors;
