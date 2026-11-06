-------------------------------------------------------------------------------
--  Aclida.CLI.Shortcuts.Handle.Callbacks - Shortcut provider dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

package body Aclida.CLI.Shortcuts.Handle.Callbacks
  with SPARK_Mode => Off
is

   procedure Dispatch_Lookup
     (Item : Handle; Token : String_Types.String_Type; Result : out Aclida.CLI.Shortcuts.Lookup_Result) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Lookup (Token);
   end Dispatch_Lookup;

   procedure Dispatch_Name (Item : Handle; Result : out String_Types.String_Type) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.Name;
   end Dispatch_Name;

   procedure Dispatch_List (Item : Handle; Result : out Aclida.CLI.Shortcuts.Entries) is
   begin
      --  Boundary B-CB-1: the provider is user code. Its exceptions propagate.
      Result := Target (Item).all.List;
   end Dispatch_List;

   procedure Try_Lookup
     (Item              : Handle;
      Token             : String_Types.String_Type;
      Result            : out Aclida.CLI.Shortcuts.Lookup_Result;
      Raised            : out Boolean;
      Exception_Name    : out String_Types.String_Type;
      Exception_Message : out String_Types.String_Type) is
   begin
      Raised := False;
      Exception_Name := String_Types.Empty_String;
      Exception_Message := String_Types.Empty_String;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result := Target (Item).all.Lookup (Token);
   exception
      when Error : others =>
         Result := Aclida.CLI.Shortcuts.Make_Absent;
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

end Aclida.CLI.Shortcuts.Handle.Callbacks;
