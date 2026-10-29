--  Aclida.Terminal.Platform.Test_Seam - Flush-failure injection (Body)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

package body Aclida.Terminal.Platform.Test_Seam
  with SPARK_Mode => Off
is

   procedure Force_Flush_Failure (Fd : Stream_Fd) is
   begin
      Forced_Flush_Failure (Fd) := True;
   end Force_Flush_Failure;

   procedure Force_Status_Error (Family : Natural; Fd : Stream_Fd) is
   begin
      Forced_Status_Error (Flush_Family'Val (Family), Fd) := True;
   end Force_Status_Error;

end Aclida.Terminal.Platform.Test_Seam;
