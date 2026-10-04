-------------------------------------------------------------------------------
--  aclida_docgen - Command: the aclida-authored CLI of the tool (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  One parse run = one fresh Root_Command + one fresh handle set (the
--  framework writes parsed state into the objects the handles point to),
--  dispatched through the shared Run pipeline of the Root_Command entry
--  point.  See the package spec (aclida_docgen_command.ads) for the
--  contract; this body only owns marshalling and the current-run globals.

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Value_Source;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;

with Aclida_Docgen.Command_Handlers;

package body Aclida_Docgen.Command
  with SPARK_Mode => Off
is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handlers renames Aclida_Docgen.Command_Handlers;

   use type Root.Root_Command_Access;

   --------------------------------------------------------------------------
   --  Current-run handle set + globals
   --------------------------------------------------------------------------

   type Handle_Set is record
      App        : Root.Root_Command_Access := null;
      Output_Dir : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Input_Path : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Format     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Section    : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Separator  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Date       : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Title      : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Source     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Manual     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      See_Also   : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      No_Section : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Verbose    : Aclida.CLI.Arguments.Flag_Access := null;
   end record;

   --  The captured-handle pattern (ADR-0015) stores NOT NULL handles in the
   --  command; this current-run record needs the nullable class-wide
   --  access type precisely because it is a "no handle yet" deferred global
   --  (see Aclida.CLI.Arguments.Nullable_Argument_Access).  Since
   --  Argument_Access is a NOT NULL SUBTYPE of it, the recorded handles are
   --  passed directly to the factories and accessors, which insert the
   --  not-null check; New_Run guarantees they are populated.

   Current          : Handle_Set;
   Run_Dispatched   : Boolean := False;
   Framework_Status : Root.Exit_Code := Root.Exit_Success;

   --------------------------------------------------------------------------
   --  Root handler: supplied at library level by Command_Handlers (an
   --  access-to-subprogram stored inside the root command must denote a
   --  library-level procedure).  Value mapping happens in Options.Parse
   --  after the run; the handler's only job is to mark the run as
   --  dispatched-and-executed so a framework early exit (help/version) is
   --  distinguishable from a successful parse.
   --------------------------------------------------------------------------

   procedure New_Run is
   begin
      Current.App :=
        Root.New_Root_Command
          (Name        => String_Types.To_String_Type (String'("aclida-doc")),
           Description =>
             String_Types.To_String_Type (String'("render reference documentation from the Command IR JSON dump")),
           Handler     => Handlers.Handle_Parse'Access);

      Root.Set_Version (Current.App, String_Types.To_String_Type (String'("0.1.0-dev")));
      Root.Add_Author (Current.App, String_Types.To_String_Type (String'("Aclida Contributors")));

      Current.Output_Dir :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("output-dir")),
           Description => String_Types.To_String_Type (String'("directory for generated pages (created if missing)")),
           Required    => True);

      Current.Input_Path :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("input")),
           Description => String_Types.To_String_Type (String'("read the dump from FILE instead of standard input")));

      Current.Format :=
        Format_Enum_Args.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("format")),
           Description => String_Types.To_String_Type (String'("output format")),
           Default     => Aclida_Docgen.Defaults.Default_Format);

      Current.Section :=
        Section_Int_Args.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("section")),
           Description => String_Types.To_String_Type (String'("man section")),
           Default     => Section_Domain (Aclida_Docgen.Defaults.Default_Section));

      Current.Separator :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("separator")),
           Description =>
             String_Types.To_String_Type (String'("filename/reference separator (shared by both formats)")),
           Default     => String_Types.To_String_Type (String'(Aclida_Docgen.Defaults.Default_Separator)));

      Current.Date :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("date")),
           Description =>
             String_Types.To_String_Type
               (String'("reproducibility date YYYY-MM-DD (man .TH date;" & " accepted but unused by markdown)")));

      Current.Title :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("title")),
           Description => String_Types.To_String_Type (String'("override the .TH title on the root page")));

      Current.Source :=
        Strings.Create_Option
          (Long_Name    => String_Types.To_String_Type (String'("source")),
           Description  => String_Types.To_String_Type (String'("override the .TH source")),
           Default_Hint => "<title> <version>");

      Current.Manual :=
        Strings.Create_Option
          (Long_Name    => String_Types.To_String_Type (String'("manual")),
           Description  => String_Types.To_String_Type (String'("override the .TH manual")),
           Default_Hint => "<title>");

      --  The only repeatable options: one word per occurrence, never a
      --  greedy capture of the following bare tokens (ADR-0029).
      --  --no-section declares the delimiter ',' (One_Word): the framework
      --  splits EXAMPLES,AUTHORS into two values (FUNC-PARSE-015) and
      --  proposes the list form after a surplus word (FUNC-PARSE-023).
      Current.See_Also :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("see-also")),
           Description =>
             String_Types.To_String_Type
               (String'("caller-supplied SEE ALSO entry NAME(S)" & " (omitted section binds to --section)")),
           Occurrences => Aclida.CLI.Arguments.Repeatable);

      Current.No_Section :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("no-section")),
           Description => String_Types.To_String_Type (String'("suppress an optional man section")),
           Arity_In    => Aclida.CLI.Arguments.One_Plus,
           Delimiters  => ",",
           Occurrences => Aclida.CLI.Arguments.Repeatable);

      Current.Verbose :=
        Aclida.CLI.Arguments.New_Flag
          (Long_Name   => String_Types.To_String_Type (String'("verbose")),
           Description => String_Types.To_String_Type (String'("surface unknown-member / tolerated-content warnings")));

      Root.Add_Option (Current.App, Current.Output_Dir);
      Root.Add_Option (Current.App, Current.Input_Path);
      Root.Add_Option (Current.App, Current.Format);
      Root.Add_Option (Current.App, Current.Section);
      Root.Add_Option (Current.App, Current.Separator);
      Root.Add_Option (Current.App, Current.Date);
      Root.Add_Option (Current.App, Current.Title);
      Root.Add_Option (Current.App, Current.Source);
      Root.Add_Option (Current.App, Current.Manual);
      Root.Add_Option (Current.App, Current.See_Also);
      Root.Add_Option (Current.App, Current.No_Section);
      Root.Add_Flag (Current.App, Current.Verbose);

      --  The man-only options cannot be used with --format markdown: a rule
      --  of the framework, reported on their tokens (ADR-0030).
      Root.Add_Constraint
        (Current.App,
         Aclida.CLI.Validation.Typed_Rules.Rule
           (Format_Enum_Args.Constraints (Current.Format).Equals (Aclida_Docgen.Defaults.Format_Markdown),
            Aclida.CLI.Validation.Concrete_Effects.Must_Not_Have
              ([Current.Section,
                Current.Title,
                Current.Source,
                Current.Manual,
                Current.See_Also,
                Current.No_Section])));

      Run_Dispatched := False;
      Handlers.Reset;
      Framework_Status := Root.Exit_Success;
   end New_Run;

   procedure Set_Value_Checks (Date, Separator, See_Also, No_Section : Strings.Type_Validator_Access) is
   begin
      Strings.Set_Type_Validator (Current.Date, Date);
      Strings.Set_Type_Validator (Current.Separator, Separator);
      Strings.Set_Type_Validator (Current.See_Also, See_Also);
      Strings.Set_Type_Validator (Current.No_Section, No_Section);
   end Set_Value_Checks;

   procedure Run_Parse (Argv : Aclida.Containers.String_Vectors.Vector) is
   begin
      Framework_Status := Root.Run (Current.App, Argv);
      Run_Dispatched := True;
   end Run_Parse;

   --------------------------------------------------------------------------
   --  Run outcome accessors
   --------------------------------------------------------------------------

   --  Explicit-usage probe: Is_Set is the abstract primitive that ignores
   --  defaults (unlike Has_Value / Value_Count, which count Default_Values
   --  too).  The current-run handles are non-null after New_Run.  A typed
   --  option (Integers, Enumerations) with a Default reports Is_Set even when
   --  not given: Section_Bound reads the value source instead.
   function Was_Set (Handle : Aclida.CLI.Arguments.Nullable_Argument_Access) return Boolean
   is (Aclida.CLI.Arguments.Is_Set (Handle));

   --  UTF-8 image of a single-valued string option.  The framework's default
   --  Single occurrence policy (ADR-0029) rejects a repeat as a usage error,
   --  so the bound value is the only one.
   function Image (Handle : Aclida.CLI.Arguments.Nullable_Argument_Access) return String
   is (String_Types.To_UTF_8 (Strings.Get_Value (Handle)));

   function Has_Run return Boolean
   is (Run_Dispatched);

   function Exit_Status return Root.Exit_Code
   is (Framework_Status);

   function Section_Value return Section_Domain is
   begin
      if Was_Set (Current.Section) then
         return Section_Int_Args.Get_Value (Current.Section);
      end if;
      return Section_Domain (Aclida_Docgen.Defaults.Default_Section);
   end Section_Value;

   --  The typed option counts its declared default as a value (Is_Set is
   --  True without --section); the value source tells a given value apart.
   function Section_Bound return Boolean
   is (Aclida.CLI.Arguments.Get_Value_Source (Current.Section)
       not in Aclida.CLI.Value_Source.Default | Aclida.CLI.Value_Source.Unset);

   function Verbose_Value return Boolean
   is (Aclida.CLI.Arguments.Is_Set (Current.Verbose));

   --------------------------------------------------------------------------
   --  Single-occurrence string options
   --------------------------------------------------------------------------

   function Output_Dir_Bound return Boolean
   is (Was_Set (Current.Output_Dir));

   function Output_Dir_Value return String
   is (Image (Current.Output_Dir));

   function Input_Path_Bound return Boolean
   is (Was_Set (Current.Input_Path));

   function Input_Path_Value return String
   is (Image (Current.Input_Path));

   function Format_Bound return Boolean
   is (Was_Set (Current.Format));

   function Format_Value return Aclida_Docgen.Defaults.Output_Format is
   begin
      if Was_Set (Current.Format) then
         return Format_Enum_Args.Get_Value (Current.Format);
      end if;
      return Aclida_Docgen.Defaults.Default_Format;
   end Format_Value;

   function Separator_Bound return Boolean
   is (Was_Set (Current.Separator));

   function Separator_Value return String
   is (Image (Current.Separator));

   function Date_Bound return Boolean
   is (Was_Set (Current.Date));

   function Date_Value return String
   is (Image (Current.Date));

   function Title_Bound return Boolean
   is (Was_Set (Current.Title));

   function Title_Value return String
   is (Image (Current.Title));

   function Source_Bound return Boolean
   is (Was_Set (Current.Source));

   function Source_Value return String
   is (Image (Current.Source));

   function Manual_Bound return Boolean
   is (Was_Set (Current.Manual));

   function Manual_Value return String
   is (Image (Current.Manual));

   --------------------------------------------------------------------------
   --  Multi-occurrence string options
   --------------------------------------------------------------------------

   function See_Also_Count return Natural
   is (Strings.Value_Count (Current.See_Also));

   function See_Also_Value_At (Index : Positive) return String
   is (String_Types.To_UTF_8 (Strings.Get_Value_At (Current.See_Also, Index)));

   function No_Section_Count return Natural
   is (Strings.Value_Count (Current.No_Section));

   function No_Section_Value_At (Index : Positive) return String
   is (String_Types.To_UTF_8 (Strings.Get_Value_At (Current.No_Section, Index)));

   --------------------------------------------------------------------------
   --  Early-exit verdict (man-only usage is a framework rule, see New_Run)
   --------------------------------------------------------------------------

   function Handler_Did_Run return Boolean
   is (Handlers.Ran);

   function Generate_Help return String_Types.String_Type is
   begin
      --  The tool's parser pre-scans "--help" and returns before any run
      --  (help always wins, even among invalid arguments); make Generate_Help
      --  self-sufficient so the usage path can render the command surface
      --  without a prior New_Run.
      if Current.App = null then
         New_Run;
      end if;
      return Root.Generate_Help (Current.App);
   end Generate_Help;

begin
   --  Instance-level representation derivation: Format_Man /
   --  Format_Markdown strip their Format_ prefix, giving the user-facing
   --  "man" / "markdown" spellings of the tool contract.
   Format_Enum_Args.Configure_Representation (Prefix => String_Types.To_String_Type (String'("Format_")));

end Aclida_Docgen.Command;
