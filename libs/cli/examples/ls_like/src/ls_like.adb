with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arity;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Ls_Handler;

procedure Ls_Like is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("ls_like"),
        Description => To_String_Type ("An ls-like command in Ada"),
        Handler     => Ls_Handler'Access);

   All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("all"),
        Short_Name  => 'a',
        Description =>
          To_String_Type
            ("Include directory entries whose names begin with a dot (`.`)"));

   List_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("one-per-line"),
        Short_Name  => '1',
        Description =>
          To_String_Type ("Force output to be one entry per line"));

   Exit_Status : Root.Exit_Code;
begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Flags
   ---------------------------------------------------------------------------

   Root.Add_Flag (App, All_Flag);
   Root.Add_Flag (App, List_Flag);

   --  Set direct mode: treat all positional args as arguments, not subcommands
   Root.Set_Direct_Mode (App);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));
end Ls_Like;
