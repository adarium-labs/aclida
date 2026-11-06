-------------------------------------------------------------------------------
--  Aclida.CLI.Value_Providers.Handle.Callbacks - Value provider dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

package body Aclida.CLI.Value_Providers.Handle.Callbacks
  with SPARK_Mode => Off
is

   procedure Dispatch_Lookup
     (Item      : Handle;
      Long_Name : String_Types.String_Type;
      Path      : Aclida.CLI.Value_Providers.Command_Path;
      Result    : out Aclida.CLI.Value_Providers.Lookup_Result) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Lookup (Long_Name, Path);
   end Dispatch_Lookup;

   procedure Dispatch_Name (Item : Handle; Result : out String_Types.String_Type) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Name;
   end Dispatch_Name;

   procedure Try_Lookup
     (Item              : Handle;
      Long_Name         : String_Types.String_Type;
      Path              : Aclida.CLI.Value_Providers.Command_Path;
      Result            : out Aclida.CLI.Value_Providers.Lookup_Result;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Raised := False;
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result := Target (Item).all.Lookup (Long_Name, Path);
   exception
      when Error : others =>
         Result := Aclida.CLI.Value_Providers.Make_Absent;
         Raised := True;
         Exception_Name := String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error));
   end Try_Lookup;

   procedure Try_Name
     (Item              : Handle;
      Result            : out String_Types.String_Type;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Raised := False;
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result := Target (Item).all.Name;
   exception
      when Error : others =>
         Result := String_Types.Empty_String;
         Raised := True;
         Exception_Name := String_Types.To_String_Type (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := String_Types.To_String_Type (Ada.Exceptions.Exception_Message (Error));
   end Try_Name;

end Aclida.CLI.Value_Providers.Handle.Callbacks;
