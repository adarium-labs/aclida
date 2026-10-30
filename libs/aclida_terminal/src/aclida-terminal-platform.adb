--  Aclida.Terminal.Platform - the OS seam of the terminal sink (Body)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Write_All does the whole job in one C call, so the errno stored in the
--  package state is the one of the failing write() and nothing can overwrite
--  it in between. OS_Text then derives the message from that stored number,
--  never from a live errno.

with Ada.IO_Exceptions;
with Ada.Text_IO;
with Ada.Wide_Text_IO;
with Ada.Wide_Wide_Text_IO;

package body Aclida.Terminal.Platform
  with SPARK_Mode => Off
is

   use type Interfaces.C.int;
   use type Interfaces.C.size_t;

   Text_Buffer_Size : constant := 256;

   --  The facts of the last failed Write_All.
   Saved_Number : Integer := 0;
   Saved_Length : Natural := 0;
   Saved_Text   : String (1 .. Text_Buffer_Size) := [others => ' '];

   function Error_Text_Of (Number : Integer) return String is
      Buffer : aliased Interfaces.C.char_array (0 .. Interfaces.C.size_t (Text_Buffer_Size) - 1) :=
        [others => Interfaces.C.nul];
      Length : Interfaces.C.int;
   begin
      Length := C_Errno_Text (Interfaces.C.int (Number), Buffer, Interfaces.C.int (Text_Buffer_Size));
      --  Element-wise on purpose: Interfaces.C.To_Ada expects a char_array
      --  with a terminator and raises otherwise, which a bounded copy never
      --  guarantees. The helper returns the text length, 0 when there is
      --  none; the Max keeps the range empty (and the result "") for any
      --  count that is not positive, so no separate branch is needed.
      declare
         Text : String (1 .. Natural'Max (0, Integer (Length)));
      begin
         for I in Text'Range loop
            Text (I) := Character'Val (Interfaces.C.char'Pos (Buffer (Interfaces.C.size_t (I - 1))));
         end loop;
         return Text;
      end;
   end Error_Text_Of;

   --  Which streams the last Flush_Application_Streams lost bytes on.
   Flush_Failed_Flag : array (Stream_Fd) of Boolean := [others => False];

   procedure Flush_Application_Streams is

      --  Run one flush on its own: a Device_Error marks ITS stream only and
      --  is never propagated (the write that follows decides whether it
      --  matters), and it never stops the flushes after it. A Status_Error
      --  means the application closed that file: nothing is buffered there,
      --  so there is nothing to lose and nothing to report. (Mode_Error
      --  cannot occur: the standard output and error files are Out_File and
      --  Ada forbids resetting them.)
      procedure Try (Fd : Stream_Fd; Family : Flush_Family; Flush : not null access procedure) is
      begin
         if Forced_Flush_Failure (Fd) then
            Forced_Flush_Failure (Fd) := False;
            raise Ada.IO_Exceptions.Device_Error;
         end if;
         if Forced_Status_Error (Family, Fd) then
            Forced_Status_Error (Family, Fd) := False;
            raise Ada.IO_Exceptions.Status_Error;
         end if;
         Flush.all;
      exception
         when Ada.IO_Exceptions.Device_Error =>
            Flush_Failed_Flag (Fd) := True;

         when Ada.IO_Exceptions.Status_Error =>
            null;
      end Try;

      procedure Narrow_Out is
      begin
         Ada.Text_IO.Flush (Ada.Text_IO.Standard_Output);
      end Narrow_Out;

      procedure Narrow_Err is
      begin
         Ada.Text_IO.Flush (Ada.Text_IO.Standard_Error);
      end Narrow_Err;

      procedure Wide_Out is
      begin
         Ada.Wide_Text_IO.Flush (Ada.Wide_Text_IO.Standard_Output);
      end Wide_Out;

      procedure Wide_Err is
      begin
         Ada.Wide_Text_IO.Flush (Ada.Wide_Text_IO.Standard_Error);
      end Wide_Err;

      procedure Wide_Wide_Out is
      begin
         Ada.Wide_Wide_Text_IO.Flush (Ada.Wide_Wide_Text_IO.Standard_Output);
      end Wide_Wide_Out;

      procedure Wide_Wide_Err is
      begin
         Ada.Wide_Wide_Text_IO.Flush (Ada.Wide_Wide_Text_IO.Standard_Error);
      end Wide_Wide_Err;

   begin
      Flush_Failed_Flag := [others => False];
      Try (Stream_Fd'First, Narrow, Narrow_Out'Access);
      Try (Stream_Fd'First, Wide, Wide_Out'Access);
      Try (Stream_Fd'First, Wide_Wide, Wide_Wide_Out'Access);
      Try (Stream_Fd'Last, Narrow, Narrow_Err'Access);
      Try (Stream_Fd'Last, Wide, Wide_Err'Access);
      Try (Stream_Fd'Last, Wide_Wide, Wide_Wide_Err'Access);
   end Flush_Application_Streams;

   function Flush_Result (Fd : Stream_Fd) return Flush_Outcome is
   begin
      return (if Flush_Failed_Flag (Fd) then Flush_Lost_Bytes else Flush_Ok);
   end Flush_Result;

   function Write_All (Fd : Stream_Fd; Bytes : String) return Write_Outcome is
      Status : Interfaces.C.int;
      Errno  : aliased Interfaces.C.int := 0;
      Epipe  : aliased Interfaces.C.int := 0;
   begin
      Saved_Number := 0;
      Saved_Length := 0;

      if Bytes'Length = 0 then
         return Write_Ok;
      end if;

      --  The String is passed by address: a Character and a C char are one
      --  byte, so nothing is copied to the stack whatever Bytes' length.
      Status :=
        C_Write_All
          (Fd          => Interfaces.C.int (Fd),
           Buffer      => Bytes (Bytes'First)'Address,
           Length      => Interfaces.C.size_t (Bytes'Length),
           Saved_Errno => Errno'Access,
           Is_Epipe    => Epipe'Access);

      if Status = 0 then
         return Write_Ok;
      end if;

      Saved_Number := Integer (Errno);

      if Epipe /= 0 then
         return Write_Lost_Reader;
      end if;

      --  Derive the text from the SAVED number: strerror may touch errno,
      --  and the live value no longer belongs to our write.
      declare
         Text : constant String := Error_Text_Of (Integer (Errno));
      begin
         Saved_Length := Natural'Min (Text'Length, Saved_Text'Length);
         --  An empty slice assignment is a no-op: no guard for "no text".
         Saved_Text (1 .. Saved_Length) := Text (Text'First .. Text'First + Saved_Length - 1);
      end;

      return Write_Error;
   end Write_All;

   function OS_Error return Integer is
   begin
      return Saved_Number;
   end OS_Error;

   function OS_Text return String is
   begin
      return Saved_Text (1 .. Saved_Length);
   end OS_Text;

   function Is_Epipe (Number : Integer) return Boolean is
   begin
      return C_Errno_Is_Epipe_Number (Interfaces.C.int (Number)) /= 0;
   end Is_Epipe;

end Aclida.Terminal.Platform;
