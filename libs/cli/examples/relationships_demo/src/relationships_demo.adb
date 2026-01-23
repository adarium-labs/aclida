-------------------------------------------------------------------------------
--  Relationships Demo Example - Inter-Argument Validation with NEW API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates ALL types of RELATIONSHIP VALIDATION using the
--  NEW DECLARATIVE CONSTRAINT API.
--
--  The new API provides:
--    ✅ Pattern helpers (Mutually_Exclusive, At_Least_One, Co_Occurring, etc.)
--    ✅ Value-based constraints (When_Value_Requires, When_Value_Forbids)
--    ✅ Complex conditions with boolean logic (AND/OR/NOT)
--    ✅ Numeric comparisons (<, >, <=, >=, =, ≠)
--    ✅ Declarative constraint rules (replaces custom validators!)
--
--  CONSTRAINTS DEMONSTRATED:
--    - Mutually_Exclusive: --verbose vs --quiet (only one allowed)
--    - At_Least_One: --from-file or --from-stdin (at least one required)
--    - Co_Occurring: --encrypt and --sign (all or none)
--    - Requires: --compress requires --output-file
--    - Conflicts: --json conflicts with --xml (bidirectional)
--    - When_Value_Requires: if --login-method=Basic, require credentials
--    - When_Value_Forbids: if --mode=Restricted, forbid --admin
--    - Declarative Rule: Age restriction (replaces custom validator!)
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
--    relationships_demo --age=15 --nightclub --from-file       -> ERROR: age restriction
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation.Relationships;
with Aclida.CLI.Validation.Constraints;
with Aclida.Standard_String_Operations;
with Relationships_Demo_Handler;
with Relationships_Demo_Types;

procedure Relationships_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Relationships_Demo_Handler;
   package Types renames Relationships_Demo_Types;
   package Rel renames Aclida.CLI.Validation.Relationships;
   package Ops renames Aclida.Standard_String_Operations;

   use Aclida.String_Types;
   use Rel;  -- Import relationship constraint API
   use Aclida.CLI.Validation.Constraints;  -- Import typed constraint API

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
   --  Define Flags for At_Least_One Group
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
   --  Define Flags for Value-Based Constraints
   ---------------------------------------------------------------------------

   --  For When_Value_Requires: --login-method=Basic requires these
   Username_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("username"),
      Short_Name  => 'u',
      Description => To_String_Type ("Provide username (required when --login-method=Basic)"));

   Password_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("password"),
      Short_Name  => 'p',
      Description => To_String_Type ("Provide password (required when --login-method=Basic)"));

   --  For When_Value_Forbids: --mode=Restricted forbids this
   Admin_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("admin"),
      Short_Name  => 'A',
      Description => To_String_Type ("Enable admin mode (forbidden when --mode=Restricted)"));

   --  For Declarative Rule: age-restricted feature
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

   --  At least one required group flags
   Root.Add_Flag (App, From_File_Flag);
   Root.Add_Flag (App, From_Stdin_Flag);

   --  Co-occurring group flags
   Root.Add_Flag (App, Encrypt_Flag);
   Root.Add_Flag (App, Sign_Flag);

   --  Requires rule flags
   Root.Add_Flag (App, Output_File_Flag);
   Root.Add_Flag (App, Compress_Flag);

   --  Value-based constraint flags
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
   --  Define Constraints Using NEW DECLARATIVE API
   ---------------------------------------------------------------------------

   --  PATTERN: Mutually Exclusive
   --  Only one of --verbose or --quiet can be specified
   Root.Add_Constraint (App,
     Mutually_Exclusive ([Ops.To_Unbounded_String ("verbose"),
                          Ops.To_Unbounded_String ("quiet")]));

   --  PATTERN: At Least One Required
   --  At least one of --from-file or --from-stdin must be specified
   Root.Add_Constraint (App,
     At_Least_One ([Ops.To_Unbounded_String ("from-file"),
                    Ops.To_Unbounded_String ("from-stdin")]));

   --  PATTERN: Co-Occurring
   --  --encrypt and --sign must both be specified, or neither
   Root.Add_Constraint (App,
     Co_Occurring ([Ops.To_Unbounded_String ("encrypt"),
                    Ops.To_Unbounded_String ("sign")]));

   --  PATTERN: Conflicts (bidirectional)
   --  --json and --xml cannot be used together
   Root.Add_Constraint (App,
     Conflicts ("json", "xml"));

   --  PATTERN: Requires
   --  --compress requires --output-file to be specified
   Root.Add_Constraint (App,
     Requires ("compress", "output-file"));

   --  VALUE-BASED: When_Value_Requires (OLD API - for comparison)
   --  If --login-method=Basic, require both --username AND --password
   Root.Add_Constraint (App,
     When_Value_Requires ("login-method", "Basic",
                          [Ops.To_Unbounded_String ("username"),
                           Ops.To_Unbounded_String ("password")]));

   --  TYPED CONSTRAINT: Using strongly-typed helper for enum-based requirement
   --  If --login-method=Basic (enum value), require username and password
   --
   --  This uses the NEW STRONGLY-TYPED HELPER API:
   --  - Compile-time enum value checking (Basic is Login_Method type)
   --  - Concise syntax: no manual Rule/Cond/Eff construction needed
   --  - Type-safe and ergonomic!
   --
   --  NOTE: Same Phase 6 limitation - value extraction not yet implemented.
   Root.Add_Constraint (App,
     Types.Login_Method_Options.When_Value_Requires(
       Types.Login_Method_Option, Types.Basic,
       [To_String_Type("username"), To_String_Type("password")]));

   --  VALUE-BASED: When_Value_Forbids (OLD API - for comparison)
   --  If --mode=Restricted, forbid --admin
   Root.Add_Constraint (App,
     When_Value_Forbids ("mode", "Restricted",
                         [Ops.To_Unbounded_String ("admin")]));

   --  TYPED CONSTRAINT: Using strongly-typed helper for enum-based restriction
   --  If --mode=Restricted (enum value), forbid admin flag
   --
   --  This demonstrates the ergonomic helper API - much cleaner than manual
   --  Rule construction!
   --
   --  NOTE: Same Phase 6 limitation - value extraction not yet implemented.
   Root.Add_Constraint (App,
     Types.Access_Mode_Options.When_Value_Forbids(
       Types.Mode_Option, Types.Restricted,
       [To_String_Type("admin")]));

   --  TYPED CONSTRAINT: Age Restriction using MANUAL BUILDER (old way)
   --  If --age < 18 and --nightclub is set, violation
   --
   --  This demonstrates the lower-level constraint builder API:
   Root.Add_Constraint (App,
     Rule (Cond => Present(Types.Age_Option) and
                   Types.Age_Options.Constraints(Types.Age_Option).Less_Than(18) and
                   Present(Args.Argument_Access(Nightclub_Flag)),
           Eff  => Fail));

   --  TYPED CONSTRAINT: Age Restriction using NEW HELPER (ergonomic way!)
   --  If --age < 18, forbid --nightclub
   --
   --  This uses the NEW STRONGLY-TYPED HELPER API:
   --  - Type-safe: Compiler ensures age value is Age_Range (0..150)
   --  - No string parsing: Direct integer comparison
   --  - Auto-generated message: Describes the constraint violation
   --  - Concise syntax: No manual Rule/Cond/Eff construction needed
   --
   --  This is much cleaner than the manual builder above!
   Root.Add_Constraint (App,
     Types.Age_Options.When_Less_Than_Forbids(
       Types.Age_Option, 18,
       [To_String_Type("nightclub")]));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Relationships_Demo;
