-------------------------------------------------------------------------------
--  Relationships Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Relationships_Demo_Types;

package body Relationships_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Relationships_Demo_Types;

   use type Types.Login_Method;
   use type Types.Access_Mode;

   procedure Handle_Command (Context : in out Ctx.Execution_Context) is
      --  Access flags from the execution context
      --  These have already passed relationship validation
      Verbose     : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("verbose"));
      Quiet       : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("quiet"));
      Json        : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("json"));
      Xml         : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("xml"));
      From_File   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("from-file"));
      From_Stdin  : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("from-stdin"));
      Encrypt     : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("encrypt"));
      Sign        : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("sign"));
      Output_File : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("output-file"));
      Compress    : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("compress"));
      Username    : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("username"));
      Password    : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("password"));
      Admin       : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("admin"));
      Nightclub   : constant Boolean :=
        Ctx.Get_Flag (Context, To_String_Type ("nightclub"));

      --  Access typed options
      Login_Method : constant Types.Login_Method :=
        Types.Login_Method_Options.Get_Value
          (Ctx.Get_Argument_Ref (Context, To_String_Type ("login-method")));
      Mode         : constant Types.Access_Mode :=
        Types.Access_Mode_Options.Get_Value
          (Ctx.Get_Argument_Ref (Context, To_String_Type ("mode")));
      Age          : constant Types.Age_Range :=
        Types.Age_Options.Get_Value
          (Ctx.Get_Argument_Ref (Context, To_String_Type ("age")));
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
         IO.Put_Line
           ("  Security: disabled (both --encrypt and --sign required)");
      end if;
      IO.New_Line;

      --  Show output options (requires: --compress requires --output-file)
      IO.Put_Line ("Output Options (Requires):");
      IO.Put_Line
        ("  Write to file: "
         & (if Output_File then "ENABLED" else "disabled"));
      IO.Put_Line
        ("  Compression: " & (if Compress then "ENABLED" else "disabled"));
      IO.New_Line;

      --  Show authentication (Requires_If_All: Basic requires username AND password)
      IO.Put_Line ("Authentication (Requires_If_All):");
      IO.Put_Line
        ("  Login Method: " & Types.Login_Method'Image (Login_Method));
      if Login_Method = Types.Basic then
         IO.Put_Line
           ("  Username: " & (if Username then "provided" else "missing"));
         IO.Put_Line
           ("  Password: " & (if Password then "provided" else "missing"));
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
      IO.Put_Line ("  Age: " & Types.Age_Range'Image (Age));
      IO.Put_Line
        ("  Nightclub access: "
         & (if Nightclub then "ENABLED" else "disabled"));
      if Age > 0 and then Age < 18 then
         IO.Put_Line
           ("  Note: Age < 18, nightclub would be forbidden if requested");
      end if;
      IO.New_Line;

      IO.Put_Line ("All relationship constraints validated successfully!");
      IO.New_Line;
      IO.Put_Line ("Try these commands to see validation errors:");
      IO.New_Line;
      IO.Put_Line ("  GROUPS:");
      IO.Put_Line ("    --verbose --quiet --from-file");
      IO.Put_Line ("      -> ERROR: mutually exclusive");
      IO.Put_Line ("    (no --from-file or --from-stdin)");
      IO.Put_Line ("      -> ERROR: one required");
      IO.Put_Line ("    --encrypt --from-file");
      IO.Put_Line ("      -> ERROR: co-occurring (missing --sign)");
      IO.New_Line;
      IO.Put_Line ("  RULES:");
      IO.Put_Line ("    --json --xml --from-file");
      IO.Put_Line ("      -> ERROR: conflicts");
      IO.Put_Line ("    --compress --from-file");
      IO.Put_Line ("      -> ERROR: requires (missing --output-file)");
      IO.New_Line;
      IO.Put_Line ("  EXTENDED RULES:");
      IO.Put_Line ("    --login-method=Basic --from-file");
      IO.Put_Line
        ("      -> ERROR: requires_if_all (missing --username and --password)");
      IO.Put_Line ("    --mode=Restricted --admin --from-file");
      IO.Put_Line ("      -> ERROR: conflicts_if");
      IO.New_Line;
      IO.Put_Line ("  CUSTOM VALIDATOR:");
      IO.Put_Line ("    --age=15 --nightclub --from-file");
      IO.Put_Line ("      -> ERROR: custom validator (age < 18)");

   end Handle_Command;

end Relationships_Demo_Handler;
