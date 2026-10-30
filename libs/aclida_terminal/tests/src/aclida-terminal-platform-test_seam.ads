--  Aclida.Terminal.Platform.Test_Seam - Flush-fault injection for the tests
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  @summary
--  Test-only seam: compiled by this TEST project, not shipped in the
--  aclida_terminal library (same convention as Aclida.CLI.Help.Test_Seam).
--  libs/cli/tests carries its own copy for its suite: a coverage crate only
--  counts the sources its own tests execute.
--
--  @description
--  A real failing flush needs an application output buffer on a closed
--  stream, which a test cannot arrange without closing the stream the suite
--  reports on. As a child of Aclida.Terminal.Platform this package sees its
--  private part and arms one forced fault. The library's public API has no
--  such entry point.

package Aclida.Terminal.Platform.Test_Seam
  with SPARK_Mode => Off
is

   --  Make the next flush of Fd fail once with Device_Error.
   --
   --  @param Fd 1 or 2.
   procedure Force_Flush_Failure (Fd : Stream_Fd);

   --  Make the next flush of one Text_IO family on Fd raise Status_Error
   --  once, as the flush of a closed file does.
   --
   --  @param Family 0 = Ada.Text_IO, 1 = Ada.Wide_Text_IO,
   --                2 = Ada.Wide_Wide_Text_IO.
   --  @param Fd     1 or 2.
   procedure Force_Status_Error (Family : Natural; Fd : Stream_Fd);

end Aclida.Terminal.Platform.Test_Seam;
