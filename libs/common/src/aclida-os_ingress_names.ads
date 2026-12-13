-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The names of environment variables that the OS can be asked for (private, SPARK, lot utf8-u3w W3).
--
--  @description
--  The rule is pure, so it lives apart from the Windows body (which is SPARK_Mode Off and compiled only
--  on Windows): it is proved and tested on every host. A name is accepted when it is not empty, is WTF-8
--  (it converts to UTF-16 without loss, an unpaired surrogate included), and holds neither NUL nor the
--  separator `=`. A name that holds one is never a variable of the environment block either, so it is
--  answered as absent without asking the OS.

with Aclida.UTF_8.WTF_8;

private package Aclida.OS_Ingress_Names
  with SPARK_Mode, Pure, Always_Terminates
is

   --  A name that the OS can be asked for: not empty, WTF-8, with no NUL and no separator.
   function Is_Accepted_Name (Name : String) return Boolean
   is (Name'Length > 0
       and then Aclida.UTF_8.WTF_8.Is_WTF_8 (Name)
       and then (for all Octet of Name => Octet /= ASCII.NUL and then Octet /= '='))
   with Global => null;

end Aclida.OS_Ingress_Names;
