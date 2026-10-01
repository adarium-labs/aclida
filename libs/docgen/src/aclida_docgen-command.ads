-------------------------------------------------------------------------------
--  aclida_docgen - Command: the aclida-authored CLI of the tool
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Docgen.Command
--
--  Purpose:
--    The command-line surface of the aclida-doc TOOL crate, AUTHORED WITH
--    THE ACLIDA CLI LIBRARY ITSELF (dogfooding, ADR-0028): the argv token
--    walk, flag matching, typed option binding (integer --section 1..9,
--    boolean --verbose) and the --help / unknown-flag diagnostics run on
--    the framework's own Root_Command machinery instead of the former
--    hand-rolled parser.  --help, --version and unknown-option errors are
--    diagnosed by the framework itself.
--
--    The semantic layer stays in Aclida_Docgen.Options: this package only
--    marshals one parse run into fresh framework handles and exposes the
--    completed run's values (Bound state + Latin-1/UTF-8 images) for
--    Options' post-dispatch K_Usage rules.  argv itself never passes here;
--    the token walk is entirely the framework's.
--
--  Lifetime model:
--    Every parse run is SELF-CONTAINED: New_Run allocates a fresh
--    Root_Command record with fresh argument handle objects (framework
--    factories are stateful objects written by the parser), so repeated
--    Parse calls — the unit-test seam — never observe a previous run's
--    state.
--
--  Requirements Coverage:
--    * FUNC-MAN-003 — standalone tool surface (flags, usage text), now
--      framework-authored.  @relation(FUNC-MAN-003)
--
--  External Effects: None — Handle_Parse touches no files or streams.
--  Thread Safety: Not thread-safe — parse runs share the package body's
--    current-run globals by design (single-threaded tool).
--  SPARK Status: None — string-heavy tool crate; SPARK_Mode (Off).

with Aclida.Containers.String_Vectors;
with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida_Docgen.Defaults;

package Aclida_Docgen.Command
  with SPARK_Mode => Off
is

   --------------------------------------------------------------------------
   --  Typed-argument factory instantiation over the tool surface
   --------------------------------------------------------------------------

   --  Raw string options/values (bound occurrences kept in argument order).
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   --  The --format selector: framework-enforced allowed values.  The
   --  user-facing representations ("man" / "markdown") are derived from
   --  the literal names with the Format_ prefix trimmed (case-insensitive
   --  matching at parse time; an unknown value is a framework usage
   --  error).
   package Format_Enum_Args is new
     Aclida.CLI.Types.Constrained.Enumerations (T => Aclida_Docgen.Defaults.Output_Format);

   --  The man section 1..9 as a type-level domain (typed enforcement).
   type Section_Domain is range 1 .. 9;
   package Section_Int_Args is new Aclida.CLI.Types.Constrained.Integers (T => Section_Domain);

   --------------------------------------------------------------------------
   --  Run lifecycle
   --------------------------------------------------------------------------

   --  Allocates a fresh Root_Command with fresh handles (self-contained
   --  run; resets every previous run's outcome).
   procedure New_Run;

   --  Installs the value checks of the current run: the framework reports
   --  a rejected value as a diagnostic on its token (ADR-0030).  Must be
   --  called after New_Run, before Run_Parse.  A null check is skipped.
   procedure Set_Value_Checks (Date, Separator, See_Also, No_Section : Strings.Type_Validator_Access);

   --  Dispatches the synthetic argv (user tokens only, no program-name
   --  slot) through the framework's Run pipeline, exactly as the real
   --  argv path would.  Must be preceded by New_Run.
   procedure Run_Parse (Argv : Aclida.Containers.String_Vectors.Vector);

   --  True when a parse run has been dispatched for the current run.
   function Has_Run return Boolean;

   --------------------------------------------------------------------------
   --  Run outcome accessors
   --
   --  Valid only after New_Run/Run_Parse and before the next New_Run.
   --  Usage errors ARE the framework's: on a non-zero exit the framework
   --  has printed its own diagnostic and Options maps the outcome to
   --  Kind K_Usage (exit 1) with an empty message — main never reprints.
   --------------------------------------------------------------------------

   --  Framework exit status of the dispatched run.
   function Exit_Status return Aclida.CLI.Commands.Root_Command.Exit_Code;

   --  Re-export of the framework success status for the Options facade.
   Status_Success : constant Aclida.CLI.Commands.Root_Command.Exit_Code :=
     Aclida.CLI.Commands.Root_Command.Exit_Success;

   --  Framework-generated help body of the tool's own command surface.
   function Generate_Help return String_Types.String_Type;

   --  Typed values bound at parse time (defaults applied when the option
   --  was not bound, so these are total on a completed run).
   function Section_Value return Section_Domain;
   function Verbose_Value return Boolean;

   --  Single-occurrence string options: bound state + Latin-1 image.
   function Output_Dir_Bound return Boolean;
   function Output_Dir_Value return String;
   function Input_Path_Bound return Boolean;
   function Input_Path_Value return String;
   function Format_Bound return Boolean;
   function Format_Value return Aclida_Docgen.Defaults.Output_Format;
   function Separator_Bound return Boolean;
   function Separator_Value return String;
   function Date_Bound return Boolean;
   function Date_Value return String;
   function Title_Bound return Boolean;
   function Title_Value return String;
   function Source_Bound return Boolean;
   function Source_Value return String;
   function Manual_Bound return Boolean;
   function Manual_Value return String;

   --  Multi-occurrence string options (occurrence order).
   function See_Also_Count return Natural;
   function See_Also_Value_At (Index : Positive) return String
   with Pre => Index <= See_Also_Count;
   function No_Section_Count return Natural;
   function No_Section_Value_At (Index : Positive) return String
   with Pre => Index <= No_Section_Count;

   --  Any man-only option (--section, --title/--source/--manual,
   --  --see-also, --no-section) was explicitly bound in this run.
   function Man_Only_Used return Boolean;

   --  True when the framework executed the root handler (a successful,
   --  non-early-exit dispatch); False when the run early-exited (help /
   --  version — the framework has already printed its output).
   function Handler_Did_Run return Boolean;

end Aclida_Docgen.Command;
