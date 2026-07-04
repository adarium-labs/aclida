--  Shortcut_App - Library-level home for the example's Shortcut_Provider.
--
--  Placement here (rather than inside the main procedure's declarative
--  part) satisfies the ADR-0015 captured-handle accessibility contract:
--  Register_Shortcut_Provider stores the provider as a class-wide access
--  value, so the underlying object MUST outlive the root command.
--  Library-level or heap allocation is the canonical idiom.
--
--  @relation(FUNC-SHELL-011-D)

with String_Types; use String_Types;
with Aclida.CLI.Shortcuts;

package Shortcut_App is

   --  Static in-memory provider seeded by the main procedure at start-up.
   Provider : aliased Aclida.CLI.Shortcuts.Static_Shortcut_Provider :=
                Aclida.CLI.Shortcuts.Make (To_String_Type ("myapp.static"));

   --  Non-owning reference passed to Register_Shortcut_Provider.
   Provider_Ref : constant Aclida.CLI.Shortcuts.Shortcut_Provider_Access :=
                    Provider'Access;

end Shortcut_App;
