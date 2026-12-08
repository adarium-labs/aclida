-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test-support facade over Aclida.Terminal with the String_Type profiles the
--  CLI uses (ADR-0045, utf8-string-type U4-T, decision O-U4-1).
--
--  @description
--  The CLI test suites hold their expected text as String_Type. The CLI's own
--  transitional seam (Aclida.CLI.Terminal_Seam) is a private child, so the
--  test crate cannot name it; this public copy gives the same profiles. Text
--  crosses with To_Text, which has the contract of the seam's To_Text. The package goes
--  away with the seam when U5 moves the CLI to UTF_8_String.

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with String_Types;
with Termicap.Capabilities;

package Aclida_Test_Terminal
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

   --  The text of Buffer, as String_Type (the octets are unchanged).
   function Text (Buffer : Terminal_Buffer) return String_Types.String_Type;

   function Span_Count (Buffer : Terminal_Buffer) return Natural renames Aclida.Terminal.Span_Count;

   --  The UTF-8 text of Item, as Aclida.CLI.Terminal_Seam.To_Text: well formed,
   --  kept unchanged; ill formed within the limit, U+FFFD per ill-formed
   --  subpart. (Ill formed above the limit: see the body.)
   function To_Text (Item : String_Types.String_Type) return Aclida.UTF_8.UTF_8_String;

   function Plain (Item : String_Types.String_Type) return Terminal_Buffer;

   function Styled (Style : Aclida.Style.Style_Type; Item : String_Types.String_Type) return Terminal_Buffer;

   --  Item is one UTF-8 scalar.
   function Repeat_Plain (Item : String_Types.String_Type; Count : Natural) return Terminal_Buffer;

   function Display_Width (Item : String_Types.String_Type) return Natural;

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

   function Captured (T : Terminal) return String_Types.String_Type;

   procedure Emit (T : in out Terminal; B : Terminal_Buffer) renames Aclida.Terminal.Emit;

   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer) renames Aclida.Terminal.Emit_Line;

   procedure New_Line (T : in out Terminal; Count : Positive := 1);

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

end Aclida_Test_Terminal;
