-------------------------------------------------------------------------------
--  Env_Vars_Handler - body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Text_IO;

with Aclida.CLI.Types;
with Aclida.CLI.Value_Source;

package body Env_Vars_Handler is

   package Args renames Aclida.CLI.Arguments;
   package VS renames Aclida.CLI.Value_Source;
   package Types renames Aclida.CLI.Types;

   function Trim (S : String) return String
   is (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   ---------------------------------------------------------------------------
   --  Format a single env-var line: NAME: source=... value=...
   --  Caller supplies the pre-formatted typed value so Print_Env_Line stays
   --  agnostic to the typed-env-var generic instance.
   ---------------------------------------------------------------------------
   procedure Print_Env_Line (Label : String; Var : Args.Argument_Access; Value_Str : String) is
      Source    : constant VS.Value_Source := Args.Get_Value_Source (Var);
      Sensitive : constant Boolean := Args.Is_Sensitive (Var);
   begin
      Ada.Text_IO.Put (Label & ": source=" & VS.Value_Source'Image (Source));
      if Sensitive then
         Ada.Text_IO.Put (" value=<redacted>");
      else
         Ada.Text_IO.Put (" value=" & Value_Str);
      end if;
      Ada.Text_IO.New_Line;
   end Print_Env_Line;

   --  Custom validator whose failure message quotes the rejected value: the
   --  framework must replace it with the generic sensitive rejection naming
   --  API_TOKEN and never echo the value (FUNC-SHELL-002-G).
   function Validate_Token (Value : Aclida.UTF_8.UTF_8_String) return Types.Validation_Result is
   begin
      --  Code points, not Length: Length counts bytes on standard and code
      --  units elsewhere, so the same token would pass on one back end and
      --  fail on another (KI-046 L2).
      if Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Value)'Length < 4 then
         return Types.Validation_Failure ("token '" & Value & "' is too short");
      end if;
      return Types.Validation_Success;
   end Validate_Token;

   ---------------------------------------------------------------------------
   --  Handle_Report (FUNC-ENV-013 captured-handle handler).
   ---------------------------------------------------------------------------
   procedure Handle_Report (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);

      function Port_Value return String
      is (if Port_Ints.Has_Value (PORT_Var) then Trim (Port_Range'Image (Port_Ints.Get_Value (PORT_Var))) else "");

      function Level_Value return String
      is (if Level_Enums.Has_Value (LOG_LEVEL_Var)
          then Trim (Log_Level'Image (Level_Enums.Get_Value (LOG_LEVEL_Var)))
          else "");

      function Force_Color_Value return String
      is (if Bools.Bool_Enums.Has_Value (FORCE_COLOR_Var)
          then Trim (Boolean'Image (Bools.Bool_Enums.Get_Value (FORCE_COLOR_Var)))
          else "");

      function Enable_Cache_Value return String
      is (if Bools.Bool_Enums.Has_Value (ENABLE_CACHE_Var)
          then Trim (Boolean'Image (Bools.Bool_Enums.Get_Value (ENABLE_CACHE_Var)))
          else "");
   begin
      Ada.Text_IO.Put_Line ("== Env Vars Report ==");
      Print_Env_Line ("PORT        ", PORT_Var, Port_Value);
      Print_Env_Line ("LOG_LEVEL   ", LOG_LEVEL_Var, Level_Value);
      Print_Env_Line ("API_TOKEN   ", API_TOKEN_Var, "");
      Print_Env_Line ("FORCE_COLOR ", FORCE_COLOR_Var, Force_Color_Value);
      Print_Env_Line ("ENABLE_CACHE", ENABLE_CACHE_Var, Enable_Cache_Value);
   end Handle_Report;

begin
   --  FUNC-CE-001: register an enum alias at package elaboration. "verbose"
   --  resolves to Debug at parse time, alongside canonical "debug".
   Level_Enums.Add_Alias_For (Entity => LOG_LEVEL_Var, Value => Debug, Alias => "verbose");

   --  Reject a token shorter than 4 characters: the framework's sensitive
   --  path must not echo it.  @relation(FUNC-SHELL-002-G)
   Strs.Add_Validator (API_TOKEN_Var, Validate_Token'Access);

end Env_Vars_Handler;
