--  Command Shortcuts Example - main
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Demonstrates end-to-end argv rewriting via the command-shortcut
--  framework (FUNC-SHELL-011).  The main enables shortcuts, seeds a
--  Static provider with two mappings, registers the provider, and then
--  invokes Bind_Shortcuts explicitly on the runtime argv so the effect
--  is directly observable on stdout.  The same Bind_Shortcuts call is
--  performed automatically inside Root.Run before lexing.
--
--  Example:
--    $ ./bin/command_shortcuts radd origin url
--    ...
--    Rewritten argv ( 4 ):
--      [ 1 ] remote
--      [ 2 ] add
--      [ 3 ] origin
--      [ 4 ] url
--    Expansion applied: 'radd' ->  2 tokens via provider myapp.static
--
--  Root.Run is never called: every invocation (including --help and
--  `shortcut list`) only prints this rewrite trace and exits 0.
--
--  @relation(FUNC-SHELL-011)   @relation(FUNC-SHELL-011-A)
--  @relation(FUNC-SHELL-011-B) @relation(FUNC-SHELL-011-C)
--  @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-G)

with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;

with String_Types; use String_Types;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation;
with Aclida.Containers.String_Vectors;

with Shortcut_App;

procedure Command_Shortcuts is

   package SC renames Aclida.CLI.Shortcuts;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Val renames Aclida.CLI.Validation;
   package Vec renames Aclida.Containers.String_Vectors;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("myapp"),
        Description => To_String_Type ("Demo: argv shortcut expansion via pluggable providers"));

   Reg_Result : SC.Result_Type := SC.Make_Success;
   Add_Result : SC.Result_Type := SC.Make_Success;

begin
   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   --  Opt in to shortcut expansion for this Root_Command.
   --  @relation(FUNC-SHELL-011-A)
   Root.Enable_Shortcuts (App);

   --  Seed the library-level Static provider with two shortcuts.
   --  @relation(FUNC-SHELL-011-D)
   declare
      Exp_Radd : SC.Token_Vector := SC.Empty_Tokens;
      Exp_St   : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Exp_Radd, To_String_Type ("remote"));
      SC.Append (Exp_Radd, To_String_Type ("add"));
      SC.Add (Shortcut_App.Provider, To_String_Type ("radd"), Exp_Radd, Add_Result);

      SC.Append (Exp_St, To_String_Type ("status"));
      SC.Add (Shortcut_App.Provider, To_String_Type ("st"), Exp_St, Add_Result);
   end;

   --  Register the provider on Root.  @relation(FUNC-SHELL-011-B)
   Root.Register_Shortcut_Provider (App, Shortcut_App.Provider_Ref, Reg_Result);
   if SC.Is_Failure (Reg_Result) then
      Put_Line ("Provider registration failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   --  Wire the built-in `shortcut add / remove / list` subcommand tree
   --  onto Root, backed by the same Static provider.  An application that
   --  calls Root.Run exposes `shortcut list` to enumerate every registered
   --  shortcut (this demo stops at Bind_Shortcuts).  @relation(FUNC-SHELL-011-F)
   Root.Register_Builtin_Shortcut_Command (App, Shortcut_App.Provider_Ref);

   Put_Line ("Shortcuts enabled: " & Boolean'Image (Root.Are_Shortcuts_Enabled (App)));
   Put_Line ("Provider name    : " & To_Latin_1 (SC.Shortcut_Provider'Class (Shortcut_App.Provider).Name));

   --  Directly demonstrate argv rewriting on the runtime command line.
   --  This is exactly what Root.Run performs before lexing.
   --  @relation(FUNC-SHELL-011-C) @relation(FUNC-SHELL-011-G)
   declare
      Arg_Count : constant Natural := Ada.Command_Line.Argument_Count;
      Cli       : Vec.Vector := Vec.Empty_Vector (Vec.Capacity_Range (Natural'Max (1, Arg_Count)));
      Errs      : Val.Aggregate_Result := Val.Create_Aggregate;
      Expanded  : Boolean := False;
      Orig      : String_Type := Empty_String;
      Prov      : String_Type := Empty_String;
   begin
      for I in 1 .. Arg_Count loop
         Vec.Append (Cli, To_String_Type (Ada.Command_Line.Argument (I)));
      end loop;

      Put_Line ("Original argv (" & Natural'Image (Arg_Count) & " ):");
      for I in 1 .. Arg_Count loop
         Put_Line ("  [" & Natural'Image (I) & " ] " & To_Latin_1 (Vec.Element (Cli, I)));
      end loop;

      declare
         Rewritten : constant Vec.Vector := Root.Bind_Shortcuts (App, Cli, Errs, Expanded, Orig, Prov);
         Total     : constant Natural := Natural (Vec.Length (Rewritten));
      begin
         Put_Line ("Rewritten argv (" & Natural'Image (Total) & " ):");
         for I in 1 .. Total loop
            Put_Line ("  [" & Natural'Image (I) & " ] " & To_Latin_1 (Vec.Element (Rewritten, I)));
         end loop;

         if Expanded then
            Put_Line
              ("Expansion applied: '"
               & To_Latin_1 (Orig)
               & "' -> "
               & Natural'Image (Total - Arg_Count + 1)
               & " tokens via provider "
               & To_Latin_1 (Prov));
         else
            Put_Line ("No expansion applied.");
         end if;

         if Val.Error_Count (Errs) > 0 then
            Put_Line ("Provider errors during walk:");
            Put_Line (To_Latin_1 (Val.Get_All_Errors (Errs)));
         end if;
      end;
   end;
end Command_Shortcuts;
