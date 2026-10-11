--------------------------------------------------------------------------------
--  Aclida.Defaults - Unified Defaults Configuration Surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults
--
--  Purpose:
--    Provide the framework-level default constants in one package: the
--    terminal-width configuration, the layout dimensions, the suggestion
--    thresholds and the built-in exit codes.  Every other tunable is per
--    root (Aclida.CLI.Help.Help_Layout, Aclida.CLI.Help.Help_Styles,
--    Aclida.CLI.Suggestions.Suggestion_Policy) or a compile-time Alire
--    configuration variable accessed through Aclida_Cli_Config.
--
--  Responsibilities:
--    * Declare the framework-level default constants in one package
--    * Expose the one process-wide Terminal_Width setting and its resolver
--    * Publish the built-in exit-code constants
--
--  Design Notes:
--    Compile-time capacity bounds are intentionally excluded from this
--    package.  They are provided through the Alire-generated
--    Aclida_Cli_Config package so that array bounds and container
--    capacities remain true compile-time values.
--
--    Framework wording is not configuration: it is the published msgid
--    inventory translated through the Aclida.CLI.I18n seam (llr_16_i18n),
--    not a value of this package.
--
--  External Effects: None during elaboration
--  Thread Safety: Terminal_Width is mutable and not synchronized
--  SPARK Status: SPARK-compatible declarations (constants, one variable, an
--    expression function); Resolved_Terminal_Width reads the terminal
--    (Termicap) in a body excluded from proof.
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-010)
--    @relation(FUNC-CONF-021) @relation(FUNC-CONF-052)

with String_Types; use String_Types;
with String_Types.Command_Line;
with Termicap.Dimensions;

package Aclida.Defaults
  with Elaborate_Body
is

   ---------------------------------------------------------------------------
   --  Terminal Width Configuration  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Discriminated configuration for the terminal width used by help and
   --  diagnostic rendering.  In Auto mode the framework consults Termicap at
   --  render time and falls back to Fallback when stdout is not a TTY.  In
   --  Forced mode the application supplies an explicit width that bypasses
   --  detection entirely.
   type Terminal_Width_Mode is (Auto, Forced);

   type Terminal_Width_Config (Mode : Terminal_Width_Mode := Auto) is record
      case Mode is
         when Auto =>
            Fallback : Positive;

         when Forced =>
            Value : Positive;
      end case;
   end record;

   ---------------------------------------------------------------------------
   --  Help Layout Defaults  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Default terminal-width configuration: auto-detect via Termicap with the
   --  Termicap fallback (DEFAULT_COLUMNS) used when stdout is not a TTY.
   Default_Terminal_Width : constant Terminal_Width_Config :=
     (Mode => Auto, Fallback => Termicap.Dimensions.DEFAULT_COLUMNS);

   --  The only process-wide configuration value of the framework
   --  (llr_19_config.2).  It is read by Resolved_Terminal_Width only
   --  (llr_19_config.4) and must be assigned at start-up, before the first
   --  Run / Generate_Help call; concurrent mutation is unsupported (TS §4.4).
   --  @relation(FUNC-CONF-003)
   Terminal_Width : Terminal_Width_Config := Default_Terminal_Width;

   Default_Indent                  : constant Natural := 2;
   Default_Column_Gap              : constant Positive := 2;
   Default_Left_Column_Cap_Percent : constant Positive := 40;
   --  Opt-in wide-layout column limit; callers preferring clap-rs-style width assign this value.
   Default_Wide_Terminal_Width     : constant Positive := 100;

   --  Resolve the effective terminal width from Terminal_Width.  In Forced
   --  mode the configured Value is returned verbatim.  In Auto mode the
   --  resolver consults Termicap and returns the detected column count when
   --  stdout is a TTY; otherwise it returns the configured Fallback.
   --  Suitable as a default expression for parameters expecting a Positive
   --  width.
   function Resolved_Terminal_Width return Positive;

   ---------------------------------------------------------------------------
   --  Suggestion Thresholds  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   Default_Max_Levenshtein_Distance : constant Natural := 3;
   Default_Max_Suggestions          : constant Natural := 3;

   ---------------------------------------------------------------------------
   --  Exit Codes  @relation(FUNC-CONF-052)
   ---------------------------------------------------------------------------

   subtype Exit_Code is String_Types.Command_Line.Exit_Status;
   use type Exit_Code;

   Exit_Success       : constant Exit_Code := String_Types.Command_Line.Success;
   Exit_Failure       : constant Exit_Code := String_Types.Command_Line.Failure;
   Exit_Usage_Error   : constant Exit_Code := 2;
   Exit_Internal      : constant Exit_Code := 3;
   --  A hook rejection ends the run with its own declared status, distinct
   --  from the usage-error status (llr_3_hooks.14).  Under Style_Sysexits
   --  the framework reports 78 (EX_CONFIG) instead.
   Exit_Hook_Rejected : constant Exit_Code := 4;

   --  The framework-class exit codes are RESERVED: the run can emit them
   --  for its own reasons under every style, so an application must not
   --  redeclare them (they would silently shadow the guarantee
   --  llr_7_exit_codes.16).  The reserved set is:
   --    * 2  Exit_Usage_Error   (a usage error under the plain styles)
   --    * 3  Exit_Internal      (an internal error under every style)
   --    * 4  Exit_Hook_Rejected (a hook rejection under the plain styles)
   --    * 64 EX_USAGE           (a usage error under Style_Sysexits)
   --    * 78 EX_CONFIG          (a hook rejection under Style_Sysexits)
   --  0, 1 and 70 stay declarable: handlers return 0/1, and the internal
   --  error never maps to 70 (it stays Exit_Internal = 3).
   function Is_Reserved_Exit_Code (Code : Exit_Code) return Boolean
   is (Code = Exit_Usage_Error
       or else Code = Exit_Internal
       or else Code = Exit_Hook_Rejected
       or else Code = 64
       or else Code = 78);

end Aclida.Defaults;
