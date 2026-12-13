-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The write of a run of one unit in a buffer of units (private, SPARK, lot
--  utf8-u3w W2).
--
--  @description
--  The one write of Aclida.OS_Ingress_Splitting, in a unit of its own so that
--  its proof carries nothing of the automaton.

private package Aclida.OS_Ingress_Writer
  with SPARK_Mode, Always_Terminates
is
   --  Writes Count copies of Value in Units from offset Pos, and advances Pos.
   --  Capacity is the last index of Units.
   procedure Put_Run
     (Units : in out Wide_String; Capacity : Natural; Pos : in out Natural; Count : Natural; Value : Wide_Character)
   with
     Global => null,
     Pre    => Units'First = 1 and then Units'Last = Capacity and then Pos <= Capacity and then Capacity - Pos >= Count,
     Post   => Pos = Pos'Old + Count;

end Aclida.OS_Ingress_Writer;
