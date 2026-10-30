--  Aclida.Terminal.Platform.Test_Seam - Flush-fault injection for the tests
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  @summary
--  Test-only seam: never in a library Source_Dirs, never shipped (same
--  convention as Aclida.CLI.Help.Test_Seam).
--
--  One shared copy in libs/aclida_terminal/tests/support is on the
--  Source_Dirs of both test projects (aclida_terminal_tests, aclida_cli_tests),
--  because each coverage crate counts only the sources its own suite
--  executes: a second copy could drift from this one.
--
--  @description
--  A real failing flush needs an application output buffer whose stream is
--  closed, which a test cannot arrange without closing the stream the suite
--  reports on. As a child of Aclida.Terminal.Platform this package sees its
--  private part and arms one forced Device_Error, so the flush-failure path
--  (llr_39_nfr.9) can be exercised. The library's public API has no such
--  entry point.

package Aclida.Terminal.Platform.Test_Seam
  with SPARK_Mode => Off
is

   --  Make the next flush of Fd fail once with Device_Error.
   --
   --  @param Fd 1 or 2.
   procedure Force_Flush_Failure (Fd : Stream_Fd);

   --  Make the next flush of one Text_IO family on Fd raise Status_Error
   --  once, as the flush of a closed file does. An Ada standard file cannot
   --  be closed and reopened, so the tests cannot close a real one without
   --  breaking the reporter or later cases.
   --
   --  @param Family 0 = Ada.Text_IO, 1 = Ada.Wide_Text_IO,
   --                2 = Ada.Wide_Wide_Text_IO.
   --  @param Fd     1 or 2.
   procedure Force_Status_Error (Family : Natural; Fd : Stream_Fd);

end Aclida.Terminal.Platform.Test_Seam;
