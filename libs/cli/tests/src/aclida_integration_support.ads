-------------------------------------------------------------------------------
--  Aclida_Integration_Support - In-process integration helpers (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Integration_Support
--
--  Purpose: Test-only helpers for the in-process integration layer (KI-010):
--           run a root command with two Capture sinks and read back the
--           exact stdout, stderr and exit code; set environment variables
--           and put them back; create a scratch directory and point HOME /
--           XDG at it (so `completion --install` never touches the user's
--           shell configuration).
--
--  Requirements Coverage: support package for FUNC-CMD-022 (no requirement
--                         of its own).
--
--  External Effects: Mutates process environment variables and creates /
--                    removes directories under TMPDIR (or /tmp).
--  Thread Safety: Not thread-safe (library-level saved environment).
--  SPARK Status: Not Applicable (test code).

with Aclida.CLI.Commands.Root_Command;
with Aclida.Containers.String_Vectors;

package Aclida_Integration_Support is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Str_Vec renames Aclida.Containers.String_Vectors;

   LF : constant String := [1 => ASCII.LF];

   ---------------------------------------------------------------------------
   --  Captured runs
   ---------------------------------------------------------------------------

   --  What one run printed on each channel, as UTF-8 bytes, and its code.
   type Captured_Run (Out_Length, Err_Length : Natural) is record
      Code   : Root.Exit_Code;
      Stdout : String (1 .. Out_Length);
      Stderr : String (1 .. Err_Length);
   end record;

   --  Run App against Argv through two Capture sinks opened with
   --  Color => Never (FUNC-CMD-022).
   function Run_Captured (App : Root.Root_Command_Access; Argv : Str_Vec.Vector) return Captured_Run;

   --  Same, with a space-separated ASCII command line.
   function Run_Captured (App : Root.Root_Command_Access; Line : String) return Captured_Run;

   ---------------------------------------------------------------------------
   --  Environment (every change is recorded; Restore_Env undoes them all)
   ---------------------------------------------------------------------------

   procedure Set_Env (Name : String; Value : String);
   procedure Clear_Env (Name : String);

   --  Put back the value (or absence) each variable had before its first
   --  Set_Env / Clear_Env since the last Restore_Env.
   procedure Restore_Env;

   --  Disable colour through the environment: NO_COLOR set, FORCE_COLOR,
   --  CLICOLOR_FORCE and CLICOLOR cleared (recorded, see Restore_Env).
   procedure Use_No_Color;

   ---------------------------------------------------------------------------
   --  Scratch directories
   ---------------------------------------------------------------------------

   --  Create a new, empty, uniquely named directory under TMPDIR (or /tmp)
   --  and return its full path (no trailing slash).
   function Make_Scratch_Dir return String;

   --  Delete Path and everything below it (no error if it is gone).
   procedure Remove_Scratch_Dir (Path : String);

   --  HOME := Dir; XDG_DATA_HOME and XDG_CONFIG_HOME cleared (recorded).
   procedure Use_Scratch_Home (Dir : String);

   --  Raw bytes of a file.
   function Read_File (Path : String) return String;

end Aclida_Integration_Support;
