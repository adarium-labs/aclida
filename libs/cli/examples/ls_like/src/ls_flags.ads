-------------------------------------------------------------------------------
--  Ls_Flags - Captured Flag Handles for ls_like Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Ls_Flags
--
--  Purpose: Holds the captured Flag_Access handles shared between ls_like.adb
--    (registration site) and ls_handler.adb (handler body).
--
--  Responsibilities:
--    * Declare All_Flag and List_Flag as library-level Flag_Access constants
--      so both the main procedure and the handler body can reference the same
--      registered instances without a by-name lookup in the context.
--
--  Design Notes:
--    Per FUNC-HCAA-001..005 and ADR-0015, argument / flag values are read
--    through the captured handle, not through Ctx.Get_Flag (Name).  This
--    package is the shared registration site for the two flags.
--
--    NOTE for ls_like.adb maintainers (batch 2 scope):
--      ls_like.adb must be updated to pass Ls_Flags.All_Flag and
--      Ls_Flags.List_Flag to Root.Add_Flag instead of re-declaring its own
--      local Flag_Access variables.  Until that update lands the example
--      will compile (ls_handler reads from Ls_Flags) but ls_like.adb will
--      register different handle objects from those read by the handler.
--
--  External Effects: None
--  Thread Safety:    Not applicable
--  SPARK Status:     Compatible
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with String_Types; use String_Types;

package Ls_Flags is

   package Args renames Aclida.CLI.Arguments;

   --  Captured handle for the -a / --all flag.
   --  @relation(FUNC-HCAA-001)
   All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("all"),
        Short_Name  => 'a',
        Description => To_String_Type ("Include directory entries whose names begin with a dot (`.`)"));

   --  Captured handle for the -1 / --one-per-line flag.
   --  @relation(FUNC-HCAA-001)
   List_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("one-per-line"),
        Short_Name  => '1',
        Description => To_String_Type ("Force output to be one entry per line"));

end Ls_Flags;
