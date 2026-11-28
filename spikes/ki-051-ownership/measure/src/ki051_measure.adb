--  KI-051 spike: storage size (bytes) of a libs/cli root and of its parts.
with Ada.Text_IO;
with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;

procedure Ki051_Measure is

   procedure Show (Label : String; Bytes : Long_Long_Integer) is
   begin
      Ada.Text_IO.Put_Line (Label & ":" & Long_Long_Integer'Image (Bytes));
   end Show;

begin
   Show ("String_Type", String_Types.String_Type'Max_Size_In_Storage_Elements);
   Show ("Flag (one heap object)", Aclida.CLI.Arguments.Flag'Max_Size_In_Storage_Elements);
   Show ("Command (one registry slot)", Aclida.CLI.Command.Command'Max_Size_In_Storage_Elements);
   Show ("Command_Registry", Aclida.CLI.Command.Command_Registry'Max_Size_In_Storage_Elements);
   Show
     ("Root_Command (the record New_Root_Command allocates)",
      Aclida.CLI.Commands.Root_Command.Root_Command'Max_Size_In_Storage_Elements);
end Ki051_Measure;
