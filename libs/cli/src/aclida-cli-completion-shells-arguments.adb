-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Arguments - Typed Shell Argument Factory (Body)
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Requirements Implementation:
--    @relation(FUNC-SHELL-004)
--    @relation(FUNC-SHELL-009)

with Aclida.Containers.String_Vectors;

package body Aclida.CLI.Completion.Shells.Arguments is

   ---------------------------------------------------------------------------
   --  Catalog Alias Registration (FUNC-SHELL-009)
   ---------------------------------------------------------------------------

   procedure Register_Catalog_Aliases (Entity : Shell_Enums.Argument_Access) is
   begin
      for Kind in Shell_Kind loop
         declare
            Aliases : constant Shell_Name_Array := Kind_Aliases (Kind);
         begin
            for Position in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Aliases)) loop
               Shell_Enums.Add_Alias_For
                 (Entity => Entity,
                  Value  => Kind,
                  Alias  => Aclida.Containers.String_Vectors.Element (Aliases, Position));
            end loop;
         end;
      end loop;
   end Register_Catalog_Aliases;

begin
   --  Catalog sync (FUNC-SHELL-009, elaboration): user-facing facts of the
   --  generic instantiation mirror the shell catalog exactly — canonical
   --  representations (Kind_Name, not the raw enum image) and per-value
   --  help descriptions (Kind_Description).  Idempotent; runs once, before
   --  any shell entity is created.
   for Kind in Shell_Kind loop
      Shell_Enums.Set_Value_Representation (Value => Kind, Representation => Kind_Name (Kind));
      Shell_Enums.Set_Value_Description (Value => Kind, Description => Kind_Description (Kind));
   end loop;
end Aclida.CLI.Completion.Shells.Arguments;
