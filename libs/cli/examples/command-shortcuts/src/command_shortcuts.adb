--  Command Shortcuts Example - main
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Demonstrates end-to-end argv rewriting via the command-shortcut
--  framework (FUNC-SHELL-011).  The main enables shortcuts, seeds a
--  Static provider with two mappings (`radd` -> `remote add`, `st` ->
--  `status`), registers the provider, wires the built-in `shortcut`
--  subcommand tree and runs the application.
--
--  Before Run, it calls Bind_Shortcuts on the runtime argv itself and
--  prints the rewrite trace on standard error, so the expansion that Run
--  performs before lexing is directly observable; standard output carries
--  the application's own output only.
--
--  Example:
--    $ ./bin/command_shortcuts radd origin url
--    Added remote 'origin' -> url                 (stdout)
--    Original argv (3): radd origin url           (stderr trace)
--    Rewritten argv (4): remote add origin url
--    Expansion applied: 'radd' -> 2 tokens via provider myapp.static
--
--  @relation(FUNC-SHELL-011)   @relation(FUNC-SHELL-011-A)
--  @relation(FUNC-SHELL-011-B) @relation(FUNC-SHELL-011-C)
--  @relation(FUNC-SHELL-011-D) @relation(FUNC-SHELL-011-F)
--  @relation(FUNC-SHELL-011-G)

with Aclida.UTF_8.Substitution;
with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Text_IO; use Ada.Text_IO;

with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Validation;
with Aclida.Containers.String_Vectors;

with Shortcut_App;

procedure Command_Shortcuts is

   package Cmd renames Aclida.CLI.Command;
   package SC renames Aclida.CLI.Shortcuts;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Val renames Aclida.CLI.Validation;
   package Vec renames Aclida.Containers.String_Vectors;

   function Image (N : Natural) return String
   is (Ada.Strings.Fixed.Trim (Natural'Image (N), Ada.Strings.Left));

   --  The tokens of V separated by one space. The size is computed first, then the text is filled in
   --  place: a String accumulator cannot be reassigned, and a recursion per token grows the stack.
   function Joined (V : Vec.Vector) return String is
      Count : constant Natural := Natural (Vec.Length (V));
      Total : Natural := 0;
   begin
      if Count = 0 then
         return "";
      end if;

      for I in 1 .. Count loop
         declare
            Token : constant String := Vec.Element (V, I);
         begin
            Total := Total + Token'Length;
         end;
      end loop;
      Total := Total + (Count - 1);

      declare
         Text : String (1 .. Total);
         Pos  : Natural := 0;
      begin
         for I in 1 .. Count loop
            declare
               Token : constant String := Vec.Element (V, I);
            begin
               if I > 1 then
                  Pos := Pos + 1;
                  Text (Pos) := ' ';
               end if;
               Text (Pos + 1 .. Pos + Token'Length) := Token;
               Pos := Pos + Token'Length;
            end;
         end loop;
         return Text;
      end;
   end Joined;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command (Name => "myapp", Description => "Demo: argv shortcut expansion via pluggable providers");

   Remote_Cmd : Cmd.Command := Cmd.Make_Command ("remote", "Manage set of tracked repositories");
   Add_Cmd    : Cmd.Command := Cmd.Make_Direct_Command ("add", "Add a remote named <name> at <url>");
   Status_Cmd : Cmd.Command := Cmd.Make_Direct_Command ("status", "Show the working tree status");

   Remote_Id : Cmd.Command_Id;
   Add_Id    : Cmd.Command_Id;
   Status_Id : Cmd.Command_Id;

   Reg_Result  : SC.Result_Type := SC.Make_Success;
   Add_Result  : SC.Result_Type := SC.Make_Success;
   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, "0.1.0");
   Root.Add_Author (App, "Aclida Contributors");

   --  The commands the shortcuts expand to.
   Root.Add_Subcommand (App, Remote_Cmd, Remote_Id);
   Root.Add_Subcommand (App, Remote_Id, Add_Cmd, Add_Id, Shortcut_App.Handle_Remote_Add'Access);
   Root.Add_Argument (App, Add_Id, Shortcut_App.Remote_Name_Arg);
   Root.Add_Argument (App, Add_Id, Shortcut_App.Remote_URL_Arg);
   Root.Add_Subcommand (App, Status_Cmd, Status_Id, Shortcut_App.Handle_Status'Access);

   --  Opt in to shortcut expansion for this Root_Command.
   --  @relation(FUNC-SHELL-011-A)
   Root.Enable_Shortcuts (App);

   --  Seed the library-level Static provider with two shortcuts.
   --  @relation(FUNC-SHELL-011-D)
   declare
      Exp_Radd : SC.Token_Vector := SC.Empty_Tokens;
      Exp_St   : SC.Token_Vector := SC.Empty_Tokens;
   begin
      SC.Append (Exp_Radd, "remote");
      SC.Append (Exp_Radd, "add");
      SC.Add (Shortcut_App.Provider, "radd", Exp_Radd, Add_Result);
      if SC.Is_Failure (Add_Result) then
         Put_Line (Standard_Error, "Shortcut registration failed for 'radd'");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;

      SC.Append (Exp_St, "status");
      SC.Add (Shortcut_App.Provider, "st", Exp_St, Add_Result);
      if SC.Is_Failure (Add_Result) then
         Put_Line (Standard_Error, "Shortcut registration failed for 'st'");
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;
   end;

   --  Register the provider on Root.  @relation(FUNC-SHELL-011-B)
   declare
      Reg_Outcome : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Root.Register_Shortcut_Provider (App, Shortcut_App.Provider_Ref, Reg_Result, Reg_Outcome);
      if not Aclida.CLI.Callback_Outcome.Is_Ok (Reg_Outcome) then
         Put_Line
           (Standard_Error,
            "Provider registration raised: " & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Reg_Outcome));
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
         return;
      end if;
   end;
   if SC.Is_Failure (Reg_Result) then
      Put_Line (Standard_Error, "Provider registration failed");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;

   --  Wire the built-in `shortcut add / remove / list` subcommand tree
   --  onto Root, backed by the same Static provider (`myapp shortcut list`
   --  enumerates every registered shortcut).  @relation(FUNC-SHELL-011-F)
   Root.Register_Builtin_Shortcut_Command (App, Shortcut_App.Provider_Ref);

   --  Rewrite trace on standard error: exactly what Root.Run performs
   --  before lexing.  @relation(FUNC-SHELL-011-C) @relation(FUNC-SHELL-011-G)
   declare
      Arg_Count : constant Natural := Ada.Command_Line.Argument_Count;
      Cli       : Vec.Vector := Vec.Empty_Vector (Vec.Capacity_Range (Natural'Max (1, Arg_Count)));
      Errs      : Val.Aggregate_Result := Val.Create_Aggregate;
   begin
      for I in 1 .. Arg_Count loop
         Vec.Append (Cli, Aclida.UTF_8.Substitution.To_Well_Formed ((Ada.Command_Line.Argument (I))));
      end loop;

      declare
         Binding      : constant Root.Shortcut_Binding := Root.Bind_Shortcuts (App, Cli, Errs);
         Bind_Outcome : constant Aclida.CLI.Callback_Outcome.Outcome := Root.Outcome_Of (Binding);
         Rewritten    : constant Vec.Vector := Root.Arguments_Of (Binding);
         Total        : constant Natural := Natural (Vec.Length (Rewritten));
      begin
         if not Aclida.CLI.Callback_Outcome.Is_Ok (Bind_Outcome) then
            Put_Line
              (Standard_Error,
               "Shortcut expansion raised: " & Aclida.CLI.Callback_Outcome.Exception_Message_Of (Bind_Outcome));
            Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
            return;
         end if;
         Put_Line (Standard_Error, "Original argv (" & Image (Arg_Count) & "): " & Joined (Cli));
         Put_Line (Standard_Error, "Rewritten argv (" & Image (Total) & "): " & Joined (Rewritten));
         if Root.Expanded_Of (Binding) then
            Put_Line
              (Standard_Error,
               "Expansion applied: '"
               & Root.Original_Token_Of (Binding)
               & "' -> "
               & Image (Total - Arg_Count + 1)
               & " tokens via provider "
               & Root.Provider_Name_Of (Binding));
         else
            Put_Line (Standard_Error, "No expansion applied.");
         end if;

         if Val.Error_Count (Errs) > 0 then
            Put_Line (Standard_Error, "Provider errors during walk:");
            Put_Line (Standard_Error, Val.Get_All_Errors (Errs));
         end if;
      end;
   end;

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));
end Command_Shortcuts;
