-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Shortcut_App - Library-level home for the example's Shortcut_Provider,
--  argument handles and command handlers.
--
--  Placement here (rather than inside the main procedure's declarative
--  part) satisfies the ADR-0015 captured-handle accessibility contract:
--  Register_Shortcut_Provider stores the provider as a class-wide access
--  value, so the underlying object MUST outlive the root command; the same
--  holds for the argument handles and the handlers.
--  Library-level or heap allocation is the canonical idiom.
--
--  @relation(FUNC-SHELL-011-D)

with String_Types; use String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types.Constrained.Strings;

package Shortcut_App is

   --  Static in-memory provider seeded by the main procedure at start-up.
   Provider : aliased Aclida.CLI.Shortcuts.Static_Shortcut_Provider :=
     Aclida.CLI.Shortcuts.Make (To_String_Type ("myapp.static"));

   --  Non-owning reference passed to Register_Shortcut_Provider.
   Provider_Ref : constant Aclida.CLI.Shortcuts.Shortcut_Provider_Access := Provider'Access;

   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  Positionals of `remote add <name> <url>` (the target of `radd`).
   Remote_Name_Arg : constant Aclida.CLI.Arguments.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Remote name"),
        Arity_In    => Aclida.CLI.Arguments.Required_Single_Arity);

   Remote_URL_Arg : constant Aclida.CLI.Arguments.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("url"),
        Description => To_String_Type ("Repository URL"),
        Arity_In    => Aclida.CLI.Arguments.Required_Single_Arity);

   --  `remote add <name> <url>`
   procedure Handle_Remote_Add (Context : in out Aclida.CLI.Context.Execution_Context);

   --  `status` (the target of `st`)
   procedure Handle_Status (Context : in out Aclida.CLI.Context.Execution_Context);

end Shortcut_App;
