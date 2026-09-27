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
with Aclida.CLI.Arity;

with Aclida_Docgen.Command_Handlers;

package body Aclida_Docgen.Command
  with SPARK_Mode => Off
is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ari renames Aclida.CLI.Arity;
   package Handlers renames Aclida_Docgen.Command_Handlers;

   use type Root.Root_Command_Access;

   --------------------------------------------------------------------------
   --  Current-run handle set + globals
   --------------------------------------------------------------------------

   type Handle_Set is record
      App         : Root.Root_Command_Access := null;
      Output_Dir  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Input_Path  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Format      : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Section     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Separator   : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Date        : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Title       : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Source      : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Manual      : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      See_Also    : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      No_Section  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Verbose     : Aclida.CLI.Arguments.Flag_Access := null;
   end record;

   --  The captured-handle pattern (ADR-0015) stores NOT NULL handles in the
   --  command; this current-run record needs the nullable class-wide
   --  access type precisely because it is a "no handle yet" deferred global
   --  (see Aclida.CLI.Arguments.Nullable_Argument_Access).  Since
   --  Argument_Access is a NOT NULL SUBTYPE of it, the recorded handles are
   --  passed directly to the factories and accessors, which insert the
   --  not-null check; New_Run guarantees they are populated.

   Current : Handle_Set;
   Run_Dispatched   : Boolean       := False;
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
             String_Types.To_String_Type
               (String'("render reference documentation from the Command IR JSON dump")),
           Handler     => Handlers.Handle_Parse'Access);

      Root.Set_Version (Current.App, String_Types.To_String_Type (String'("0.1.0-dev")));
      Root.Add_Author (Current.App, String_Types.To_String_Type (String'("Aclida Contributors")));

      Current.Output_Dir :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("output-dir")),
           Description =>
             String_Types.To_String_Type
               (String'("(REQUIRED) directory for generated pages (created if missing)")),
           Arity_In    => Ari.Exactly (1));

      Current.Input_Path :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("input")),
           Description =>
             String_Types.To_String_Type
               (String'("read the dump from FILE instead of standard input")),
           Arity_In    => Ari.Optional);

      Current.Format :=
        Format_Enum_Args.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("format")),
           Description =>
             String_Types.To_String_Type
               (String'("output format: man | markdown (default: man)")),
           Default     => Aclida_Docgen.Defaults.Default_Format);

      Current.Section :=
        Section_Int_Args.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("section")),
           Description =>
             String_Types.To_String_Type
               (String'("man section N, 1..9 (default: 1)")),
           Arity_In    => Ari.Optional);

      Current.Separator :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("separator")),
           Description =>
             String_Types.To_String_Type
               (String'("filename/reference separator, default ""-"""
                        & " (shared by both formats)")),
           Default     =>
             String_Types.To_String_Type
               (String'(Aclida_Docgen.Defaults.Default_Separator)),
           Arity_In    => Ari.Optional);

      Current.Date :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("date")),
           Description =>
             String_Types.To_String_Type
               (String'("reproducibility date YYYY-MM-DD (man .TH date;"
                        & " accepted but unused by markdown)")),
           Arity_In    => Ari.Optional);

      Current.Title :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("title")),
           Description =>
             String_Types.To_String_Type
               (String'("override the .TH title on the root page")),
           Arity_In    => Ari.Optional);

      Current.Source :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("source")),
           Description =>
             String_Types.To_String_Type
               (String'("override .TH source (default: ""<title> <version>"")")),
           Arity_In    => Ari.Optional);

      Current.Manual :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("manual")),
           Description =>
             String_Types.To_String_Type
               (String'("override .TH manual (default: ""<title>"")")),
           Arity_In    => Ari.Optional);

      Current.See_Also :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("see-also")),
           Description =>
             String_Types.To_String_Type
               (String'("caller-supplied SEE ALSO entry NAME(S); repeatable"
                        & " (omitted section binds to --section)")),
           Arity_In    => Ari.Optional);

      Current.No_Section :=
        Strings.Create_Option
          (Long_Name   => String_Types.To_String_Type (String'("no-section")),
           Description =>
             String_Types.To_String_Type
               (String'("suppress one optional man section,"
                        & " repeatable / comma-separated")),
           Arity_In    => Ari.Optional);

      Current.Verbose :=
        Aclida.CLI.Arguments.New_Flag
          (Long_Name   => String_Types.To_String_Type (String'("verbose")),
           Description =>
             String_Types.To_String_Type
               (String'("surface unknown-member / tolerated-content warnings")));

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

      Run_Dispatched   := False;
      Handlers.Reset;
      Framework_Status := Root.Exit_Success;
   end New_Run;

   procedure Run_Parse (Argv : Aclida.Containers.String_Vectors.Vector) is
   begin
      Framework_Status := Root.Run (Current.App, Argv);
      Run_Dispatched   := True;
   end Run_Parse;

   --------------------------------------------------------------------------
   --  Run outcome accessors
   --------------------------------------------------------------------------

   --  Explicit-usage probe: Is_Set is the abstract primitive that ignores
   --  defaults (unlike Has_Value / Value_Count, which count Default_Values
   --  too).  The current-run handles are non-null after New_Run.
   function Was_Set
     (Handle : Aclida.CLI.Arguments.Nullable_Argument_Access) return Boolean
   is (Aclida.CLI.Arguments.Is_Set (Handle));

   --  UTF-8 image of the LAST bound occurrence of a single-valued string
   --  option: a repeated option follows the POSIX "last one wins"
   --  convention (the framework keeps every occurrence in argument order).
   --  Workaround until the framework governs option occurrences
   --  (docs/known-issues.md, KI-003).
   function Last_Image
     (Handle : Aclida.CLI.Arguments.Nullable_Argument_Access) return String
   is (String_Types.To_UTF_8
         (Strings.Get_Value_At (Handle, Strings.Value_Count (Handle))));

   function Has_Run return Boolean is
      (Run_Dispatched);

   function Exit_Status return Root.Exit_Code is
      (Framework_Status);

   function Section_Value return Section_Domain is
   begin
      if Was_Set (Current.Section) then
         return Section_Int_Args.Get_Value_At
           (Current.Section, Section_Int_Args.Value_Count (Current.Section));
      end if;
      return Section_Domain (Aclida_Docgen.Defaults.Default_Section);
   end Section_Value;

   function Verbose_Value return Boolean is
      (Aclida.CLI.Arguments.Is_Set (Current.Verbose));

   --------------------------------------------------------------------------
   --  Single-occurrence string options
   --------------------------------------------------------------------------

   function Output_Dir_Bound return Boolean is
      (Was_Set (Current.Output_Dir));

   function Output_Dir_Value return String is
      (Last_Image (Current.Output_Dir));

   function Input_Path_Bound return Boolean is
      (Was_Set (Current.Input_Path));

   function Input_Path_Value return String is
      (Last_Image (Current.Input_Path));

   function Format_Bound return Boolean is
      (Was_Set (Current.Format));

   function Format_Value return Aclida_Docgen.Defaults.Output_Format is
   begin
      if Was_Set (Current.Format) then
         return Format_Enum_Args.Get_Value_At
           (Current.Format, Format_Enum_Args.Value_Count (Current.Format));
      end if;
      return Aclida_Docgen.Defaults.Default_Format;
   end Format_Value;

   function Separator_Bound return Boolean is
      (Was_Set (Current.Separator));

   function Separator_Value return String is
      (Last_Image (Current.Separator));

   function Date_Bound return Boolean is
      (Was_Set (Current.Date));

   function Date_Value return String is
      (Last_Image (Current.Date));

   function Title_Bound return Boolean is
      (Was_Set (Current.Title));

   function Title_Value return String is
      (Last_Image (Current.Title));

   function Source_Bound return Boolean is
      (Was_Set (Current.Source));

   function Source_Value return String is
      (Last_Image (Current.Source));

   function Manual_Bound return Boolean is
      (Was_Set (Current.Manual));

   function Manual_Value return String is
      (Last_Image (Current.Manual));

   --------------------------------------------------------------------------
   --  Multi-occurrence string options
   --------------------------------------------------------------------------

   function See_Also_Count return Natural is
      (Strings.Value_Count (Current.See_Also));

   function See_Also_Value_At (Index : Positive) return String is
      (String_Types.To_UTF_8 (Strings.Get_Value_At (Current.See_Also, Index)));

   function No_Section_Count return Natural is
      (Strings.Value_Count (Current.No_Section));

   function No_Section_Value_At (Index : Positive) return String is
      (String_Types.To_UTF_8 (Strings.Get_Value_At (Current.No_Section, Index)));

   --------------------------------------------------------------------------
   --  Man-only usage detection + early-exit verdict
   --------------------------------------------------------------------------

   function Man_Only_Used return Boolean is
      (Was_Set (Current.Title)
        or else Was_Set (Current.Source)
        or else Was_Set (Current.Manual)
        or else Was_Set (Current.See_Also)
        or else Was_Set (Current.No_Section)
        or else Was_Set (Current.Section));

   function Handler_Did_Run return Boolean is
      (Handlers.Ran);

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
   Format_Enum_Args.Configure_Representation
     (Prefix => String_Types.To_String_Type (String'("Format_")));

end Aclida_Docgen.Command;
