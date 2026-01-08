-------------------------------------------------------------------------------
--  Relationships Demo Example - Inter-Argument Validation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates ALL types of RELATIONSHIP VALIDATION:
--
--  GROUPS (collection-based constraints):
--    - Mutually_Exclusive: --verbose vs --quiet (only one allowed)
--    - One_Required: --from-file or --from-stdin (at least one required)
--    - Co_Occurring: --encrypt and --sign (all or none)
--
--  RULES (pairwise relationships):
--    - Requires: --compress requires --output-file
--    - Conflicts: --json conflicts with --xml (bidirectional)
--
--  EXTENDED RULES (value-based conditional constraints):
--    - Requires_If_All: if --login-method=Basic, require --username AND --password
--    - Conflicts_If: if --mode=Restricted, forbid --admin
--
--  CUSTOM VALIDATORS (for complex business logic):
--    - Age-based restriction: if --age < 18, forbid --nightclub
--
--  Usage Examples:
--    relationships_demo --help
--    relationships_demo --verbose --from-file
--    relationships_demo --verbose --quiet --from-file          -> ERROR: mutually exclusive
--    relationships_demo --json --xml --from-file               -> ERROR: conflicts
--    relationships_demo --encrypt --from-file                  -> ERROR: missing --sign
--    relationships_demo --compress --from-file                 -> ERROR: missing --output-file
--    relationships_demo --login-method=Basic --from-file       -> ERROR: missing --username/--password
--    relationships_demo --mode=Restricted --admin --from-file  -> ERROR: conflicts_if
--    relationships_demo --age=15 --nightclub --from-file       -> ERROR: custom validator
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Relationships_Demo_Handler;
with Relationships_Demo_Types;
with Relationships_Demo_Validators;

procedure Relationships_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Relationships_Demo_Handler;
   package Types renames Relationships_Demo_Types;
   package Validators renames Relationships_Demo_Validators;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access := Root.New_Root_Command
     (Name        => To_String_Type ("relationships_demo"),
      Description => To_String_Type ("Demonstrates inter-argument relationship validation"),
      Handler     => Handler.Handle_Command'Access);

   ---------------------------------------------------------------------------
   --  Define Flags for Mutually Exclusive Group
   ---------------------------------------------------------------------------

   --  These two flags cannot be used together
   Verbose_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("verbose"),
      Short_Name  => 'v',
      Description => To_String_Type ("Enable verbose output (mutually exclusive with --quiet)"));

   Quiet_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("quiet"),
      Short_Name  => 'q',
      Description => To_String_Type ("Enable quiet mode (mutually exclusive with --verbose)"));

   ---------------------------------------------------------------------------
   --  Define Flags for Conflicts Rule
   ---------------------------------------------------------------------------

   --  These two flags conflict with each other
   Json_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("json"),
      Short_Name  => 'j',
      Description => To_String_Type ("Output in JSON format (conflicts with --xml)"));

   Xml_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("xml"),
      Short_Name  => 'x',
      Description => To_String_Type ("Output in XML format (conflicts with --json)"));

   ---------------------------------------------------------------------------
   --  Define Flags for One Required Group
   ---------------------------------------------------------------------------

   --  At least one of these must be specified
   From_File_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("from-file"),
      Short_Name  => 'f',
      Description => To_String_Type ("Read from file (one of --from-file or --from-stdin required)"));

   From_Stdin_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("from-stdin"),
      Short_Name  => 's',
      Description => To_String_Type ("Read from stdin (one of --from-file or --from-stdin required)"));

   ---------------------------------------------------------------------------
   --  Define Flags for Co-Occurring Group
   ---------------------------------------------------------------------------

   --  Both must be specified together, or neither
   Encrypt_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("encrypt"),
      Short_Name  => 'e',
      Description => To_String_Type ("Enable encryption (requires --sign)"));

   Sign_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("sign"),
      Short_Name  => 'S',
      Description => To_String_Type ("Enable signing (requires --encrypt)"));

   ---------------------------------------------------------------------------
   --  Define Flags for Requires Rule
   ---------------------------------------------------------------------------

   --  --compress requires --output-file to be specified
   Output_File_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("output-file"),
      Short_Name  => 'o',
      Description => To_String_Type ("Write to output file"));

   Compress_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("compress"),
      Short_Name  => 'c',
      Description => To_String_Type ("Enable compression (requires --output-file)"));

   ---------------------------------------------------------------------------
   --  Define Flags for Extended Rules
   ---------------------------------------------------------------------------

   --  For Requires_If_All: --login-method=Basic requires these
   Username_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("username"),
      Short_Name  => 'u',
      Description => To_String_Type ("Provide username (required when --login-method=Basic)"));

   Password_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("password"),
      Short_Name  => 'p',
      Description => To_String_Type ("Provide password (required when --login-method=Basic)"));

   --  For Conflicts_If: --mode=Restricted forbids this
   Admin_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("admin"),
      Short_Name  => 'A',
      Description => To_String_Type ("Enable admin mode (forbidden when --mode=Restricted)"));

   --  For Custom Validator: age-restricted feature
   Nightclub_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("nightclub"),
      Short_Name  => 'n',
      Description => To_String_Type ("Access nightclub feature (requires --age >= 18)"));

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

   --  Mutually exclusive group flags
   Root.Add_Flag (App, Verbose_Flag);
   Root.Add_Flag (App, Quiet_Flag);

   --  Conflicts group flags
   Root.Add_Flag (App, Json_Flag);
   Root.Add_Flag (App, Xml_Flag);

   --  One required group flags
   Root.Add_Flag (App, From_File_Flag);
   Root.Add_Flag (App, From_Stdin_Flag);

   --  Co-occurring group flags
   Root.Add_Flag (App, Encrypt_Flag);
   Root.Add_Flag (App, Sign_Flag);

   --  Requires rule flags
   Root.Add_Flag (App, Output_File_Flag);
   Root.Add_Flag (App, Compress_Flag);

   --  Extended rules flags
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
   --  Define Relationship Constraints - GROUPS
   ---------------------------------------------------------------------------

   --  GROUP: Mutually Exclusive
   --  Only one of --verbose or --quiet can be specified
   Root.Add_Mutually_Exclusive (App, "verbose", "quiet");

   --  GROUP: One Required
   --  At least one of --from-file or --from-stdin must be specified
   Root.Add_One_Required (App, "from-file", "from-stdin");

   --  GROUP: Co-Occurring
   --  --encrypt and --sign must both be specified, or neither
   Root.Add_Co_Occurring (App, "encrypt", "sign");

   ---------------------------------------------------------------------------
   --  Define Relationship Constraints - RULES
   ---------------------------------------------------------------------------

   --  RULE: Conflicts (bidirectional)
   --  --json and --xml cannot be used together
   Root.Add_Conflicts (App, "json", "xml");

   --  RULE: Requires
   --  --compress requires --output-file to be specified
   Root.Add_Requires (App, "compress", "output-file");

   ---------------------------------------------------------------------------
   --  Define Extended Rules (value-based conditional constraints)
   ---------------------------------------------------------------------------

   --  EXTENDED RULE: Requires_If_All
   --  If --login-method=Basic, require both --username AND --password
   --  Type-safe: passing enum value directly
   Types.Login_Method_Options.Add_Requires_If_All
     (App, "login-method", Types.Basic,
      Types.Login_Method_Options.Rel.To_Targets ("username", "password"));

   --  EXTENDED RULE: Conflicts_If
   --  If --mode=Restricted, forbid --admin
   --  Type-safe: passing enum value directly
   Types.Access_Mode_Options.Add_Conflicts_If
     (App, "mode", Types.Restricted, "admin");

   ---------------------------------------------------------------------------
   --  Register Custom Validators
   ---------------------------------------------------------------------------

   --  CUSTOM VALIDATOR: Age-based restrictions
   --  If --age < 18 and --nightclub is set, error
   Root.Add_Custom_Validator (App, Validators.Age_Restriction_Validator'Access);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Relationships_Demo;
