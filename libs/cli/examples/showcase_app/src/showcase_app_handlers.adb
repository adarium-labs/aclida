-------------------------------------------------------------------------------
--  Showcase App Handlers — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Every handler reads parsed values exclusively through the captured handles
--  declared in Showcase_App_Args.  No Ctx.Get_Argument / Get_Option / Get_Flag
--  calls are made — ADR-0015 compliant.
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Showcase_App_Args;
with Showcase_App_Types;
with String_Types; use String_Types;

package body Showcase_App_Handlers is

   package IO renames Ada.Text_IO;
   package A renames Showcase_App_Args;
   package T renames Showcase_App_Types;
   package Args renames Aclida.CLI.Arguments;

   ---------------------------------------------------------------------------
   --  Small helpers (no framework concept — just local string conveniences)
   ---------------------------------------------------------------------------

   function Yes_No (Flag : Args.Flag_Access) return String
   is (if Args.Get_Flag (Flag) then "yes" else "no");

   function Str_Or (Opt : Args.Argument_Access; Fallback : String) return String
   is (if T.Strings_Pkg.Has_Value (Opt) then To_Latin_1 (T.Strings_Pkg.Get_Value (Opt)) else Fallback);

   ---------------------------------------------------------------------------
   --  Verbosity helper — driven by the captured global flags
   ---------------------------------------------------------------------------

   function Is_Verbose return Boolean
   is (Args.Get_Flag (A.Verbose_Flag));
   function Is_Quiet return Boolean
   is (Args.Get_Flag (A.Quiet_Flag));

   procedure Echo (Message : String);
   procedure Echo (Message : String) is
   begin
      if not Is_Quiet then
         IO.Put_Line (Message);
      end if;
   end Echo;

   ---------------------------------------------------------------------------
   --  Handle_Root — invoked when no subcommand is supplied
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("showcase_app — pick a subcommand. Try --help.");
   end Handle_Root;

   ---------------------------------------------------------------------------
   --  Handle_Install — exhaustive typed-option reader
   ---------------------------------------------------------------------------

   procedure Handle_Install (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Package_Name : constant String := Str_Or (A.Install_Package_Arg, "");
      Host_Value   : constant String := Str_Or (A.Install_Host_Opt, "registry.local");
      Token_Value  : constant String := Str_Or (A.Install_Token_Opt, "");

      Port_Value : constant T.Port_Number :=
        (if T.Port_Numbers.Has_Value (A.Install_Port_Opt) then T.Port_Numbers.Get_Value (A.Install_Port_Opt) else 8443);

      Timeout_Value : constant T.Timeout_Seconds :=
        (if T.Timeout_Floats.Has_Value (A.Install_Timeout_Opt)
         then T.Timeout_Floats.Get_Value (A.Install_Timeout_Opt)
         else 30.0);

      Format_Value : constant T.Output_Format :=
        (if T.Output_Format_Enums.Has_Value (A.Install_Format_Opt)
         then T.Output_Format_Enums.Get_Value (A.Install_Format_Opt)
         else T.Text);
   begin
      Echo ("install: package         = " & Package_Name);
      Echo ("install: host            = " & Host_Value);
      Echo
        ("install: port            = " & Ada.Strings.Fixed.Trim (T.Port_Number'Image (Port_Value), Ada.Strings.Left));
      Echo
        ("install: timeout (sec)   = "
         & Ada.Strings.Fixed.Trim (T.Timeout_Seconds'Image (Timeout_Value), Ada.Strings.Left));
      Echo ("install: format          = " & T.Output_Format'Image (Format_Value));
      Echo ("install: token supplied  = " & (if Token_Value /= "" then "yes (redacted)" else "no"));
      Echo
        ("install: debug verbosity = "
         & Ada.Strings.Fixed.Trim (Natural'Image (Args.Get_Flag_Count (A.Debug_Flag)), Ada.Strings.Left));

      --  Repeatable --tag: one value per occurrence, in command-line order.
      for I in 1 .. T.Strings_Pkg.Value_Count (A.Install_Extra_Tags_Opt) loop
         Echo ("install: tag             = " & To_Latin_1 (T.Strings_Pkg.Get_Value_At (A.Install_Extra_Tags_Opt, I)));
      end loop;

      if Is_Verbose then
         IO.Put_Line ("install: verbose mode enabled");
      end if;
   end Handle_Install;

   ---------------------------------------------------------------------------
   --  Handle_Remove — variadic positional + mutually-exclusive flags
   ---------------------------------------------------------------------------

   procedure Handle_Remove (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Count : constant Natural := T.Strings_Pkg.Value_Count (A.Remove_Packages_Arg);
   begin
      Echo
        ("remove: "
         & Ada.Strings.Fixed.Trim (Natural'Image (Count), Ada.Strings.Left)
         & " package(s)"
         & "  force="
         & Yes_No (A.Remove_Force_Flag)
         & "  dry-run="
         & Yes_No (A.Remove_Dry_Run_Flag));
      for I in 1 .. Count loop
         Echo ("  - " & To_Latin_1 (T.Strings_Pkg.Get_Value_At (A.Remove_Packages_Arg, I)));
      end loop;
   end Handle_Remove;

   ---------------------------------------------------------------------------
   --  Nested-subcommand handlers (`config get` / `config set`)
   ---------------------------------------------------------------------------

   procedure Handle_Config_Get (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("config get " & Str_Or (A.Config_Get_Key_Arg, "<missing-key>"));
      --  Inherited from `config` (FUNC-ENV-014); SHOWCASE_CONFIG_HOME is
      --  out of scope here and stays unset.
      IO.Put_Line ("profile: " & Str_Or (A.Config_Profile_Env, "<none>"));
      IO.Put_Line ("config home: " & Str_Or (A.Config_Home_Env, "<out of scope>"));
   end Handle_Config_Get;

   procedure Handle_Config_Set (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line
        ("config set "
         & Str_Or (A.Config_Set_Key_Arg, "<missing-key>")
         & " = "
         & Str_Or (A.Config_Set_Value_Arg, "<missing-value>"));
   end Handle_Config_Set;

   ---------------------------------------------------------------------------
   --  Handle_Tag — Modular + Fixed_Point + constrained string positional
   ---------------------------------------------------------------------------

   procedure Handle_Tag (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Tag_Name : constant String := Str_Or (A.Tag_Name_Arg, "<missing>");

      --  --checksum is declared Required: Run rejects the command line before
      --  the handler runs when it is missing, so no fallback is needed.
      Checksum : constant T.Checksum_32 := T.Checksum_Modulars.Get_Value (A.Tag_Checksum_Opt);

      Ratio : constant T.Completion_Ratio :=
        (if T.Ratio_Fixed_Points.Has_Value (A.Tag_Ratio_Opt)
         then T.Ratio_Fixed_Points.Get_Value (A.Tag_Ratio_Opt)
         else 1.00);

      Fmt : constant T.Output_Format :=
        (if T.Output_Format_Enums.Has_Value (A.Tag_Format_Arg)
         then T.Output_Format_Enums.Get_Value (A.Tag_Format_Arg)
         else T.Text);

      --  Checksum in hexadecimal, as an Ada based literal ("16#CAFEBABE#")
      package Checksum_IO is new IO.Modular_IO (T.Checksum_32);
      Hex : String (1 .. 12);
   begin
      Checksum_IO.Put (Hex, Checksum, Base => 16);
      Echo ("tag: name     = " & Tag_Name);
      Echo ("tag: checksum = " & Ada.Strings.Fixed.Trim (Hex, Ada.Strings.Left));
      Echo ("tag: ratio    = " & Ada.Strings.Fixed.Trim (T.Completion_Ratio'Image (Ratio), Ada.Strings.Left));
      Echo ("tag: format   = " & T.Output_Format'Image (Fmt));
   end Handle_Tag;

   ---------------------------------------------------------------------------
   --  Handle_Stats — direct-mode subcommand reads variadic positionals
   ---------------------------------------------------------------------------

   procedure Handle_Stats (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      Count : constant Natural := T.Strings_Pkg.Value_Count (A.Stats_Paths_Arg);
   begin
      Echo ("stats: " & Ada.Strings.Fixed.Trim (Natural'Image (Count), Ada.Strings.Left) & " path(s) inspected");
      for I in 1 .. Count loop
         Echo ("  " & To_Latin_1 (T.Strings_Pkg.Get_Value_At (A.Stats_Paths_Arg, I)));
      end loop;
   end Handle_Stats;

   ---------------------------------------------------------------------------
   --  Hooks
   ---------------------------------------------------------------------------

   procedure Log_Before_Handler
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         --  XXX(t3): lossy Ada.Text_IO boundary, migrate via T3/T8
         IO.Put_Line
           (IO.Standard_Error,
            "[hook on_pre_handler] resolved command: " & To_Latin_1 (Ctx.Get_Command_Name (Context)));
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Log_Before_Handler;

   procedure Install_Audit_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         IO.Put_Line (IO.Standard_Error, "[hook on_post_handler/install] audit log entry written");
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Install_Audit_Hook;

   procedure Install_Fold_Tags
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         IO.Put_Line (IO.Standard_Error, "[hook on_post_parse/install] delimiter-separated tag values folded");
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Install_Fold_Tags;

   procedure Setup_Audit_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      --  On_Initialize runs before parsing: no flag (--verbose included) has
      --  a value yet, so this trace is unconditional.
      IO.Put_Line (IO.Standard_Error, "[hook on_initialize] audit-log resources loaded");
      Result := Hks.Hook_Types.Hook_Continue;
   end Setup_Audit_Log;

   procedure Expand_Shortcuts_Pre_Parse
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      --  Before parsing no flag has a value: this hook only marks the point.
      Result := Hks.Hook_Types.Hook_Continue;
   end Expand_Shortcuts_Pre_Parse;

   procedure Report_Parse_Error
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      --  On_Parse_Error hooks run before the framework aborts with a usage
      --  error (exit 2).  No flag is bound yet: unconditional trace.
      IO.Put_Line (IO.Standard_Error, "[hook on_parse_error] parse error observed");
      Result := Hks.Hook_Types.Hook_Continue;
   end Report_Parse_Error;

   procedure Log_Validation_Success
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         IO.Put_Line (IO.Standard_Error, "[hook on_validation_success] resolved value set logged");
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Log_Validation_Success;

   procedure Render_Validation_Failure
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         IO.Put_Line (IO.Standard_Error, "[hook on_validation_failure] rendering typed-rule violations");
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Render_Validation_Failure;

   procedure Suggest_Command_On_Not_Found
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      --  A parse error stops before the flags are bound: unconditional trace.
      IO.Put_Line (IO.Standard_Error, "[hook on_command_not_found] nearest-command suggestion surface");
      Result := Hks.Hook_Types.Hook_Continue;
   end Suggest_Command_On_Not_Found;

   procedure Flush_Audit_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result)
   is
      pragma Unreferenced (Context);
      pragma Unreferenced (Hook_Ctx);
   begin
      if Args.Get_Flag (A.Verbose_Flag) then
         IO.Put_Line (IO.Standard_Error, "[hook on_finalize] audit log flushed");
      end if;
      Result := Hks.Hook_Types.Hook_Continue;
   end Flush_Audit_Log;

end Showcase_App_Handlers;
