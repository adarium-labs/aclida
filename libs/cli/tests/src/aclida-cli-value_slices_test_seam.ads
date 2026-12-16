-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Slices_Test_Seam - Test seam of the UTF-8 value slices
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Value_Slices (lot U5b,
--  sub-lot S2b-1). This child of Aclida.CLI exists only in the test tree: the
--  library does not ship it. The pattern is that of
--  Aclida.CLI.Code_Point_Slice_Test_Seam.

package Aclida.CLI.Value_Slices_Test_Seam
  with SPARK_Mode => Off
is

   --  Aclida.CLI.Value_Slices.Cut, on a String that must be well-formed UTF-8
   --  and 1-based.
   function Cut (S : String; Low, High : Natural) return String;

   --  Aclida.CLI.Value_Slices.Octets_Before_Scalars.
   function Octets_Before_Scalars (S : String; Scalars : Natural) return Natural;

   --  Aclida.CLI.Value_Slices.Scalar_Slice.
   function Scalar_Slice (S : String; Before, Through : Natural) return String;

end Aclida.CLI.Value_Slices_Test_Seam;
