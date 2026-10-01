-------------------------------------------------------------------------------
--  Options Demo Types - Type Definitions for Options Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package defines the custom types and typed option instantiations
--  for the options_demo example, demonstrating:
--    - Constrained integer type with range validation (Port_Number)
--    - Enumeration type with configurable user-facing representations
--      (Output_Format, Output_Profile)
--    - Option value surface (ADR-0031): a comma-delimited repeatable option
--      (--include), a variadic option with two delimiters (--tag) and an
--      integer option with a display-only default hint (--workers)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Options_Demo_Types is

   pragma Elaborate_Body;

   package Args renames Aclida.CLI.Arguments;
   package Arity renames Aclida.CLI.Arity;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Custom Types with Constraints
   ---------------------------------------------------------------------------

   --  Port number: 0-65_535 with automatic range validation
   type Port_Number is range 0 .. 65_535;

   --  Worker count: no default value, a display-only default hint instead
   type Worker_Count is range 1 .. 1_024;

   --  Output format: enum names trimmed for CLI/help, with one explicit mapping.
   type Output_Format is (Format_Plain_Text_Enum, Format_Json_Enum, Format_Xml_Enum, Format_Pretty_Json_Enum);

   --  Output profile: enum names trimmed and rendered with underscore separator.
   type Output_Profile is (Profile_Fast_Mode_Enum, Profile_Safe_Mode_Enum);

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   --  Integer option package for Port_Number
   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   --  Integer option package for Worker_Count
   package Worker_Options is new Aclida.CLI.Types.Constrained.Integers (T => Worker_Count);

   --  Enumeration option package for Output_Format
   package Format_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);

   --  Enumeration option package for Output_Profile
   package Profile_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Profile);

   ---------------------------------------------------------------------------
   --  Option Definitions (shared between main and handler)
   ---------------------------------------------------------------------------

   --  Typed integer option with range validation
   --  Help will show: "Port number (0 .. 65_535)"
   Port_Option : Aclida.CLI.Arguments.Argument_Access :=
     Port_Options.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port number"),
        Default     => 8080);

   --  Typed enum option with configurable values in help
   --  Help will show: "Output format (plain-text, json, xml-doc, pretty-json)"
   Format_Option : Aclida.CLI.Arguments.Argument_Access :=
     Format_Options.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Output format"),
        Default     => Format_Plain_Text_Enum);

   --  Typed enum option rendered with underscore-separated values.
   --  Help will show: "Output profile (fast_mode, safe_mode)"
   Profile_Option : Aclida.CLI.Arguments.Argument_Access :=
     Profile_Options.Create_Option
       (Long_Name   => To_String_Type ("profile"),
        Short_Name  => 'r',
        Description => To_String_Type ("Output profile naming style"),
        Default     => Profile_Fast_Mode_Enum);

   --  Repeatable, comma-delimited string option (FUNC-PARSE-015, ADR-0031).
   --  One occurrence takes ONE word (One_Word, the default capture) and
   --  splits it on ',': "--include=*.txt,*.md -i c" binds three values in
   --  order.  "--include a b" is a usage error whose help proposes the list
   --  form '--include a,b'.  The arity 1..infinity counts the fields of one
   --  occurrence; a delimiter needs an arity maximum > 1.
   --  Help left column will show: -i, --include <INCLUDE…>
   Include_Option : Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name   => To_String_Type ("include"),
        Short_Name  => 'i',
        Description => To_String_Type ("File patterns to include (can be repeated)"),
        Arity_In    => Arity.One_Plus,
        Delimiters  => To_String_Type (","),
        Occurrences => Args.Repeatable);

   --  Variadic delimited string option (FUNC-PARSE-015).  The delimiters
   --  are ',' (canonical) and ';' (alternative).  Word_Capture => Variadic:
   --  one occurrence also captures the following bare words, each split on
   --  the delimiters, until the next option: "--tag 'a;b' c,d" binds a, b,
   --  c, d.
   --  Help left column will show: --tag <TAG…>
   Tag_Option : Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name    => To_String_Type ("tag"),
        Description  => To_String_Type ("Tags to attach to the output"),
        Arity_In     => Arity.One_Plus,
        Delimiters   => To_String_Type (",;"),
        Word_Capture => Args.Variadic);

   --  Integer option without a default but with a display-only default hint
   --  (FUNC-HELP-020): help shows "[default: number of CPUs]", yet an absent
   --  --workers binds no value (Has_Value is False); the handler decides.
   --  Help left column will show: --workers <WORKERS>
   Workers_Option : Args.Argument_Access :=
     Worker_Options.Create_Option
       (Long_Name    => To_String_Type ("workers"),
        Description  => To_String_Type ("Number of worker threads"),
        Default_Hint => To_String_Type ("number of CPUs"));

end Options_Demo_Types;
