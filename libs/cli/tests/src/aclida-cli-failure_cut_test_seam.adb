-------------------------------------------------------------------------------
--  Aclida.CLI.Failure_Cut_Test_Seam - Test seam of the failure text cut (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Failure_Cut;
with Aclida.UTF_8;

package body Aclida.CLI.Failure_Cut_Test_Seam is

   function Cut (Text : String; Marker : String; Bound : Natural) return String is
      Text_Value   : constant Aclida.UTF_8.UTF_8_String := Text;
      Marker_Value : constant Aclida.UTF_8.UTF_8_String := Marker;
   begin
      return Aclida.CLI.Failure_Cut.Cut (Text_Value, Marker_Value, Bound);
   end Cut;

   function Kept_Octets (Text : String; Limit : Natural) return Natural is
      Text_Value : constant Aclida.UTF_8.UTF_8_String := Text;
   begin
      return Aclida.CLI.Failure_Cut.Kept_Octets (Text_Value, Limit);
   end Kept_Octets;

   function Is_Continuation (Text : String; Offset : Natural) return Boolean is
      Text_Value : constant Aclida.UTF_8.UTF_8_String := Text;
   begin
      return Aclida.CLI.Failure_Cut.Is_Continuation (Text_Value, Offset);
   end Is_Continuation;

end Aclida.CLI.Failure_Cut_Test_Seam;
