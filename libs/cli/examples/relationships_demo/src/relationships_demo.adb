-------------------------------------------------------------------------------
--  Relationships Demo - Type-Safe Constraint Validation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates inter-argument validation using the constraint
--  validation system.
--
--  CONSTRAINT PATTERNS DEMONSTRATED:
--    - Mutually_Exclusive: --verbose XOR --quiet
--    - At_Least_One: --from-file OR --from-stdin required
--    - Co_Occurring: --encrypt IFF --sign (both or neither)
--    - Requires: --compress Ã¢ÂÂ --output-file
--    - Conflicts: --json Ã¢ÂÂ¥ --xml
--    - When_Value_Requires: login-method=Basic Ã¢ÂÂ username Ã¢ÂÂ§ password
--    - When_Value_Forbids: mode=Restricted Ã¢ÂÂ ÃÂ¬admin
--    - When_Less_Than_Forbids: age < 18 Ã¢ÂÂ ÃÂ¬nightclub
--
--  USAGE EXAMPLES:
--    Ã¢ÂÂ relationships_demo --verbose --from-file
--    Ã¢ÂÂ relationships_demo --verbose --quiet --from-file
--    Ã¢ÂÂ relationships_demo --json --xml --from-file
--    Ã¢ÂÂ relationships_demo --encrypt --from-file
--    Ã¢ÂÂ relationships_demo --compress --from-file
--    Ã¢ÂÂ relationships_demo --login-method=basic --from-file
--    Ã¢ÂÂ relationships_demo --mode=restricted --admin --from-file
--    Ã¢ÂÂ relationships_demo --age=15 --nightclub --from-file
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation.Typed_Relationships;
with Relationships_Demo_Handler;
with Relationships_Demo_Types;

procedure Relationships_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Relationships_Demo_Handler;
   package Types renames Relationships_Demo_Types;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("relationships_demo"),
        Description =>
          To_String_Type
            ("Demonstrates inter-argument relationship validation"),
        Handler     => Handler.Handle_Command'Access);

   ---------------------------------------------------------------------------
   --  Define Flags for Mutually Exclusive Group
   ---------------------------------------------------------------------------

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("quiet"),
        Short_Name  => 'q',
        Description => To_String_Type ("Enable quiet mode"));

   ---------------------------------------------------------------------------
   --  Define Flags for Conflicts Rule
   ---------------------------------------------------------------------------

   Json_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("json"),
        Short_Name  => 'j',
        Description => To_String_Type ("Output in JSON format"));

   Xml_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("xml"),
        Short_Name  => 'x',
        Description => To_String_Type ("Output in XML format"));

   ---------------------------------------------------------------------------
   --  Define Flags for At_Least_One Group
   ---------------------------------------------------------------------------

   From_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("from-file"),
        Short_Name  => 'f',
        Description => To_String_Type ("Read from file"));

   From_Stdin_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("from-stdin"),
        Short_Name  => 's',
        Description => To_String_Type ("Read from stdin"));

   ---------------------------------------------------------------------------
   --  Define Flags for Co-Occurring Group
   ---------------------------------------------------------------------------

   Encrypt_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("encrypt"),
        Short_Name  => 'e',
        Description => To_String_Type ("Enable encryption"));

   Sign_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("sign"),
        Short_Name  => 'S',
        Description => To_String_Type ("Enable signing"));

   ---------------------------------------------------------------------------
   --  Define Flags for Requires Rule
   ---------------------------------------------------------------------------

   Output_File_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("output-file"),
        Short_Name  => 'o',
        Description => To_String_Type ("Write to output file"));

   Compress_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("compress"),
        Short_Name  => 'c',
        Description => To_String_Type ("Enable compression"));

   ---------------------------------------------------------------------------
   --  Define Flags for Value-Based Constraints
   ---------------------------------------------------------------------------

   Username_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("username"),
        Short_Name  => 'u',
        Description => To_String_Type ("Provide username"));

   Password_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("password"),
        Short_Name  => 'p',
        Description => To_String_Type ("Provide password"));

   Admin_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("admin"),
        Short_Name  => 'A',
        Description => To_String_Type ("Enable admin mode"));

   Nightclub_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("nightclub"),
        Short_Name  => 'n',
        Description => To_String_Type ("Access nightclub feature"));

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

   Root.Add_Flag (App, Verbose_Flag);
   Root.Add_Flag (App, Quiet_Flag);
   Root.Add_Flag (App, Json_Flag);
   Root.Add_Flag (App, Xml_Flag);
   Root.Add_Flag (App, From_File_Flag);
   Root.Add_Flag (App, From_Stdin_Flag);
   Root.Add_Flag (App, Encrypt_Flag);
   Root.Add_Flag (App, Sign_Flag);
   Root.Add_Flag (App, Output_File_Flag);
   Root.Add_Flag (App, Compress_Flag);
   Root.Add_Flag (App, Username_Flag);
   Root.Add_Flag (App, Password_Flag);
   Root.Add_Flag (App, Admin_Flag);
   Root.Add_Flag (App, Nightclub_Flag);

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
      TR.Mutually_Exclusive
        ([Args.Argument_Access (Verbose_Flag),
          Args.Argument_Access (Quiet_Flag)]));

   --  At Least One Required: One of --from-file or --from-stdin must be specified
   Root.Add_Constraint
     (App,
      TR.At_Least_One
        ([Args.Argument_Access (From_File_Flag),
          Args.Argument_Access (From_Stdin_Flag)]));

   --  Co-Occurring: --encrypt and --sign must both be specified, or neither
   Root.Add_Constraint
     (App,
      TR.Co_Occurring
        ([Args.Argument_Access (Encrypt_Flag),
          Args.Argument_Access (Sign_Flag)]));

   --  Mutually Exclusive: --json and --xml cannot be used together
   Root.Add_Constraint
     (App,
      TR.Mutually_Exclusive
        ([Args.Argument_Access (Json_Flag), Args.Argument_Access (Xml_Flag)]));

   --  Requires: --compress requires --output-file to be specified
   Root.Add_Constraint
     (App,
      TR.Requires
        (Args.Argument_Access (Compress_Flag),
         Args.Argument_Access (Output_File_Flag)));

   --  Enumeration Constraint: If --login-method=Basic, require credentials
   --  Uses compile-time type checking for enum values and flag references
   Root.Add_Constraint
     (App,
      Types.Login_Method_Options.When_Value_Requires
        (Types.Login_Method_Option,
         Types.Basic,
         [Args.Argument_Access (Username_Flag),
          Args.Argument_Access (Password_Flag)]));

   --  Enumeration Constraint: If --mode=Restricted, forbid admin access
   Root.Add_Constraint
     (App,
      Types.Access_Mode_Options.When_Value_Forbids
        (Types.Mode_Option,
         Types.Restricted,
         [Args.Argument_Access (Admin_Flag)]));

   --  Integer Constraint: If --age < 18, forbid nightclub access
   --  Uses compile-time type checking for numeric values and flag references
   Root.Add_Constraint
     (App,
      Types.Age_Options.When_Less_Than_Forbids
        (Types.Age_Option, 18, [Args.Argument_Access (Nightclub_Flag)]));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Relationships_Demo;
