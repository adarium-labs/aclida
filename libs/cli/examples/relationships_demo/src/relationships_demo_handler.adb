-------------------------------------------------------------------------------
--  Relationships Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler body for the relationships_demo example.
--  Contains ZERO calls to Ctx.Get_Flag or Ctx.Get_Argument_Ref
--  (FUNC-HCAA-005, ADR-0015).  All state is read through the captured
--  handles declared in Relationships_Demo_Handler and through the typed
--  option handles declared in Relationships_Demo_Types.
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with Relationships_Demo_Types;

package body Relationships_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Relationships_Demo_Types;

   use type Types.Login_Method;
   use type Types.Access_Mode;

   procedure Handle_Command (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read flag state through captured handles — no context lookups.
      --  @relation(FUNC-HCAA-003)
      Verbose     : constant Boolean := Args.Get_Flag (Verbose_Flag);
      Quiet       : constant Boolean := Args.Get_Flag (Quiet_Flag);
      Json        : constant Boolean := Args.Get_Flag (Json_Flag);
      Xml         : constant Boolean := Args.Get_Flag (Xml_Flag);
      From_File   : constant Boolean := Args.Get_Flag (From_File_Flag);
      From_Stdin  : constant Boolean := Args.Get_Flag (From_Stdin_Flag);
      Encrypt     : constant Boolean := Args.Get_Flag (Encrypt_Flag);
      Sign        : constant Boolean := Args.Get_Flag (Sign_Flag);
      Output_File : constant Boolean := Args.Get_Flag (Output_File_Flag);
      Compress    : constant Boolean := Args.Get_Flag (Compress_Flag);
      Username    : constant Boolean := Args.Get_Flag (Username_Flag);
      Password    : constant Boolean := Args.Get_Flag (Password_Flag);
      Admin       : constant Boolean := Args.Get_Flag (Admin_Flag);
      Nightclub   : constant Boolean := Args.Get_Flag (Nightclub_Flag);

      --  Read typed option values through the shared typed handles.
      --  @relation(FUNC-HCAA-002)
      Login_Method : constant Types.Login_Method :=
        (if Types.Login_Method_Options.Has_Value (Types.Login_Method_Option)
         then Types.Login_Method_Options.Get_Value (Types.Login_Method_Option)
         else Types.None);

      Mode : constant Types.Access_Mode :=
        (if Types.Access_Mode_Options.Has_Value (Types.Mode_Option)
         then Types.Access_Mode_Options.Get_Value (Types.Mode_Option)
         else Types.Normal);

      Age : constant Types.Age_Range :=
        (if Types.Age_Options.Has_Value (Types.Age_Option) then Types.Age_Options.Get_Value (Types.Age_Option) else 0);

   begin
      IO.Put_Line ("=== Relationships Demo - Validated Configuration ===");
      IO.New_Line;

      --  Show output mode (mutually exclusive: verbose vs quiet)
      IO.Put_Line ("Output Mode (Mutually Exclusive):");
      if Verbose then
         IO.Put_Line ("  Mode: VERBOSE (detailed output)");
      elsif Quiet then
         IO.Put_Line ("  Mode: QUIET (minimal output)");
      else
         IO.Put_Line ("  Mode: NORMAL (default)");
      end if;
      IO.New_Line;

      --  Show input source (one required: --from-file or --from-stdin)
      IO.Put_Line ("Input Source (One Required):");
      if From_Stdin then
         IO.Put_Line ("  Source: STDIN (reading from standard input)");
      elsif From_File then
         IO.Put_Line ("  Source: FILE");
      end if;
      IO.New_Line;

      --  Show output format (conflicts: --json vs --xml)
      IO.Put_Line ("Output Format (Conflicts):");
      if Json then
         IO.Put_Line ("  Format: JSON");
      elsif Xml then
         IO.Put_Line ("  Format: XML");
      else
         IO.Put_Line ("  Format: default (text)");
      end if;
      IO.New_Line;

      --  Show security options (co-occurring: --encrypt and --sign)
      IO.Put_Line ("Security Options (Co-Occurring):");
      if Encrypt and Sign then
         IO.Put_Line ("  Encryption: ENABLED");
         IO.Put_Line ("  Signing: ENABLED");
      else
         IO.Put_Line ("  Security: disabled (both --encrypt and --sign required)");
      end if;
      IO.New_Line;

      --  Show output options (requires: --compress requires --output-file)
      IO.Put_Line ("Output Options (Requires):");
      IO.Put_Line ("  Write to file: " & (if Output_File then "ENABLED" else "disabled"));
      IO.Put_Line ("  Compression: " & (if Compress then "ENABLED" else "disabled"));
      IO.New_Line;

      --  Show authentication (Requires_If_All: Basic requires username AND password)
      IO.Put_Line ("Authentication (Requires_If_All):");
      IO.Put_Line ("  Login Method: " & Types.Login_Method'Image (Login_Method));
      if Login_Method = Types.Basic then
         IO.Put_Line ("  Username: " & (if Username then "provided" else "missing"));
         IO.Put_Line ("  Password: " & (if Password then "provided" else "missing"));
      elsif Login_Method = Types.Bearer then
         IO.Put_Line ("  Using Bearer token authentication");
      elsif Login_Method = Types.OAuth then
         IO.Put_Line ("  Using OAuth authentication");
      else
         IO.Put_Line ("  No authentication configured");
      end if;
      IO.New_Line;

      --  Show access mode (Conflicts_If: Restricted forbids Admin)
      IO.Put_Line ("Access Control (Conflicts_If):");
      IO.Put_Line ("  Mode: " & Types.Access_Mode'Image (Mode));
      IO.Put_Line ("  Admin: " & (if Admin then "ENABLED" else "disabled"));
      IO.New_Line;

      --  Show age-restricted features (Custom Validator)
      IO.Put_Line ("Age-Restricted Features (Custom Validator):");
      IO.Put_Line ("  Age: " & Ada.Strings.Fixed.Trim (Types.Age_Range'Image (Age), Ada.Strings.Left));
      IO.Put_Line ("  Nightclub access: " & (if Nightclub then "ENABLED" else "disabled"));
      if Age > 0 and then Age < 18 then
         IO.Put_Line ("  Note: Age < 18, nightclub would be forbidden if requested");
      end if;
      IO.New_Line;

      IO.Put_Line ("All relationship constraints validated successfully!");
      IO.New_Line;
      --  Each hint satisfies every other rule (--ssl or --debug is always
      --  required, --ssl needs --cert and --key, --debug forbids --quiet),
      --  so it shows exactly the error it announces.
      IO.Put_Line ("Try these commands to see validation errors:");
      IO.New_Line;
      IO.Put_Line ("  GROUPS:");
      IO.Put_Line ("    --verbose --quiet --from-file --ssl --cert --key");
      IO.Put_Line ("      -> ERROR: mutually exclusive");
      IO.Put_Line ("    --debug (no --from-file or --from-stdin)");
      IO.Put_Line ("      -> ERROR: one required");
      IO.Put_Line ("    --encrypt --from-file --debug");
      IO.Put_Line ("      -> ERROR: co-occurring (missing --sign)");
      IO.New_Line;
      IO.Put_Line ("  RULES:");
      IO.Put_Line ("    --json --xml --from-file --debug");
      IO.Put_Line ("      -> ERROR: conflicts");
      IO.Put_Line ("    --compress --from-file --debug");
      IO.Put_Line ("      -> ERROR: requires (missing --output-file)");
      IO.New_Line;
      IO.Put_Line ("  EXTENDED RULES:");
      IO.Put_Line ("    --login-method=basic --from-file --debug");
      IO.Put_Line ("      -> ERROR: requires_if_all (missing --username and --password)");
      IO.Put_Line ("    --mode=restricted --admin --from-file --debug");
      IO.Put_Line ("      -> ERROR: conflicts_if");
      IO.New_Line;
      IO.Put_Line ("  CUSTOM VALIDATOR:");
      IO.Put_Line ("    --age=15 --nightclub --from-file --debug");
      IO.Put_Line ("      -> ERROR: custom validator (age < 18)");
      IO.New_Line;
      IO.Put_Line ("  CONDITIONS AND EFFECTS (VCAR):");
      IO.Put_Line ("    --from-file");
      IO.Put_Line ("      -> ERROR: at least one of --ssl and --debug");
      IO.Put_Line ("    --ssl --from-file");
      IO.Put_Line ("      -> ERROR: --ssl requires --cert and --key");
      IO.Put_Line ("    --debug --quiet --from-file");
      IO.Put_Line ("      -> ERROR: --debug forbids --quiet");

   end Handle_Command;

end Relationships_Demo_Handler;
