-------------------------------------------------------------------------------
--  Help_Surface_Probe - Application-style probe of the shipped help surface
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  This program `with`s only the shipped aclida_cli library.  It builds a
--  help document through the public Builder/Renderer handle API, renders it,
--  frees it, and prints the byte size of the remaining public help types so
--  the W2-RL3 report can name the largest one per anystrings backend.
--
--  Sizes come from the `'Size` attribute of the (constrained) subtypes, not
--  from objects, so declaring the probe does not itself put a help document
--  on the stack.
--
--  The companion help_surface_negative project names Section_Vector and
--  Help.Test_Seam and MUST fail to compile.

with Ada.Text_IO;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Help.Builder;
with Aclida.CLI.Help.Renderer;

procedure Help_Surface_Probe is
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Help renames Aclida.CLI.Help;

   --  Measurement objects are heap-allocated so the probe itself does not
   --  put a document-sized object on the 8 MiB main stack (which would
   --  overflow on vss and hide the point of the probe).
   type Section_Ptr is access Help.Help_Section;
   type Entry_Ptr is access Help.Definition_Entry;
   type Definition_List_Ptr is access Help.Definition_List;
   type Group_Ptr is access Help.Section_Group;
   type Group_List_Ptr is access Help.Group_List;

   Section        : constant Section_Ptr := new Help.Help_Section;
   Def_Entry      : constant Entry_Ptr := new Help.Definition_Entry;
   Entries        : constant Definition_List_Ptr := new Help.Definition_List (Help.Max_Entries_Per_Section);
   Group          : constant Group_Ptr := new Help.Section_Group;
   Groups         : constant Group_List_Ptr := new Help.Group_List (Help.Max_Groups_Per_Section);

   Procedure_Name : constant String := "help_surface_probe";

   App : constant Root.Root_Command_Access := Root.New_Root_Command (To_String_Type (Procedure_Name), Empty_String);
   Doc : Help.Help_Document;
   Text : String_Type;
begin
   Root.Clear_Translation_Function (App);

   Help.Builder.Build_Help_Document
     (Root_Cmd   => App,
      Command_Id => Root.Get_Command_Id (App),
      Path       => Cmd.Path_Vectors.Empty_Vector (Cmd.Max_Path_Depth),
      Use_Path   => False,
      Width      => 80,
      Document   => Doc);
   Text := Help.Renderer.Render (Doc);
   Help.Free (Doc);

   Ada.Text_IO.Put_Line ("rendered_bytes=" & Natural'Image (Length (Text)));
   Ada.Text_IO.Put_Line ("Help_Section=" & Natural'Image (Section.all'Size / 8));
   Ada.Text_IO.Put_Line ("Definition_Entry=" & Natural'Image (Def_Entry.all'Size / 8));
   Ada.Text_IO.Put_Line ("Definition_List=" & Natural'Image (Entries.all'Size / 8));
   Ada.Text_IO.Put_Line ("Section_Group=" & Natural'Image (Group.all'Size / 8));
   Ada.Text_IO.Put_Line ("Group_List=" & Natural'Image (Groups.all'Size / 8));
end Help_Surface_Probe;
