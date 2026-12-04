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
--  value keeps the octets received only when the value is bound directly from
--  one argument, the part of that argument before the value is ASCII, and the
--  replaced text of those octets is the value; Get_Raw_Value
--  (Aclida.CLI.Types.Constrained.Strings) gives the UTF-8 of the text otherwise.
--
--  External Effects: None
--  Thread Safety: As Ada.Containers.Indefinite_Vectors
--  SPARK Status: Not applicable (SPARK_Mode => Off)

with Ada.Containers.Indefinite_Vectors;

package Aclida.CLI.Native_Vectors is new
  Ada.Containers.Indefinite_Vectors (Index_Type => Positive, Element_Type => String);
