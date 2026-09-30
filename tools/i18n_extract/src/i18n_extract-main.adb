-------------------------------------------------------------------------------
--  I18n_Extract - Generated .pot Skeleton for the Aclida Framework Messages
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Entry point.
--
--  The tool is built on `Libadalang.Helpers.App`, which supplies project
--  loading, scenario variables, charset handling, the analysis context and
--  the per-file dispatch.  Only the switches specific to this tool are added
--  on top of it.
--
--  All the work happens in `Report`, the `App_Post_Process` callback: the
--  framework appends every unit it parsed to `App_Job_Context.Units_Processed`
--  whether or not `Process_Unit` does anything, so `Report` walks them into the
--  `I18n_Extract.Pot` registry and renders the skeleton.  `Report` is declared
--  before the instantiation and completed after the switches, which is what
--  lets it read them.

with Ada.Command_Line;
with Ada.Directories;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Text_IO;

with GNATCOLL.Opt_Parse; use GNATCOLL.Opt_Parse;

with Libadalang.Analysis; use Libadalang.Analysis;
with Libadalang.Helpers;

with I18n_Extract.Pot;
with I18n_Extract.Walk;

procedure I18n_Extract.Main is

   procedure Report (Context : Libadalang.Helpers.App_Context; Jobs : Libadalang.Helpers.App_Job_Context_Array);
   --  Walk every unit the run parsed and write the catalog skeleton.
   --  @param Context The application context; unused
   --  @param Jobs The finished jobs, holding the units to report on

   package App is new
     Libadalang.Helpers.App
       (Name             => "i18n_extract",
        Description      =>
          "Emit the framework translation catalog skeleton (gettext .pot) "
          & "enumerated from the Aclida.CLI.I18n.Call_Sites call sites of an "
          & "Ada project.",
        App_Post_Process => Report);

   package Output is new
     GNATCOLL.Opt_Parse.Parse_Option
       (Parser      => App.Args.Parser,
        Short       => "-o",
        Long        => "--output",
        Help        => "Write the skeleton here instead of to standard output",
        Arg_Type    => Unbounded_String,
        Default_Val => Null_Unbounded_String);

   package Base_Directory is new
     GNATCOLL.Opt_Parse.Parse_Option
       (Parser      => App.Args.Parser,
        Long        => "--base-dir",
        Help        =>
          "Report file names relative to this directory rather than to the "
          & "project's own directory. Wanted when the project file is "
          & "generated somewhere below the sources it names.",
        Arg_Type    => Unbounded_String,
        Default_Val => Null_Unbounded_String);

   ------------
   -- Report --
   ------------

   procedure Report (Context : Libadalang.Helpers.App_Context; Jobs : Libadalang.Helpers.App_Job_Context_Array) is
      pragma Unreferenced (Context);

      Project_File : constant String := To_String (App.Args.Project_File.Get);

      Requested_Base : constant String := To_String (Base_Directory.Get);

      Base_Dir : constant String :=
        (if Requested_Base /= ""
         then Ada.Directories.Full_Name (Requested_Base)
         elsif Project_File = ""
         then Ada.Directories.Current_Directory
         else Ada.Directories.Containing_Directory (Ada.Directories.Full_Name (Project_File)));
   begin
      for Job of Jobs loop
         for Unit of Job.Units_Processed loop
            if Unit.Has_Diagnostics then
               for Diagnostic of Unit.Diagnostics loop
                  Ada.Text_IO.Put_Line
                    (Ada.Text_IO.Standard_Error, Unit.Get_Filename & ": " & Unit.Format_GNU_Diagnostic (Diagnostic));
               end loop;
            end if;

            I18n_Extract.Walk.Unit (Base_Dir, Unit);
         end loop;
      end loop;

      if I18n_Extract.Walk.Extraction_Failed then
         I18n_Extract.Walk.Report_Failures;
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;

      declare
         Document : constant String := I18n_Extract.Pot.Render;
         Target   : constant String := To_String (Output.Get);
      begin
         if Target = "" then
            Ada.Text_IO.Put (Document);
         else
            declare
               File : Ada.Text_IO.File_Type;
            begin
               Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Target);
               Ada.Text_IO.Put (File, Document);
               Ada.Text_IO.Close (File);
            exception
               when Ada.Text_IO.Name_Error | Ada.Text_IO.Use_Error =>
                  Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "i18n_extract: cannot write " & Target);
                  Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
            end;
         end if;
      end;

      Ada.Text_IO.Put_Line
        (Ada.Text_IO.Standard_Error,
         "i18n_extract: "
         & Natural'Image (I18n_Extract.Pot.Entry_Count)
         & " framework entries, "
         & Natural'Image (I18n_Extract.Pot.Application_Site_Count)
         & " application-catalogue sites");
   end Report;

begin
   App.Run;
end I18n_Extract.Main;
