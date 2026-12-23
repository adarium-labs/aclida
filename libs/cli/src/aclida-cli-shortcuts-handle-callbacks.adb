-------------------------------------------------------------------------------
--  Aclida.CLI.Shortcuts.Handle.Callbacks - Shortcut provider dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Exceptions;

with Aclida.CLI.Text_Seam;
with Aclida.UTF_8.Substitution;

package body Aclida.CLI.Shortcuts.Handle.Callbacks
  with SPARK_Mode => Off
is

   --  The empty text, the value of every output on a call that did not raise.
   Empty_Text : constant Callback_Text := (Stored => Aclida.UTF_8_Storage.To_Stored (""));

   --  The text of an exception name or message. Octets that are not UTF-8 are
   --  repaired by Message_Text (within the conversion limit); nothing raises.
   function Text_Of (Octets : String) return Callback_Text
   is (Stored =>
         Aclida.UTF_8_Storage.To_Stored
           (Aclida.CLI.Text_Seam.Message_Text (Octets, Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH)));

   function Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Stored));

   procedure Try_Lookup
     (Item              : Handle;
      Token             : String_Types.String_Type;
      Result            : out Aclida.CLI.Shortcuts.Lookup_Result;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text) is
   begin
      Raised := False;
      Exception_Name := Empty_Text;
      Exception_Message := Empty_Text;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result := Target (Item).all.Lookup (Token);
   exception
      when Error : others =>
         Result := Aclida.CLI.Shortcuts.Make_Absent;
         Raised := True;
         Exception_Name := Text_Of (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := Text_Of (Ada.Exceptions.Exception_Message (Error));
   end Try_Lookup;

   procedure Try_Name
     (Item              : Handle;
      Result            : out Callback_Text;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text) is
   begin
      Raised := False;
      Exception_Name := Empty_Text;
      Exception_Message := Empty_Text;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result :=
        (Stored =>
           Aclida.UTF_8_Storage.To_Stored (Aclida.CLI.Text_Seam.Message_Text_Of (Target (Item).all.Name)));
   exception
      when Error : others =>
         Result := Empty_Text;
         Raised := True;
         Exception_Name := Text_Of (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := Text_Of (Ada.Exceptions.Exception_Message (Error));
   end Try_Name;

   procedure Try_List
     (Item              : Handle;
      Result            : out Aclida.CLI.Shortcuts.Entries;
      Raised            : out Boolean;
      Exception_Name    : out Callback_Text;
      Exception_Message : out Callback_Text) is
   begin
      Raised := False;
      Exception_Name := Empty_Text;
      Exception_Message := Empty_Text;
      --  Boundary B-CB-1: the provider is user code. An exception it propagates
      --  is caught and reported as Raised (ADR-0042, layer 7).
      Result := Target (Item).all.List;
   exception
      when Error : others =>
         Result := Aclida.CLI.Shortcuts.Empty_Entries;
         Raised := True;
         Exception_Name := Text_Of (Ada.Exceptions.Exception_Name (Error));
         Exception_Message := Text_Of (Ada.Exceptions.Exception_Message (Error));
   end Try_List;

end Aclida.CLI.Shortcuts.Handle.Callbacks;
