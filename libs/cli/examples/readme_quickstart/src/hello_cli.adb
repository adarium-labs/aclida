with Ada.Command_Line;

with Aclida.CLI.Commands.Root_Command;
with Hello_CLI_Handles;

procedure Hello_CLI is

   package Root renames Aclida.CLI.Commands.Root_Command;

   App    : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => "hello_cli",
        Description => "A friendly greeting application",
        Handler     => Hello_CLI_Handles.Greet'Access);
   Status : Root.Exit_Code;
begin
   Root.Set_Direct_Mode (App);
   Root.Add_Argument (App, Hello_CLI_Handles.Name_Arg);
   Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
end Hello_CLI;
