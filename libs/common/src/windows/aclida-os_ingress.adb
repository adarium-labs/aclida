-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Windows body of Aclida.OS_Ingress (selected by the project file when ALIRE_HOST_OS is windows).
--  SPARK_Mode Off: this is the OS binding (ADR-0045 section 4.1, boundaries B-OS-3 and B-OS-4). It holds
--  the six Win32 bindings and the copies of memory, and no decision of format: the grammar of the command
--  line is Aclida.OS_Ingress_Splitting (proved), the format of an environment entry is
--  Aclida.OS_Ingress_Entries (proved), the decoding is Aclida.UTF_8.WTF_8 and Aclida.UTF_16_Walk.
--
--  Arguments: GetCommandLineW gives the buffer of the process (owned by the process, never freed). The line
--  is copied up to its terminating NUL into a Wide_String (1 .. N), so it is one-based and holds no U+0000
--  by construction (the premises of Split). The table is built once, at elaboration, in two passes of exact
--  size, and never changed.
--
--  Environment: one GetEnvironmentVariableW call into a buffer of 32 768 units (32 767 units and the
--  terminator, the documented Win32 limit of a value); SetLastError (0) before it and GetLastError after it
--  tell a present-empty value (error 0) from an absent one (error 203, ERROR_ENVVAR_NOT_FOUND); any other
--  code is an OS failure, returned as a failed Result with that native code (no exception). The block of
--  GetEnvironmentStringsW is owned by a limited controlled object, so that FreeEnvironmentStringsW runs once,
--  on every path out of Iterate_Environment.

with Ada.Finalization;
with Aclida.OS_Ingress_Entries;
with Aclida.OS_Ingress_Names;
with Aclida.OS_Ingress_Splitting;
with Aclida.UTF_16_Walk;
with Aclida.UTF_8.WTF_8;
with System;
with System.Storage_Elements;

package body Aclida.OS_Ingress
  with SPARK_Mode => Off
is

   use type System.Address;
   use type Interfaces.Unsigned_32;

   --  Win32 DWORD.
   subtype DWORD is Interfaces.Unsigned_32;

   --  The documented limit of an environment value (and of a command line): 32 767 units, and the terminator.
   VALUE_BUFFER_UNITS : constant := 32_768;

   --  ERROR_ENVVAR_NOT_FOUND.
   ERROR_ENVVAR_NOT_FOUND : constant DWORD := 203;

   function Get_Command_Line return System.Address;
   pragma Import (Stdcall, Get_Command_Line, "GetCommandLineW");

   function Get_Environment_Variable (Name, Buffer : System.Address; Size : DWORD) return DWORD;
   pragma Import (Stdcall, Get_Environment_Variable, "GetEnvironmentVariableW");

   procedure Set_Last_Error (Code : DWORD);
   pragma Import (Stdcall, Set_Last_Error, "SetLastError");

   function Get_Last_Error return DWORD;
   pragma Import (Stdcall, Get_Last_Error, "GetLastError");

   function Get_Environment_Strings return System.Address;
   pragma Import (Stdcall, Get_Environment_Strings, "GetEnvironmentStringsW");

   function Free_Environment_Strings (Block : System.Address) return Interfaces.Integer_32;
   pragma Import (Stdcall, Free_Environment_Strings, "FreeEnvironmentStringsW");

   --  The code unit at Offset units after Base.
   function Unit_At (Base : System.Address; Offset : Natural) return Wide_Character is
      Unit : Wide_Character
      with Import, Address => System.Storage_Elements."+" (Base, System.Storage_Elements.Storage_Offset (2 * Offset));
   begin
      return Unit;
   end Unit_At;

   --  The number of units before the terminating NUL of the string at Base.
   function Length_Of (Base : System.Address) return Natural is
      Count : Natural := 0;
   begin
      while Unit_At (Base, Count) /= Wide_Character'Val (0) loop
         Count := Count + 1;
      end loop;
      return Count;
   end Length_Of;

   --  The units of the string at Base up to its NUL, one-based.
   function Copy_Of (Base : System.Address) return Wide_String is
      Result : Wide_String (1 .. Length_Of (Base));
   begin
      for I in Result'Range loop
         Result (I) := Unit_At (Base, I - 1);
      end loop;
      return Result;
   end Copy_Of;

   ---------------
   -- Arguments --
   ---------------

   type Argument_Table (Count, Total : Natural) is record
      Units   : Wide_String (1 .. Total);
      Starts  : Aclida.OS_Ingress_Splitting.Natural_Array (1 .. Count);
      Lengths : Aclida.OS_Ingress_Splitting.Natural_Array (1 .. Count);
   end record;

   function Build (Line : Wide_String) return Argument_Table
   with Pre => Line'First = 1 and then (for all Unit of Line => Unit /= Wide_Character'Val (0));

   function Build (Line : Wide_String) return Argument_Table is
   begin
      return
         Table :
           Argument_Table
             (Aclida.OS_Ingress_Splitting.Argument_Count (Line), Aclida.OS_Ingress_Splitting.Total_Units (Line))
      do
         Aclida.OS_Ingress_Splitting.Split (Line, Table.Units, Table.Starts, Table.Lengths);
      end return;
   end Build;

   --  The command line of the process, split once.
   Arguments : constant Argument_Table := Build (Copy_Of (Get_Command_Line));

   --  The units of argument Index.
   function Slice (Index : Positive) return Wide_String
   is (Arguments.Units (Arguments.Starts (Index) + 1 .. Arguments.Starts (Index) + Arguments.Lengths (Index)));

   function Argument_Count return Natural
   is (Arguments.Count);

   --  The raw octets, the text, the scalar count and the boundaries of an argument are those of the same units:
   --  the raw octets are the WTF-8 form of the slice and have exactly the raw length of its walk (proved by
   --  Aclida.UTF_16_Walk_Provenance.Lemma_Raw_Length), so Argument_Octets_Before stays inside Argument_Raw.
   function Argument_Raw (Index : Positive) return String
   is (Aclida.UTF_8.WTF_8.From_UTF_16 (Slice (Index)));

   function Argument_Length (Index : Positive) return Natural
   is (Argument_Raw (Index)'Length);

   function Argument_Text (Index : Positive) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_16_Walk.Text (Slice (Index)));

   function Argument_Scalar_Count (Index : Positive) return Natural
   is (Aclida.UTF_16_Walk.Scalar_Count (Slice (Index)));

   function Argument_Octets_Before (Index : Positive; Scalars : Natural) return Natural
   is (Aclida.UTF_16_Walk.Octets_Before (Slice (Index), Scalars));

   -----------------
   -- Environment --
   -----------------

   procedure Read_Environment (Name : String; Item : out Environment_Results.Result) is
   begin
      if not Aclida.OS_Ingress_Names.Is_Accepted_Name (Name) then
         Item := Environment_Results.Success (Aclida.OS_Ingress_Value.Of_Octets (Present => False, Raw => ""));
         return;
      end if;

      declare
         Units  : constant Wide_String := Aclida.UTF_8.WTF_8.To_UTF_16 (Name);
         Query  : aliased Wide_String (1 .. Units'Length + 1);
         Buffer : aliased Wide_String (1 .. VALUE_BUFFER_UNITS);
         Length : DWORD;
         Code   : DWORD;
      begin
         Query (1 .. Units'Length) := Units;
         Query (Query'Last) := Wide_Character'Val (0);
         Set_Last_Error (0);
         Length := Get_Environment_Variable (Query'Address, Buffer'Address, VALUE_BUFFER_UNITS);
         if Length = 0 then
            --  GetLastError is read at once, before any other call can change it.
            Code := Get_Last_Error;
            if Code = 0 then
               Item :=
                 Environment_Results.Success (Aclida.OS_Ingress_Value.Of_UTF_16 (Present => True, Units => ""));
            elsif Code = ERROR_ENVVAR_NOT_FOUND then
               Item :=
                 Environment_Results.Success (Aclida.OS_Ingress_Value.Of_Octets (Present => False, Raw => ""));
            else
               --  Any other code is an OS failure, handed to the caller with its native code.
               Item := Environment_Results.Failure (Code);
            end if;
         else
            Item :=
              Environment_Results.Success
                (Aclida.OS_Ingress_Value.Of_UTF_16 (Present => True, Units => Buffer (1 .. Natural (Length))));
         end if;
      end;
   end Read_Environment;

   --  The owner of the block of GetEnvironmentStringsW: FreeEnvironmentStringsW runs once, in Finalize.
   type Block_Owner is new Ada.Finalization.Limited_Controlled with record
      Block : System.Address := System.Null_Address;
   end record;

   overriding
   procedure Finalize (Owner : in out Block_Owner);

   procedure Finalize (Owner : in out Block_Owner) is
      Ignored : Interfaces.Integer_32;
   begin
      if Owner.Block /= System.Null_Address then
         Ignored := Free_Environment_Strings (Owner.Block);
         Owner.Block := System.Null_Address;
      end if;
   end Finalize;

   procedure Iterate_Environment (Visit : not null Environment_Visitor; Succeeded : out Boolean) is
      Owner : Block_Owner;
      Next  : System.Address;
   begin
      Owner.Block := Get_Environment_Strings;
      Succeeded := Owner.Block /= System.Null_Address;
      if not Succeeded then
         return;
      end if;

      Next := Owner.Block;
      loop
         declare
            Text : constant Wide_String := Copy_Of (Next);
         begin
            --  The block ends with an empty string.
            exit when Text'Length = 0;
            Next := System.Storage_Elements."+" (Next, System.Storage_Elements.Storage_Offset (2 * (Text'Length + 1)));

            --  The format of the entry (hidden entry, first separator) is Aclida.OS_Ingress_Entries.Cut.
            declare
               Parts : constant Aclida.OS_Ingress_Entries.Entry_Cut := Aclida.OS_Ingress_Entries.Cut (Text);
            begin
               if Parts.Visible then
                  Visit
                    (Aclida.UTF_8.WTF_8.From_UTF_16 (Text (Text'First .. Parts.Separator - 1)),
                     Aclida.OS_Ingress_Value.Of_UTF_16
                       (Present => True, Units => Text (Parts.Separator + 1 .. Text'Last)));
               end if;
            end;
         end;
      end loop;
   end Iterate_Environment;

end Aclida.OS_Ingress;
