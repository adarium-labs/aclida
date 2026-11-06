-------------------------------------------------------------------------------
--  Aclida.CLI.Shortcuts.Handle.Callbacks - Shortcut provider dispatch (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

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

end Aclida.CLI.Shortcuts.Handle.Callbacks;
