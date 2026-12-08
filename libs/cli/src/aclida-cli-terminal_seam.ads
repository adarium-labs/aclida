-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Transitional seam from the CLI's String_Type text to the UTF-8 text of
--  Aclida.Terminal (ADR-0045, utf8-string-type U4-T, decision O-U4-1).
--
--  @description
--  Aclida.Terminal takes and returns Aclida.UTF_8.UTF_8_String (sub-lot U4-T).
--  The CLI still holds its text as String_Type until sub-lot U5. This private
--  package re-exports the terminal names with the String_Type profiles the CLI
--  uses, so the call sites change only in their prefix. Text crosses with
--  To_Text, which keeps the octets unchanged: no substitution and no copy
--  through Aclida.CLI.Text_Seam.To_UTF_8_Text, so a large output stays cheap.
--
--  To_Text is total (decision O-U4-6): well-formed octets are copied, and
--  ill-formed octets (a custom message, a command description, a translation)
--  are replaced by U+FFFD as Aclida.CLI.Text_Seam does. The package goes away
--  when U5 moves the CLI to UTF_8_String.
--
--  The terminal type names are subtypes of the Aclida.Terminal types, so a
--  Terminal or Terminal_Buffer of this package is the same type in the public
--  interface of Aclida.Terminal.
--
--  SPARK status: SPARK_Mode => Off, as the CLI bodies that call it.

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with String_Types;
with Termicap.Capabilities;

private package Aclida.CLI.Terminal_Seam
  with SPARK_Mode => Off
is

   subtype Terminal is Aclida.Terminal.Terminal;
   subtype Terminal_Buffer is Aclida.Terminal.Terminal_Buffer;
   subtype Sink_Kind is Aclida.Terminal.Sink_Kind;
   subtype Color_Mode is Aclida.Terminal.Color_Mode;

   --  The enumeration literals of the subtypes above are not redeclared by a
   --  subtype, so they are repeated here as constants.
   Stdout  : constant Sink_Kind := Aclida.Terminal.Stdout;
   Stderr  : constant Sink_Kind := Aclida.Terminal.Stderr;
   Capture : constant Sink_Kind := Aclida.Terminal.Capture;
   Auto    : constant Color_Mode := Aclida.Terminal.Auto;
   Always  : constant Color_Mode := Aclida.Terminal.Always;
   Never   : constant Color_Mode := Aclida.Terminal.Never;

   Empty_Buffer : constant Terminal_Buffer := Aclida.Terminal.Empty_Buffer;

   --  The UTF-8 text of Item: well-formed octets unchanged, ill-formed ones
   --  replaced by U+FFFD (total, O-U4-6).
   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String;

   function Plain (Item : String_Types.String_Type) return Terminal_Buffer;

   function Styled (Style : Aclida.Style.Style_Type; Item : String_Types.String_Type) return Terminal_Buffer;

   function Display_Width (Buffer : Terminal_Buffer) return Natural renames Aclida.Terminal.Display_Width;

   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal.Concat;

   function "&" (L, R : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal."&";

   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal.Append_Newline;

   function Indent (B : Terminal_Buffer; By : Natural) return Terminal_Buffer renames Aclida.Terminal.Indent;

   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal
   with Side_Effects;

   function Kind_Of (T : Terminal) return Sink_Kind renames Aclida.Terminal.Kind_Of;

   function Caps (T : Terminal) return Termicap.Capabilities.Terminal_Capabilities renames Aclida.Terminal.Caps;

   function Width (T : Terminal) return Positive renames Aclida.Terminal.Width;

   procedure Emit (T : in out Terminal; B : Terminal_Buffer) renames Aclida.Terminal.Emit;

   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer) renames Aclida.Terminal.Emit_Line;

   procedure Flush (T : in out Terminal) renames Aclida.Terminal.Flush;

   function Broken_Pipe (T : Terminal) return Boolean renames Aclida.Terminal.Broken_Pipe;

   function Write_Failed (T : Terminal) return Boolean renames Aclida.Terminal.Write_Failed;

   function Buffered_Output_Lost (T : Terminal) return Boolean renames Aclida.Terminal.Buffered_Output_Lost;

   procedure Reset_Failures (T : in out Terminal) renames Aclida.Terminal.Reset_Failures;

   function Write_Failure_Message (T : Terminal) return String renames Aclida.Terminal.Write_Failure_Message;

   function Write_Failure_Number (T : Terminal) return Integer renames Aclida.Terminal.Write_Failure_Number;

   function Render_To_String_Type
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return String_Types.String_Type;

   function Needs_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean
     renames Aclida.Terminal.Needs_Background_Mode;

   function Resolve_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Aclida.Style.Background_Mode
     renames Aclida.Terminal.Resolve_Background_Mode;

end Aclida.CLI.Terminal_Seam;
