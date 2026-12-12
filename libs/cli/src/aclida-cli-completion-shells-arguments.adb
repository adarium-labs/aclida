-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Arguments - Typed Shell Argument Factory (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-009)

with Aclida.CLI.Text_Seam;

package body Aclida.CLI.Completion.Shells.Arguments is

   package Seam renames Aclida.CLI.Text_Seam;

   ---------------------------------------------------------------------------
   --  Catalog Alias Registration (FUNC-SHELL-009)
   ---------------------------------------------------------------------------

   procedure Register_Catalog_Aliases (Entity : Shell_Enums.Argument_Access) is
   begin
      for Kind in Shell_Kind loop
         for Alias of Kind_Aliases (Kind) loop
            Shell_Enums.Add_Alias_For (Entity => Entity, Value => Kind, Alias => Seam.To_UTF_8_Text (Alias));
         end loop;
      end loop;
   end Register_Catalog_Aliases;

begin
   --  Catalog sync (FUNC-SHELL-009, elaboration): user-facing facts of the
   --  generic instantiation mirror the shell catalog exactly — canonical
   --  representations (Kind_Name, not the raw enum image) and per-value
   --  help descriptions (Kind_Description).  Idempotent; runs once, before
   --  any shell entity is created.
   for Kind in Shell_Kind loop
      Shell_Enums.Set_Value_Representation (Value => Kind, Representation => Seam.To_UTF_8_Text (Kind_Name (Kind)));
      Shell_Enums.Set_Value_Description (Value => Kind, Description => Seam.To_UTF_8_Text (Kind_Description (Kind)));
   end loop;
end Aclida.CLI.Completion.Shells.Arguments;
