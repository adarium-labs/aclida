-------------------------------------------------------------------------------
--  Help_Surface_Probe - Application-style probe of the shipped help surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  This program `with`s only the shipped aclida_cli library.  It builds a
--  help document through the public Builder/Renderer handle API, installs a
--  v2 Renderer_Func that pulls its section through the public help facade,
--  renders, frees, and prints the byte size of the public help types so the
--  ADR-0036 report can name the largest one per anystrings backend.
--
--  Every size is asserted against MAX_PUBLIC_HELP_TYPE_BYTES (8 KiB,
--  llr_12_help.27); the first violation makes the probe exit non-zero.
--
--  The companion help_surface_negative project names the now-private IR
--  records and the test seams and MUST fail to compile.

with Ada.Command_Line;
with Ada.Text_IO;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;
with Aclida.Terminal;
with Help_Surface_Renderers;

procedure Help_Surface_Probe is
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Help renames Aclida.CLI.Help;
   package Term renames Aclida.Terminal;

   --  Maximum configuration of the help bounds (libs/cli/alire.toml:
   --  Max_Annotations_Per_Entry last = 32, Max_Examples last = 64).
   Max_Config_Annotations : constant := 32;
   Max_Config_Examples    : constant := 64;

   Max_Public_Help_Type_Bytes : constant := 8192;

   --  Measurement objects are declared here, not a help document: each is a
   --  few KB and the point is to measure the public types an application can
   --  name.
   Annotations_Max    : Help.Annotation_List (Help.Max_Annotations_Per_Entry);
   Annotations_Config : Help.Annotation_List (Max_Config_Annotations);
   Examples_Max       : Help.Example_Vector (Help.Max_Examples);
   Examples_Config    : Help.Example_Vector (Max_Config_Examples);

   Failures : Natural := 0;

   Procedure_Name : constant String := "help_surface_probe";

   App  : constant Root.Root_Command_Access := Root.New_Root_Command (To_String_Type (Procedure_Name), Empty_String);
   Doc  : Help.Help_Document;
   Text : String_Type;

   procedure Check (Name : String; Bytes : Natural) is
   begin
      Ada.Text_IO.Put_Line (Name & "= " & Natural'Image (Bytes));
      if Bytes > Max_Public_Help_Type_Bytes then
         Ada.Text_IO.Put_Line ("FAIL size " & Name);
         Failures := Failures + 1;
      end if;
   end Check;

begin
   --@covers llr_12_help.27
   Root.Clear_Translation_Function (App);
   Root.Set_Section_Renderer (App, Help.Section_Options, Help_Surface_Renderers.Facade_Renderer'Access);

   Help.Builder.Build_Help_Document
     (Root_Cmd   => App,
      Command_Id => Root.Get_Command_Id (App),
      Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
      Use_Path   => False,
      Width      => 80,
      Document   => Doc);
   Text := Help.Renderer.Render (Doc);
   Help.Free (Doc);
   Text := Root.Generate_Help (App, Width => 80);

   Ada.Text_IO.Put_Line ("rendered_bytes= " & Natural'Image (Length (Text)));

   Check ("Help_Document", Help.Help_Document'Size / 8);
   Check ("Definition_Entry", Help.Definition_Entry'Size / 8);
   Check ("Annotation", Help.Annotation'Size / 8);
   Check ("Annotation_List", Annotations_Max'Size / 8);
   Check ("Annotation_List_32", Annotations_Config'Size / 8);
   Check ("Example_Entry", Help.Example_Entry'Size / 8);
   Check ("Example_Vector", Examples_Max'Size / 8);
   Check ("Example_Vector_64", Examples_Config'Size / 8);
   Check ("Terminal_Buffer", Term.Terminal_Buffer'Size / 8);
   Check ("Definition_Entry_Worst", (Help.Definition_Entry'Size - Annotations_Max'Size + Annotations_Config'Size) / 8);

   if Failures > 0 then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   end if;
end Help_Surface_Probe;
