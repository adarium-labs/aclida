-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Seam from the CLI to Aclida.Terminal (ADR-0045, utf8-string-type U4-T, decision O-U4-1).
--
--  @description
--  Aclida.Terminal takes and returns Aclida.UTF_8.UTF_8_String. The terminal seam
--  and its migrated CLI call sites (sub-lot U5e) use the same type. This private
--  package re-exports the terminal names, so the call sites keep their prefix;
--  Plain, Styled and Render_To_Text are renamings.
--
--  The terminal type names are subtypes of the Aclida.Terminal types, so a
--  Terminal or Terminal_Buffer of this package is the same type in the public
--  interface of Aclida.Terminal.
--
--  SPARK status: SPARK_Mode => On (decision O-U4-11). Open has side effects
--  (Termicap snapshot, NO_COLOR): it is called as Aclida.Terminal.Open is.

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with Termicap.Capabilities;

private package Aclida.CLI.Terminal_Seam
  with SPARK_Mode => On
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

   function Plain (S : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer renames Aclida.Terminal.Plain;

   function Styled (Style : Aclida.Style.Style_Type; Text : Aclida.UTF_8.UTF_8_String) return Terminal_Buffer
   renames Aclida.Terminal.Styled;

   function Display_Width (Buffer : Terminal_Buffer) return Natural renames Aclida.Terminal.Display_Width;

   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal.Concat;

   function "&" (L, R : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal."&";

   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer renames Aclida.Terminal.Append_Newline;

   function Indent (B : Terminal_Buffer; By : Natural) return Terminal_Buffer renames Aclida.Terminal.Indent;

   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal renames Aclida.Terminal.Open;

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

   function Render_To_Text
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String
   renames Aclida.Terminal.Render_To_Text;

   function Needs_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean
   renames Aclida.Terminal.Needs_Background_Mode;

   function Resolve_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Aclida.Style.Background_Mode
   renames Aclida.Terminal.Resolve_Background_Mode;

end Aclida.CLI.Terminal_Seam;
