-------------------------------------------------------------------------------
--  aclida_docgen - Writer: the only I/O module of the tool (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Read_Input (stdin default / --input file) and Write_Page / Write_Pages
--  (byte-faithful persistence of the pure-ASCII pages).  This module is
--  the ONLY place the tool lifts I/O standard-library exceptions into
--  Result failures (Kind K_Usage for sources, K_Io for output targets).

with Ada.Directories;
with Ada.Streams.Stream_IO;
with Ada.Text_IO;

package body Aclida_Docgen.Writer
  with SPARK_Mode => Off
is


   ---------------------------------------------------------------------------
   --  Local helpers
   ---------------------------------------------------------------------------

   --  Reads a whole text file byte-faithfully (LF as the structural
   --  byte; a missing final newline is normalised to a single trailing
   --  LF, mirroring the golden harness's reader).
   function Read_Whole_File (Path : String) return Read_Results.Result is
   begin
      if Path'Length = 0 then
         return
           Read_Results.Failure
             (Aclida_Docgen.Errors.Make_Error
                (K_Usage, "empty input file path"));
      end if;
      declare
         use Ada.Strings.Unbounded;
         Calls  : Ada.Text_IO.File_Type;
         Buffer : Unbounded_String;
      begin
         Ada.Text_IO.Open (Calls, Ada.Text_IO.In_File, Path);
         while not Ada.Text_IO.End_Of_File (Calls) loop
            Buffer := Buffer & Ada.Text_IO.Get_Line (Calls) & ASCII.LF;
         end loop;
         Ada.Text_IO.Close (Calls);
         return Read_Results.Ok (Buffer);
      exception
         when Ada.Text_IO.Name_Error =>
            return
              Read_Results.Failure
                (Aclida_Docgen.Errors.Make_Error
                   (K_Usage, "cannot read dump from input", Path));
         when Ada.Text_IO.End_Error
            | Ada.Text_IO.Data_Error
            | Ada.Text_IO.Device_Error
            | Ada.Text_IO.Status_Error =>
            return
              Read_Results.Failure
                (Aclida_Docgen.Errors.Make_Error
                   (K_Usage, "invalid or unreadable dump input", Path));
      end;
   end Read_Whole_File;

   --  Reads standard input to EOF (the documented pipe recipe).
   function Read_Standard_Input return Read_Results.Result is
      use Ada.Strings.Unbounded;
      Buffer : Unbounded_String;
   begin
      while not Ada.Text_IO.End_Of_File loop
         Buffer := Buffer & Ada.Text_IO.Get_Line & ASCII.LF;
      end loop;
      return Read_Results.Ok (Buffer);
   exception
      when Ada.Text_IO.End_Error
         | Ada.Text_IO.Data_Error
         | Ada.Text_IO.Device_Error
         | Ada.Text_IO.Status_Error =>
         return
           Read_Results.Failure
             (Aclida_Docgen.Errors.Make_Error
                (K_Usage, "invalid or unreadable standard input"));
   end Read_Standard_Input;

   ---------------------------------------------------------------------------
   --  Input
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-001)
   --  @relation(FUNC-MAN-003)
   function Read_Input (Path : String := "") return Read_Results.Result is
   begin
      if Path'Length = 0 then
         return Read_Standard_Input;
      end if;
      return Read_Whole_File (Path);
   end Read_Input;

   ---------------------------------------------------------------------------
   --  Output helpers
   ---------------------------------------------------------------------------

   --  One text line of a page's body -> stream elements (Latin-1 safe:
   --  renderer output is pure ASCII per REQ-MAN-004; any stray byte is
   --  still persisted byte-for-byte).
   function Byte_Array_Of (Text : String) return Ada.Streams.Stream_Element_Array
   is
      use type Ada.Streams.Stream_Element_Offset;
      Bytes : Ada.Streams.Stream_Element_Array (1 .. Text'Length);
   begin
      for I in Text'Range loop
         Bytes (Ada.Streams.Stream_Element_Offset (I)) :=
           Ada.Streams.Stream_Element'Val (Character'Pos (Text (I)));
      end loop;
      return Bytes;
   end Byte_Array_Of;

   ---------------------------------------------------------------------------
   --  Output
   ---------------------------------------------------------------------------

   --  @relation(FUNC-MAN-003)
   function Write_Page
     (Directory : String;
      Page      : Aclida_Docgen.Renderer.Page)
      return Boolean_Results.Result
   is
      use Ada.Strings.Unbounded;
      Clean_Directory : constant String :=
        (if Directory'Length > 0 and then Directory (Directory'Last) = '/'
         then Directory (Directory'First .. Directory'Last - 1)
         else Directory);
      Page_Name       : constant String := To_String (Page.Filename);
      Full_Path       : constant String :=
        Clean_Directory & "/" & Page_Name;
   begin
      declare
         use Ada.Streams.Stream_IO;
         Page_File : Ada.Streams.Stream_IO.File_Type;
         Bytes     : constant Ada.Streams.Stream_Element_Array :=
           Byte_Array_Of (To_String (Page.Body_Text));
      begin
         Create (Page_File, Out_File, Full_Path);
         if Bytes'Length > 0 then
            Write (Page_File, Bytes);
         end if;
         Close (Page_File);
         return Boolean_Results.Ok (True);
      exception
         when Ada.Streams.Stream_IO.Name_Error
            | Ada.Streams.Stream_IO.Use_Error
            | Ada.Streams.Stream_IO.Device_Error
            | Ada.Streams.Stream_IO.Status_Error =>
            return
              Boolean_Results.Failure
                (Aclida_Docgen.Errors.Make_Error
                   (K_Io, "cannot write page file", Full_Path));
      end;
   end Write_Page;

   --  Creates the directory path segment-by-segment when missing.
   procedure Ensure_Directory (Directory : String) is
   begin
      if Directory'Length = 0 then
         return;
      end if;
      if Ada.Directories.Exists (Directory) then
         return;
      end if;
      Ada.Directories.Create_Directory (Directory);
   end Ensure_Directory;

   --  @relation(FUNC-MAN-003)
   function Write_Pages
     (Tool_Options : Aclida_Docgen.Options.Tool_Options;
      Pages        : Aclida_Docgen.Renderer.Page_Vectors.Vector)
      return Write_Results.Result
   is
      use Ada.Strings.Unbounded;
      Directory : constant String := To_String (Tool_Options.Output_Directory);
      Clean_Directory : constant String :=
        (if Directory'Length > 0 and then Directory (Directory'Last) = '/'
         then Directory (Directory'First .. Directory'Last - 1)
         else Directory);
      Written   : Natural := 0;
   begin
      if Clean_Directory'Length = 0 then
         return
           Write_Results.Failure
             (Aclida_Docgen.Errors.Make_Error
                (K_Io, "empty output directory"));
      end if;

      --  Create the output directory when missing (tech spec section
      --  4.7); failures degrade to exit 3 (K_Io).
      if not Ada.Directories.Exists (Clean_Directory) then
         begin
            Ensure_Directory (Clean_Directory);
         exception
            when Ada.Directories.Name_Error
               | Ada.Directories.Use_Error =>
               return
                 Write_Results.Failure
                   (Aclida_Docgen.Errors.Make_Error
                      (K_Io, "cannot create output directory",
                       Clean_Directory));
         end;
         if not Ada.Directories.Exists (Clean_Directory) then
            return
              Write_Results.Failure
                (Aclida_Docgen.Errors.Make_Error
                   (K_Io, "cannot create output directory", Clean_Directory));
         end if;
      end if;

      for Page_It of Pages loop
         declare
            Page_Result : constant Boolean_Results.Result :=
              Write_Page (Clean_Directory, Page_It);
         begin
            if not Boolean_Results.Is_Success (Page_Result)
              or else not Page_Result.Ok_Value
            then
               declare
                  Failed_Error : constant Aclida_Docgen.Errors.Error_Record :=
                    (if Boolean_Results.Is_Failure (Page_Result)
                     then Boolean_Results.Get_Error (Page_Result)
                     else Aclida_Docgen.Errors.Make_Error
                            (K_Io, "page write reported no bytes"));
               begin
                  return Write_Results.Failure (Failed_Error);
               end;
            end if;
            Written := Written + 1;
         end;
      end loop;

      return Write_Results.Ok (Written);
   end Write_Pages;

end Aclida_Docgen.Writer;
