with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Hello_CLI_Handles is

   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  Captured handle: the parser fills the object it points to.
   Name_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Name to greet"),
        Arity_In    => Args.Optional_Single_Arity);

   procedure Greet (Context : in out Aclida.CLI.Context.Execution_Context);

end Hello_CLI_Handles;
