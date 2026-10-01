-------------------------------------------------------------------------------
--  Options Demo Handler - Command Handler Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This handler demonstrates TYPE-SAFE value access using the
--  captured-handle pattern (FUNC-HCAA-002, ADR-0015):
--    - Reads typed option values through the shared handles declared in
--      Options_Demo_Types — no Ctx.Get_Argument_Ref calls.
--    - Type conversion and range/enum validation happened at parse time.
--    - Enum representations can differ from Ada enumeration literal names.
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed;
with Ada.Text_IO;
with String_Types; use String_Types;
with Options_Demo_Types;

package body Options_Demo_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Options_Demo_Types;

   --  Prints the values of a string option, one numbered line per value
   --  (every delimited field is one value, in command-line order).
   procedure Print_String_List (Title : String; Option : Types.Args.Argument_Access; Empty_Notice : String) is
      Count : constant Natural := Types.Strings.Value_Count (Option);
   begin
      IO.Put_Line (Title);
      IO.Put_Line ("  Count: " & Ada.Strings.Fixed.Trim (Natural'Image (Count), Ada.Strings.Left));
      if Count > 0 then
         IO.Put_Line ("  Values:");
         for I in 1 .. Count loop
            IO.Put_Line
              ("    ["
               & Ada.Strings.Fixed.Trim (Natural'Image (I), Ada.Strings.Left)
               & "]  "
               & To_Latin_1 (Types.Strings.Get_Value_At (Option, I)));
         end loop;
      else
         IO.Put_Line ("  " & Empty_Notice);
      end if;
      IO.New_Line;
   end Print_String_List;

   procedure Handle_Options (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Port_Value : constant Types.Port_Number :=
        (if Types.Port_Options.Has_Value (Types.Port_Option)
         then Types.Port_Options.Get_Value (Types.Port_Option)
         else 8080);

      Format_Value : constant Types.Output_Format :=
        (if Types.Format_Options.Has_Value (Types.Format_Option)
         then Types.Format_Options.Get_Value (Types.Format_Option)
         else Types.Format_Plain_Text_Enum);

      Profile_Value : constant Types.Output_Profile :=
        (if Types.Profile_Options.Has_Value (Types.Profile_Option)
         then Types.Profile_Options.Get_Value (Types.Profile_Option)
         else Types.Profile_Fast_Mode_Enum);

   begin
      IO.Put_Line ("=== Options Demo Output ===");
      IO.New_Line;

      IO.Put_Line ("Port (-p, --port):");
      IO.Put_Line ("  Value: " & Ada.Strings.Fixed.Trim (Types.Port_Number'Image (Port_Value), Ada.Strings.Left));
      IO.Put_Line ("  Range: 0 .. 65_535 (validated during parsing)");
      IO.New_Line;

      IO.Put_Line ("Format (-f, --format):");
      IO.Put_Line ("  Ada literal: " & Types.Output_Format'Image (Format_Value));
      IO.Put_Line ("  CLI value: " & To_Latin_1 (Types.Format_Options.Representation_Of (Format_Value)));
      IO.Put_Line ("  Allowed: plain-text, json, xml-doc, pretty-json");
      IO.New_Line;

      IO.Put_Line ("Profile (-r, --profile):");
      IO.Put_Line ("  Ada literal: " & Types.Output_Profile'Image (Profile_Value));
      IO.Put_Line ("  CLI value: " & To_Latin_1 (Types.Profile_Options.Representation_Of (Profile_Value)));
      IO.Put_Line ("  Allowed: fast_mode, safe_mode");
      IO.New_Line;

      case Format_Value is
         when Types.Format_Plain_Text_Enum  =>
            IO.Put_Line ("Output: Plain text format selected via trimmed prefix/suffix");

         when Types.Format_Json_Enum        =>
            IO.Put_Line ("Output: JSON format selected");

         when Types.Format_Xml_Enum         =>
            IO.Put_Line ("Output: XML document format selected via explicit representation");

         when Types.Format_Pretty_Json_Enum =>
            IO.Put_Line ("Output: Pretty JSON format selected");
      end case;

      IO.New_Line;

      Print_String_List
        (Title        => "Include (-i, --include):",
         Option       => Types.Include_Option,
         Empty_Notice => "(no include patterns specified)");

      Print_String_List (Title => "Tag (--tag):", Option => Types.Tag_Option, Empty_Notice => "(no tags specified)");

      -------------------------------------------------------------------------
      --  Default hint: --workers has no default value, so an absent option
      --  binds nothing; the hint is only shown by --help.
      -------------------------------------------------------------------------
      IO.Put_Line ("Workers (--workers):");
      if Types.Worker_Options.Has_Value (Types.Workers_Option) then
         IO.Put_Line
           ("  Threads: "
            & Ada.Strings.Fixed.Trim
                (Types.Worker_Count'Image (Types.Worker_Options.Get_Value (Types.Workers_Option)), Ada.Strings.Left));
      else
         IO.Put_Line ("  Threads: no value (the help hint is: number of CPUs)");
      end if;
      IO.New_Line;

      IO.Put_Line ("Try: options_demo --port=3000 --format=pretty-json --profile=safe_mode");
      IO.Put_Line ("Try: options_demo --include=*.txt,*.md -i c (comma-delimited, repeatable option)");
      IO.Put_Line ("Try: options_demo --tag 'a;b' c,d (variadic option with two delimiters)");
      IO.Put_Line ("Try: options_demo --format=xml-doc (explicit value mapping)");
      IO.Put_Line ("Try: options_demo --port=99999 (validation error at parse time)");
      IO.Put_Line ("Try: options_demo --help (to see type info in help)");
   end Handle_Options;

end Options_Demo_Handler;
