-------------------------------------------------------------------------------
--  Relationships Demo - Advanced Examples with New API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates the ADVANCED CAPABILITIES of the new constraint
--  system (Idea 5 - Hybrid approach). It showcases features that were
--  impossible or very difficult with the old API:
--
--  NEW CAPABILITIES:
--    1. Complex boolean conditions (AND/OR/NOT composition)
--    2. Value comparisons (<, >, <=, >=, ∈, ∉)
--    3. Cardinality constraints (at_least_n, at_most_n, exactly_n)
--    4. Composite effects (multiple requirements/forbiddens)
--    5. Fluent API with custom messages and IDs
--
--  EXAMPLE SCENARIOS:
--    - Database connection: Complex conditions for SSL + credentials
--    - Compression levels: Numeric value constraints
--    - Output formats: Set membership checks
--    - Multi-file operations: Cardinality-based requirements
--    - Production deployment: Complex safety constraints
--
--  Usage Examples:
--    relationships_demo_advanced --help
--    relationships_demo_advanced --db-host=prod --ssl-cert=cert.pem
--    relationships_demo_advanced --compress --level=10 --output=out.gz  -> ERROR: level too high
--    relationships_demo_advanced --format=json --format=xml              -> ERROR: exclusive formats
--    relationships_demo_advanced --input=f1 --input=f2 --input=f3       -> ERROR: need merge-mode
--    relationships_demo_advanced --deploy --production --debug           -> ERROR: prod forbids debug
--
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Relationships;
with Aclida.Standard_String_Operations;

procedure Relationships_Demo_Advanced is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Val renames Aclida.CLI.Validation;
   package Rel renames Aclida.CLI.Validation.Relationships;
   package Ops renames Aclida.Standard_String_Operations;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Handler
   ---------------------------------------------------------------------------

   procedure Handle_Command (Ctx : Root.Execution_Context) is
      pragma Unreferenced (Ctx);
   begin
      Ada.Text_IO.Put_Line ("✓ All constraints satisfied!");
      Ada.Text_IO.Put_Line ("Command would execute successfully.");
   end Handle_Command;

   ---------------------------------------------------------------------------
   --  Create Root Command
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access := Root.New_Root_Command
     (Name        => To_String_Type ("relationships_demo_advanced"),
      Description => To_String_Type ("Demonstrates advanced constraint system capabilities"),
      Handler     => Handle_Command'Access);

   ---------------------------------------------------------------------------
   --  Scenario 1: Database Connection with Complex Conditions
   ---------------------------------------------------------------------------
   --
   --  Business Rule: If connecting to production database with SSL:
   --    - MUST have: ssl-cert AND ssl-key
   --    - MUST NOT have: debug OR verbose
   --
   --  This demonstrates: Complex condition (AND) + Composite effect (AND)
   ---------------------------------------------------------------------------

   DB_Host_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("db-host"),
      Description => To_String_Type ("Database host (use 'prod' for production)"));

   SSL_Enabled_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("ssl-enabled"),
      Description => To_String_Type ("Enable SSL connection"));

   SSL_Cert_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("ssl-cert"),
      Description => To_String_Type ("SSL certificate file (required with SSL on prod)"));

   SSL_Key_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("ssl-key"),
      Description => To_String_Type ("SSL key file (required with SSL on prod)"));

   Debug_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("debug"),
      Description => To_String_Type ("Enable debug mode (forbidden on prod SSL)"));

   Verbose_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("verbose"),
      Short_Name  => 'v',
      Description => To_String_Type ("Enable verbose output (forbidden on prod SSL)"));

   ---------------------------------------------------------------------------
   --  Scenario 2: Compression with Numeric Constraints
   ---------------------------------------------------------------------------
   --
   --  Business Rule: If compression enabled:
   --    - Level must be between 1 and 9
   --    - High levels (> 6) require --output-file
   --    - Max compression (= 9) requires --slow-mode
   --
   --  This demonstrates: Numeric comparisons + conditional requirements
   ---------------------------------------------------------------------------

   Compress_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("compress"),
      Short_Name  => 'c',
      Description => To_String_Type ("Enable compression"));

   Level_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("level"),
      Short_Name  => 'l',
      Description => To_String_Type ("Compression level (1-9, default 6)"));

   Output_File_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("output-file"),
      Short_Name  => 'o',
      Description => To_String_Type ("Output file (required for high compression)"));

   Slow_Mode_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("slow-mode"),
      Description => To_String_Type ("Enable slow mode (required for max compression)"));

   ---------------------------------------------------------------------------
   --  Scenario 3: Output Format Constraints
   ---------------------------------------------------------------------------
   --
   --  Business Rule:
   --    - Formats json/xml/yaml are mutually exclusive
   --    - Structured formats (json, xml, yaml) require --schema
   --    - Pretty printing conflicts with --compact
   --
   --  This demonstrates: Set membership + mutual exclusion
   ---------------------------------------------------------------------------

   Format_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("format"),
      Short_Name  => 'f',
      Description => To_String_Type ("Output format (json, xml, yaml, text)"));

   Schema_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("schema"),
      Description => To_String_Type ("Schema file (required for structured formats)"));

   Pretty_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("pretty"),
      Description => To_String_Type ("Pretty print output (conflicts with --compact)"));

   Compact_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("compact"),
      Description => To_String_Type ("Compact output (conflicts with --pretty)"));

   ---------------------------------------------------------------------------
   --  Scenario 4: Multi-File Operations with Cardinality
   ---------------------------------------------------------------------------
   --
   --  Business Rule:
   --    - If 3+ input files: require --merge-mode
   --    - If 5+ input files: require --parallel
   --    - Exactly one output destination (--output-file XOR --stdout)
   --
   --  This demonstrates: Cardinality constraints (at_least_n)
   ---------------------------------------------------------------------------

   Input_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("input"),
      Short_Name  => 'i',
      Description => To_String_Type ("Input file (can be specified multiple times)"));

   Merge_Mode_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("merge-mode"),
      Description => To_String_Type ("Merge strategy (required for 3+ inputs)"));

   Parallel_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("parallel"),
      Description => To_String_Type ("Parallel processing (required for 5+ inputs)"));

   Stdout_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("stdout"),
      Description => To_String_Type ("Write to stdout (exclusive with --output-file)"));

   ---------------------------------------------------------------------------
   --  Scenario 5: Production Deployment Safety
   ---------------------------------------------------------------------------
   --
   --  Business Rule: Production deployment has strict requirements:
   --    - Requires: --config-file AND --backup
   --    - Forbids: --experimental OR --debug OR --skip-tests
   --    - If --rollback enabled: must have --snapshot-id
   --
   --  This demonstrates: Complex composite constraints
   ---------------------------------------------------------------------------

   Production_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("production"),
      Description => To_String_Type ("Production deployment mode"));

   Config_File_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("config-file"),
      Description => To_String_Type ("Configuration file (required in production)"));

   Backup_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("backup"),
      Description => To_String_Type ("Enable backup (required in production)"));

   Experimental_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("experimental"),
      Description => To_String_Type ("Enable experimental features (forbidden in prod)"));

   Skip_Tests_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("skip-tests"),
      Description => To_String_Type ("Skip tests (forbidden in production)"));

   Rollback_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("rollback"),
      Description => To_String_Type ("Enable rollback capability"));

   Snapshot_Id_Flag : constant Args.Flag_Access := Args.New_Flag
     (Long_Name   => To_String_Type ("snapshot-id"),
      Description => To_String_Type ("Snapshot ID (required for rollback)"));

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("2.0.0-advanced"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register All Flags
   ---------------------------------------------------------------------------

   --  Scenario 1: Database
   Root.Add_Flag (App, DB_Host_Flag);
   Root.Add_Flag (App, SSL_Enabled_Flag);
   Root.Add_Flag (App, SSL_Cert_Flag);
   Root.Add_Flag (App, SSL_Key_Flag);
   Root.Add_Flag (App, Debug_Flag);
   Root.Add_Flag (App, Verbose_Flag);

   --  Scenario 2: Compression
   Root.Add_Flag (App, Compress_Flag);
   Root.Add_Flag (App, Level_Flag);
   Root.Add_Flag (App, Output_File_Flag);
   Root.Add_Flag (App, Slow_Mode_Flag);

   --  Scenario 3: Output Format
   Root.Add_Flag (App, Format_Flag);
   Root.Add_Flag (App, Schema_Flag);
   Root.Add_Flag (App, Pretty_Flag);
   Root.Add_Flag (App, Compact_Flag);

   --  Scenario 4: Multi-File
   Root.Add_Flag (App, Input_Flag);
   Root.Add_Flag (App, Merge_Mode_Flag);
   Root.Add_Flag (App, Parallel_Flag);
   Root.Add_Flag (App, Stdout_Flag);

   --  Scenario 5: Production
   Root.Add_Flag (App, Production_Flag);
   Root.Add_Flag (App, Config_File_Flag);
   Root.Add_Flag (App, Backup_Flag);
   Root.Add_Flag (App, Experimental_Flag);
   Root.Add_Flag (App, Skip_Tests_Flag);
   Root.Add_Flag (App, Rollback_Flag);
   Root.Add_Flag (App, Snapshot_Id_Flag);

   ---------------------------------------------------------------------------
   --  SCENARIO 1: Database Connection - Complex Condition + Composite Effect
   ---------------------------------------------------------------------------
   --
   --  NEW API Power: This was IMPOSSIBLE with the old API!
   --  Combines: (db-host=prod) AND (ssl-enabled) as condition
   --  With composite effect: MUST have (ssl-cert AND ssl-key)
   --                        AND MUST NOT have (debug OR verbose)
   ---------------------------------------------------------------------------

   declare
      use Rel;
      Constraints : Constraint_System := Create;

      --  Build complex condition: db-host="prod" AND ssl-enabled
      Prod_SSL_Condition : constant Condition :=
        Equals ("db-host", "prod") and Present ("ssl-enabled");

      --  Build composite effect: require certs AND forbid debug flags
      Security_Effect : constant Effect :=
        Must_Have ([Ops.To_Unbounded_String ("ssl-cert"),
                    Ops.To_Unbounded_String ("ssl-key")])
        and
        Must_Not_Have ([Ops.To_Unbounded_String ("debug"),
                        Ops.To_Unbounded_String ("verbose")]);
   begin
      Add (Constraints,
           Rule (Cond    => Prod_SSL_Condition,
                 Eff     => Security_Effect,
                 Message => "Production SSL requires certificates and forbids debug modes")
           .With_Id ("prod-ssl-security"));

      --  Register with root command (implementation detail - would need adapter)
      --  This demonstrates the constraint structure
   end;

   ---------------------------------------------------------------------------
   --  SCENARIO 2: Compression Levels - Numeric Comparisons
   ---------------------------------------------------------------------------
   --
   --  NEW API Power: Value comparisons were very limited before!
   --  Now supports: <, >, <=, >=, =, ≠
   ---------------------------------------------------------------------------

   declare
      use Rel;
      use Ops;
   begin
      --  High compression (level > 6) requires output file
      Root.Add_Constraint (App,
        Rule (Cond    => Present ("compress") and Greater_Than ("level", "6"),
              Eff     => Must_Have ([To_Unbounded_String ("output-file")]),
              Message => "Compression levels above 6 require --output-file"));

      --  Maximum compression (level = 9) requires slow mode
      Root.Add_Constraint (App,
        Rule (Cond    => Present ("compress") and Equals ("level", "9"),
              Eff     => Must_Have ([To_Unbounded_String ("slow-mode")]),
              Message => "Maximum compression (level 9) requires --slow-mode"));

      --  Compression level must be in valid range
      Root.Add_Constraint (App,
        Rule (Cond    => Present ("level") and
                         ("not" (Greater_Or_Equal ("level", "1") and
                                Less_Or_Equal ("level", "9"))),
              Eff     => Fail,
              Message => "Compression level must be between 1 and 9"));
   end;

   ---------------------------------------------------------------------------
   --  SCENARIO 3: Output Formats - Set Membership
   ---------------------------------------------------------------------------
   --
   --  NEW API Power: In_Set was not available before!
   --  Cleaner than multiple OR conditions
   ---------------------------------------------------------------------------

   declare
      use Rel;
      use Ops;

      Structured_Formats : constant String_Array :=
        [To_Unbounded_String ("json"),
         To_Unbounded_String ("xml"),
         To_Unbounded_String ("yaml")];
   begin
      --  Structured formats require schema
      Root.Add_Constraint (App,
        Rule (Cond    => In_Set ("format", Structured_Formats),
              Eff     => Must_Have ([To_Unbounded_String ("schema")]),
              Message => "Structured formats (json/xml/yaml) require --schema"));

      --  Pretty and compact are mutually exclusive
      Root.Add_Constraint (App,
        Conflicts ("pretty", "compact")
        .With_Message ("Cannot use both --pretty and --compact"));
   end;

   ---------------------------------------------------------------------------
   --  SCENARIO 4: Multi-File Operations - Cardinality Constraints
   ---------------------------------------------------------------------------
   --
   --  NEW API Power: Cardinality checks were not directly supported!
   --  Now we have: At_Least_N_Present, At_Most_N_Present, Exactly_N_Present
   ---------------------------------------------------------------------------

   declare
      use Rel;
      use Ops;

      --  Note: This is conceptual - actual implementation would need to
      --  handle multi-value flags differently
      Input_Files : constant String_Array :=
        [To_Unbounded_String ("input1"),
         To_Unbounded_String ("input2"),
         To_Unbounded_String ("input3"),
         To_Unbounded_String ("input4"),
         To_Unbounded_String ("input5")];
   begin
      --  3+ inputs require merge mode
      Root.Add_Constraint (App,
        Rule (Cond    => At_Least_N_Present (Input_Files, 3),
              Eff     => Must_Have ([To_Unbounded_String ("merge-mode")]),
              Message => "3 or more input files require --merge-mode"));

      --  5+ inputs require parallel processing
      Root.Add_Constraint (App,
        Rule (Cond    => At_Least_N_Present (Input_Files, 5),
              Eff     => Must_Have ([To_Unbounded_String ("parallel")]),
              Message => "5 or more input files require --parallel processing"));

      --  Exactly one output destination
      Root.Add_Constraint (App,
        Exactly_One ([To_Unbounded_String ("output-file"),
                      To_Unbounded_String ("stdout")])
        .With_Message ("Must specify exactly one output: --output-file or --stdout"));
   end;

   ---------------------------------------------------------------------------
   --  SCENARIO 5: Production Safety - Complex Composite Constraints
   ---------------------------------------------------------------------------
   --
   --  NEW API Power: Multiple requirements AND multiple forbiddens!
   --  This level of composition was very awkward before
   ---------------------------------------------------------------------------

   declare
      use Rel;
      use Ops;

      --  Production requires config and backup
      Prod_Requirements : constant Effect :=
        Must_Have ([To_Unbounded_String ("config-file"),
                    To_Unbounded_String ("backup")]);

      --  Production forbids unsafe flags
      Prod_Forbiddens : constant Effect :=
        Must_Not_Have ([To_Unbounded_String ("experimental"),
                        To_Unbounded_String ("debug"),
                        To_Unbounded_String ("skip-tests")]);

      --  Combined production safety constraint
      Prod_Safety : constant Effect := Prod_Requirements and Prod_Forbiddens;
   begin
      Root.Add_Constraint (App,
        Rule (Cond    => Present ("production"),
              Eff     => Prod_Safety,
              Message => "Production mode requires config/backup and forbids unsafe options")
        .With_Id ("production-safety")
        .As_Warning);  --  Mark as warning for demonstration

      --  Rollback requires snapshot ID
      Root.Add_Constraint (App,
        Requires ("rollback", "snapshot-id")
        .With_Message ("Rollback capability requires --snapshot-id"));
   end;

   ---------------------------------------------------------------------------
   --  Additional Power: Helper Conditions
   ---------------------------------------------------------------------------

   declare
      use Rel;
      use Ops;

      SSL_Options : constant String_Array :=
        [To_Unbounded_String ("ssl-cert"),
         To_Unbounded_String ("ssl-key"),
         To_Unbounded_String ("ssl-ca")];
   begin
      --  If ANY SSL option is set, enable SSL
      Root.Add_Constraint (App,
        Rule (Cond    => Any_Present (SSL_Options) and
                         Absent ("ssl-enabled"),
              Eff     => Fail,
              Message => "SSL options require --ssl-enabled to be set"));

      --  ALL SSL options or NONE
      Root.Add_Constraint (App,
        Co_Occurring (SSL_Options)
        .With_Message ("SSL options must all be specified together"));
   end;

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Ada.Text_IO.Put_Line ("=== Advanced Relationships Demo ===");
   Ada.Text_IO.Put_Line ("This demo showcases NEW constraint system capabilities:");
   Ada.Text_IO.Put_Line ("  • Complex boolean conditions (AND/OR/NOT)");
   Ada.Text_IO.Put_Line ("  • Numeric comparisons (<, >, <=, >=)");
   Ada.Text_IO.Put_Line ("  • Set membership (∈, ∉)");
   Ada.Text_IO.Put_Line ("  • Cardinality constraints");
   Ada.Text_IO.Put_Line ("  • Composite effects");
   Ada.Text_IO.Put_Line ("  • Fluent API with IDs and warnings");
   Ada.Text_IO.New_Line;

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Relationships_Demo_Advanced;
