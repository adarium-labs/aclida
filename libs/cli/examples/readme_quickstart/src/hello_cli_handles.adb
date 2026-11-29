with Ada.Text_IO;

package body Hello_CLI_Handles is

   procedure Greet (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ada.Text_IO.Put_Line
        ("Hello, "
         & (if Strings.Has_Value (Name_Arg) then To_Latin_1 (Strings.Get_Value (Name_Arg)) else "World")
         & "!");
   end Greet;

end Hello_CLI_Handles;
