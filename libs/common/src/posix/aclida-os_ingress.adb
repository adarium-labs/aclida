-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  POSIX body of Aclida.OS_Ingress (selected by the project file on every POSIX host).
--  SPARK_Mode Off: this is the OS binding (ADR-0045 section 4.1), a few lines per call.
--
--  Environment_Value reads: one call to the GNAT run-time function __gnat_getenv,
--  which Ada.Environment_Variables.Value uses itself (GNAT adainclude a-envvar.adb,
--  lines 193-194 and the call at 203-206). It returns the pointer to the value (null
--  when the variable is absent), and its length, in the same call; the octets are then
--  copied with memcpy. A variable set to the empty string gives a non-null pointer and
--  length 0, so absent and present-empty stay apart. The presence, the length and the
--  pointer come from one call, so one lookup is one read. The copy of the octets follows
--  that call: a concurrent setenv or unsetenv by another thread during the read is outside
--  the model (getenv and setenv are not thread-safe in POSIX), an application
--  responsibility as for Ada.Environment_Variables. No synchronization is added here.
--
--  Argument_Raw uses Ada.Command_Line, which is immutable for the process.

with Ada.Command_Line;
with Ada.Environment_Variables;
with Aclida.OS_Ingress_Decoding;
with Interfaces.C;
with System;

package body Aclida.OS_Ingress
  with SPARK_Mode => Off
is

   use type System.Address;

   --  GNAT run-time: value pointer and length of an environment variable, one call
   --  (adainclude a-envvar.adb:193-194). Name is NUL-terminated.
   procedure Get_Env_Value_Ptr (Name, Length, Ptr : System.Address);
   pragma Import (C, Get_Env_Value_Ptr, "__gnat_getenv");

   --  C library copy of Length octets (memcpy, not strncpy: a value may hold any octet).
   procedure Copy_Octets (Target, Source : System.Address; Count : Interfaces.C.size_t);
   pragma Import (C, Copy_Octets, "memcpy");

   --  getenv cannot fail: the outcome is always a success.
   procedure Read_Environment (Name : String; Item : out Environment_Results.Result) is
      C_Name : String (1 .. Name'Length + 1);
      Length : aliased Integer;
      Ptr    : aliased System.Address;
   begin
      C_Name (1 .. Name'Length) := Name;
      C_Name (C_Name'Last) := ASCII.NUL;
      Get_Env_Value_Ptr (C_Name'Address, Length'Address, Ptr'Address);

      if Ptr = System.Null_Address then
         Item := Environment_Results.Success (Aclida.OS_Ingress_Value.Of_Octets (Present => False, Raw => ""));
      else
         declare
            Octets : aliased String (1 .. Length);
         begin
            if Length > 0 then
               Copy_Octets (Octets'Address, Ptr, Interfaces.C.size_t (Length));
            end if;
            Item := Environment_Results.Success (Aclida.OS_Ingress_Value.Of_Octets (Present => True, Raw => Octets));
         end;
      end if;
   end Read_Environment;

   --  One call of Ada.Environment_Variables.Iterate (GNAT splits each entry at its first
   --  separator). The values of a POSIX process are far shorter than the substitution bound
   --  (boundary B-OS-4), which is the premise of Of_Octets; an entry without a name is skipped.
   procedure Iterate_Environment (Visit : not null Environment_Visitor; Succeeded : out Boolean) is
      procedure Each (Name, Value : String) is
      begin
         if Name'Length > 0 then
            Visit (Name, Aclida.OS_Ingress_Value.Of_Octets (Present => True, Raw => Value));
         end if;
      end Each;
   begin
      Ada.Environment_Variables.Iterate (Each'Access);
      Succeeded := True;
   end Iterate_Environment;

   function Argument_Count return Natural is
   begin
      return Ada.Command_Line.Argument_Count;
   end Argument_Count;

   function Argument_Raw (Index : Positive) return String is
   begin
      return Ada.Command_Line.Argument (Index);
   end Argument_Raw;

   function Argument_Length (Index : Positive) return Natural is
   begin
      return Argument_Raw (Index)'Length;
   end Argument_Length;

   function Argument_Text (Index : Positive) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.UTF_8.Substitution.To_Well_Formed (Argument_Raw (Index));
   end Argument_Text;

   function Argument_Scalar_Count (Index : Positive) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Scalar_Count (Argument_Raw (Index));
   end Argument_Scalar_Count;

   function Argument_Octets_Before (Index : Positive; Scalars : Natural) return Natural is
   begin
      return Aclida.OS_Ingress_Decoding.Octets_Before (Argument_Raw (Index), Scalars);
   end Argument_Octets_Before;

end Aclida.OS_Ingress;
