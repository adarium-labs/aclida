-------------------------------------------------------------------------------
--  Relationships Demo - Type-Safe Constraint Validation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates inter-argument validation using the constraint
--  validation system.
--
--  All Flag_Access handles are declared in Relationships_Demo_Handler so they
--  are shared between this registration site and the handler body.  This
--  procedure registers them with Add_Flag and passes them to constraint
--  helpers.  The handler reads their value with Args.Get_Flag without any
--  Ctx.Get_Flag call (FUNC-HCAA-005, ADR-0015).
--
--  CONSTRAINT PATTERNS DEMONSTRATED:
--    - Mutually_Exclusive: --verbose XOR --quiet
--    - At_Least_One: --from-file OR --from-stdin required
--    - Co_Occurring: --encrypt IFF --sign (both or neither)
--    - Requires: --compress => --output-file
--    - Conflicts: --json conflicts --xml
--    - When_Value_Requires: login-method=Basic => username AND password
--    - When_Value_Forbids: mode=Restricted => NOT admin
--    - When_Less_Than_Forbids: age < 18 => NOT nightclub
--
--  USAGE EXAMPLES (--ssl or --debug is always required, see Relationships_Demo_Vcar):
--    $ relationships_demo --verbose --from-file --debug
--    $ relationships_demo --verbose --quiet --from-file --ssl --cert --key
--    $ relationships_demo --json --xml --from-file --debug
--    $ relationships_demo --encrypt --from-file --debug
--    $ relationships_demo --compress --from-file --debug
--    $ relationships_demo --login-method=basic --from-file --debug
--    $ relationships_demo --mode=restricted --admin --from-file --debug
--    $ relationships_demo --age=15 --nightclub --from-file --debug
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation.Typed_Relationships;
with Relationships_Demo_Handler;
with Relationships_Demo_Types;
with Relationships_Demo_Vcar;

procedure Relationships_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Relationships_Demo_Handler;
   package Types renames Relationships_Demo_Types;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Vcar renames Relationships_Demo_Vcar;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("relationships_demo"),
        Description => To_String_Type ("Demonstrates inter-argument relationship validation"),
        Handler     => Handler.Handle_Command'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Flags
   --
   --  All Flag_Access handles are defined in Relationships_Demo_Handler.
   --  We pass them to Add_Flag and to the constraint helpers below.
   ---------------------------------------------------------------------------

   Root.Add_Flag (App, Handler.Verbose_Flag);
   Root.Add_Flag (App, Handler.Quiet_Flag);
   Root.Add_Flag (App, Handler.Json_Flag);
   Root.Add_Flag (App, Handler.Xml_Flag);
   Root.Add_Flag (App, Handler.From_File_Flag);
   Root.Add_Flag (App, Handler.From_Stdin_Flag);
   Root.Add_Flag (App, Handler.Encrypt_Flag);
   Root.Add_Flag (App, Handler.Sign_Flag);
   Root.Add_Flag (App, Handler.Output_File_Flag);
   Root.Add_Flag (App, Handler.Compress_Flag);
   Root.Add_Flag (App, Handler.Username_Flag);
   Root.Add_Flag (App, Handler.Password_Flag);
   Root.Add_Flag (App, Handler.Admin_Flag);
   Root.Add_Flag (App, Handler.Nightclub_Flag);

   --  VCAR demo flags
   Root.Add_Flag (App, Handler.Ssl_Flag);
   Root.Add_Flag (App, Handler.Cert_Flag);
   Root.Add_Flag (App, Handler.Key_Flag);
   Root.Add_Flag (App, Handler.Debug_Flag);

   ---------------------------------------------------------------------------
   --  Register Typed Options
   ---------------------------------------------------------------------------

   Root.Add_Option (App, Types.Login_Method_Option);
   Root.Add_Option (App, Types.Mode_Option);
   Root.Add_Option (App, Types.Age_Option);

   ---------------------------------------------------------------------------
   --  Define Constraints
   ---------------------------------------------------------------------------

   --  Mutually Exclusive: Only one of --verbose or --quiet can be specified
   Root.Add_Constraint
     (App,
      TR.Mutually_Exclusive ([Args.Argument_Access (Handler.Verbose_Flag), Args.Argument_Access (Handler.Quiet_Flag)]));

   --  At Least One Required: One of --from-file or --from-stdin must be specified
   Root.Add_Constraint
     (App,
      TR.At_Least_One
        ([Args.Argument_Access (Handler.From_File_Flag), Args.Argument_Access (Handler.From_Stdin_Flag)]));

   --  Co-Occurring: --encrypt and --sign must both be specified, or neither
   Root.Add_Constraint
     (App, TR.Co_Occurring ([Args.Argument_Access (Handler.Encrypt_Flag), Args.Argument_Access (Handler.Sign_Flag)]));

   --  Mutually Exclusive: --json and --xml cannot be used together
   Root.Add_Constraint
     (App, TR.Mutually_Exclusive ([Args.Argument_Access (Handler.Json_Flag), Args.Argument_Access (Handler.Xml_Flag)]));

   --  Requires: --compress requires --output-file to be specified
   Root.Add_Constraint
     (App, TR.Requires (Args.Argument_Access (Handler.Compress_Flag), Args.Argument_Access (Handler.Output_File_Flag)));

   --  Enumeration Constraint: If --login-method=Basic, require credentials
   Root.Add_Constraint
     (App,
      Types.Login_Method_Options.When_Value_Requires
        (Types.Login_Method_Option,
         Types.Basic,
         [Args.Argument_Access (Handler.Username_Flag), Args.Argument_Access (Handler.Password_Flag)]));

   --  Enumeration Constraint: If --mode=Restricted, forbid admin access
   Root.Add_Constraint
     (App,
      Types.Access_Mode_Options.When_Value_Forbids
        (Types.Mode_Option, Types.Restricted, [Args.Argument_Access (Handler.Admin_Flag)]));

   --  Integer Constraint: If --age < 18, forbid nightclub access
   Root.Add_Constraint
     (App,
      Types.Age_Options.When_Less_Than_Forbids (Types.Age_Option, 18, [Args.Argument_Access (Handler.Nightclub_Flag)]));

   ---------------------------------------------------------------------------
   --  VCAR: Register manually constructed rules (captured-handle API)
   ---------------------------------------------------------------------------
   Vcar.Register_Manual_Rules
     (App        => App,
      Ssl_Flag   => Args.Argument_Access (Handler.Ssl_Flag),
      Cert_Flag  => Args.Argument_Access (Handler.Cert_Flag),
      Key_Flag   => Args.Argument_Access (Handler.Key_Flag),
      Debug_Flag => Args.Argument_Access (Handler.Debug_Flag),
      Quiet_Flag => Args.Argument_Access (Handler.Quiet_Flag));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Relationships_Demo;
