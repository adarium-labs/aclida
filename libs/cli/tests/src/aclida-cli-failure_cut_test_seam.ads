-------------------------------------------------------------------------------
--  Aclida.CLI.Failure_Cut_Test_Seam - Test seam of the failure text cut (U5b)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-project-only access to the private Aclida.CLI.Failure_Cut. This child
--  of Aclida.CLI exists only in the test tree: the library does not ship it.
--  The pattern is that of Aclida.CLI.Value_Slices_Test_Seam.

package Aclida.CLI.Failure_Cut_Test_Seam is

   --  Aclida.CLI.Failure_Cut.Cut, on a 1-based well-formed String.
   function Cut (Text : String; Marker : String; Bound : Natural) return String;

   --  Aclida.CLI.Failure_Cut.Kept_Octets, on a 1-based well-formed String.
   function Kept_Octets (Text : String; Limit : Natural) return Natural;

   --  Aclida.CLI.Failure_Cut.Is_Continuation, on a 1-based String.
   function Is_Continuation (Text : String; Offset : Natural) return Boolean;

end Aclida.CLI.Failure_Cut_Test_Seam;
