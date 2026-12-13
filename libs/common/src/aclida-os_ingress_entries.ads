-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The format of one entry of the environment block (private, SPARK, lot utf8-u3w W3).
--
--  @description
--  An entry is `name=value`. The decision of format is pure, so it lives apart from the Windows body
--  (which is SPARK_Mode Off and compiled only on Windows): it is proved and tested on every host. An
--  entry that starts with the separator is a hidden variable of the OS (`=C:=C:\dir`) and is ignored;
--  an entry without a separator names no variable and is ignored; otherwise the name ends at the first
--  separator and the value is the rest, separators included (`a=b=c` is the name `a` and the value `b=c`).

private package Aclida.OS_Ingress_Entries
  with SPARK_Mode, Pure, Always_Terminates
is

   --  Where an entry is cut: Visible is False for an entry to ignore (Separator is then 0); otherwise
   --  Separator is the index of the first separator, the name is the units before it and the value the
   --  units after it.
   type Entry_Cut is record
      Visible   : Boolean;
      Separator : Natural;
   end record;

   --  The cut of one entry. An entry is visible exactly when it is not empty, does not start with the
   --  separator and holds a separator; the name is then not empty and holds no separator.
   function Cut (Text : Wide_String) return Entry_Cut
   with
     Global => null,
     Post   =>
       (if Cut'Result.Visible
        then
          Cut'Result.Separator in Text'First + 1 .. Text'Last
          and then Text (Cut'Result.Separator) = '='
          and then (for all I in Text'First .. Cut'Result.Separator - 1 => Text (I) /= '=')
        else
          Cut'Result.Separator = 0
          and then (Text'Length = 0
                    or else Text (Text'First) = '='
                    or else (for all I in Text'Range => Text (I) /= '=')));

end Aclida.OS_Ingress_Entries;
