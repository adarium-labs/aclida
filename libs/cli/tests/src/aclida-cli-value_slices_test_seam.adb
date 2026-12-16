-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Slices_Test_Seam - Test seam of the UTF-8 value slices (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Value_Slices;
with Aclida.UTF_8;

package body Aclida.CLI.Value_Slices_Test_Seam
  with SPARK_Mode => Off
is

   function Cut (S : String; Low, High : Natural) return String is
      Text : constant Aclida.UTF_8.UTF_8_String := S;
   begin
      return Aclida.CLI.Value_Slices.Cut (Text, Low, High);
   end Cut;

   function Octets_Before_Scalars (S : String; Scalars : Natural) return Natural is
      Text : constant Aclida.UTF_8.UTF_8_String := S;
   begin
      return Aclida.CLI.Value_Slices.Octets_Before_Scalars (Text, Scalars);
   end Octets_Before_Scalars;

   function Scalar_Slice (S : String; Before, Through : Natural) return String is
      Text : constant Aclida.UTF_8.UTF_8_String := S;
   begin
      return Aclida.CLI.Value_Slices.Scalar_Slice (Text, Before, Through);
   end Scalar_Slice;

end Aclida.CLI.Value_Slices_Test_Seam;
