-------------------------------------------------------------------------------
--  Aclida_Argv_Ingress_Tests - argv ingress keeps the native octets (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.Value_State;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Commands.Root_Command.Internal;
with Aclida.UTF_8.Substitution;
with String_Types;     use String_Types;

with Aclida_Occurrence_Test_Support;

with Aclida_Test_Terminal;

package body Aclida_Argv_Ingress_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Term renames Aclida_Test_Terminal;
   package SC renames Aclida.CLI.Shortcuts;
   package Opt renames Aclida.CLI.Command.Options;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Native renames Aclida.CLI.Native_Vectors;
   package Hks renames Aclida.CLI.Hooks;
   use type Aclida.CLI.Value_State.Value_State;

   type Count_Value is range 0 .. 65_535;
   package Counts is new Aclida.CLI.Types.Constrained.Integers (T => Count_Value);
   package Text_Args is new Aclida.CLI.Types.Constrained.Strings;
   type Ratio_Value is digits 15 range -1.0E6 .. 1.0E6;
   package Ratio is new Aclida.CLI.Types.Constrained.Floats (T => Ratio_Value);

   type Season is (Summer, Winter);
   package Season_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Season);

   use type Root.Exit_Code;

   type Form is (Attached, Short_Attached, After_Delimiter, Next_Token, Positional);

   Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);

   --  A string option, or a positional argument, and the explicit-argv run that binds Octets to it.
   --  Expected is the text the substitution of Octets must give; the raw value is Octets.
   procedure Check (Octets : String; How : Form; Expected : String; Label : String) is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        (if How in Positional | After_Delimiter
         then Occ.String_Args.Create_Argument (Name => "name")
         elsif How = Short_Attached
         then Occ.String_Args.Create_Option (Short_Name => 'o')
         else Occ.String_Args.Create_Option (Long_Name => "name"));
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      if How in Positional | After_Delimiter then
         Root.Add_Argument (App, Handle);
      else
         Root.Add_Option (App, Handle);
      end if;
      case How is
         when Attached        =>
            Native.Append (Argv, "--name=" & Octets);

         when Next_Token      =>
            Native.Append (Argv, "--name");
            Native.Append (Argv, Octets);

         when Short_Attached  =>
            Native.Append (Argv, "-o" & Octets);

         when After_Delimiter =>
            Native.Append (Argv, "--");
            Native.Append (Argv, Octets);

         when Positional      =>
            Native.Append (Argv, Octets);
      end case;
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Success,
         Label & ": the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Occ.String_Args.Get_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Octets),
         Label & ": the text must be the substitution of the received octets");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = Octets, Label & ": the raw value must be the received octets");
      Assert (Occ.String_Args.Get_Raw_Value (Handle)'First = 1, Label & ": the raw value must have lower bound 1");
      --  The relation the ingress hook requires of every binding form: the raw value produces the text.
      Assert
        (Aclida.UTF_8.Substitution.To_Well_Formed (Occ.String_Args.Get_Raw_Value (Handle))
         = Occ.String_Args.Get_Value (Handle),
         Label & ": the raw value must produce the text");
      Assert (Occ.String_Args.Get_Value (Handle) = Expected, Label & ": exact U+FFFD text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = Octets, Label & ": exact raw octets");
   end Check;

   C3_28     : constant String := Character'Val (16#C3#) & "(";
   E0_80_80  : constant String := Character'Val (16#E0#) & Character'Val (16#80#) & Character'Val (16#80#);
   F4_90     : constant String :=
     Character'Val (16#F4#) & Character'Val (16#90#) & Character'Val (16#80#) & Character'Val (16#80#);
   ED_A0_80  : constant String := Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#);
   E2_82     : constant String := Character'Val (16#E2#) & Character'Val (16#82#);
   E_ACUTE   : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
   Cafe_Name : constant String := "caf" & E_ACUTE;

   --  The octets an argv option is given, and whether the handler read them back through the option
   --  result of the command line (ADR-0045 section 4, the level-aware accessor of the context)
   Option_Octets      : constant String := Character'Val (16#C3#) & Character'Val (16#28#);
   Option_Raw_Matches : Boolean := False;

   procedure Read_Option_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      Result : constant Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.Get_Local_Option (Context, "name");
   begin
      if Aclida.CLI.Context.Has_Bound_Value (Result) then
         Option_Raw_Matches := Aclida.CLI.Context.Get_Raw_Value (Result) = Option_Octets;
      end if;
   end Read_Option_Handler;

   procedure Test_Option_Result_Keeps_Octets_From_Argv (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.65
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Handle   : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Option_Raw_Matches := False;
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Read_Option_Handler'Access);
      Native.Append (Argv, "--name=" & Option_Octets);
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Success,
         "the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert (Option_Raw_Matches, "the option result of the command line keeps the octets C3 28 received from argv");
   end Test_Option_Result_Keeps_Octets_From_Argv;

   --  A non-ASCII long name (ADR-0045, lot U5b): the declared name reads back
   --  exactly, and the run records the option under that exact spelling.
   Cafe_Value_Matches : Boolean := False;

   procedure Read_Cafe_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      Result : constant Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.Get_Local_Option (Context, Cafe_Name);
   begin
      Cafe_Value_Matches :=
        Aclida.CLI.Context.Has_Bound_Value (Result) and then Aclida.CLI.Context.Get_Value (Result) = "x";
   end Read_Cafe_Handler;

   procedure Test_Non_ASCII_Long_Name_Recorded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: end-to-end check of the non-ASCII spelling through the root command; no LLR names it
      pragma Unreferenced (T);
      Cafe     : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => Cafe_Name);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Cafe_Value_Matches := False;
      Assert (Args.Get_Long_Name (Cafe) = Cafe_Name, "the declared long name must read back exactly");
      Assert (Args.Get_Display_Name (Cafe) = "--" & Cafe_Name, "the display name must be the dashed name");
      Root.Add_Option (App, Cafe);
      Root.Set_Handler (App, Read_Cafe_Handler'Access);
      Native.Append (Argv, "--" & Cafe_Name);
      Native.Append (Argv, "x");
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Success,
         "the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert (Cafe_Value_Matches, "the option must be recorded under the non-ASCII spelling with the value x");
   end Test_Non_ASCII_Long_Name_Recorded;

   --  A flag has no received octets: its raw value is the UTF-8 of its text, "true" (ADR-0045 section 4).
   Flag_Raw_Is_True : Boolean := False;

   procedure Read_Flag_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
      Result : constant Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.Get_Local_Option (Context, "verbose");
   begin
      if Aclida.CLI.Context.Has_Bound_Value (Result) then
         Flag_Raw_Is_True := Aclida.CLI.Context.Get_Raw_Value (Result) = "true";
      end if;
   end Read_Flag_Handler;

   procedure Test_Flag_Raw_Value_Is_True (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.66
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Flag     : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Flag_Raw_Is_True := False;
      Root.Add_Flag (App, Flag);
      Root.Set_Handler (App, Read_Flag_Handler'Access);
      Native.Append (Argv, "--verbose");
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, "the run must succeed, got" & Code'Image);
      Assert (Flag_Raw_Is_True, "the raw value of a flag is the text true");
   end Test_Flag_Raw_Value_Is_True;

   procedure Test_C3_28 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (C3_28, Attached, Replacement & "(", "C3 28 attached");
   end Test_C3_28;

   procedure Test_E0_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (E0_80_80, Attached, Replacement & Replacement & Replacement, "E0 80 80 attached");
   end Test_E0_80_80;

   procedure Test_F4_90_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (F4_90, Attached, Replacement & Replacement & Replacement & Replacement, "F4 90 80 80 attached");
   end Test_F4_90_80_80;

   procedure Test_ED_A0_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (ED_A0_80, Attached, Replacement & Replacement & Replacement, "ED A0 80 attached");
   end Test_ED_A0_80;

   procedure Test_E2_82 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (E2_82, Attached, Replacement, "E2 82 attached");
   end Test_E2_82;

   procedure Test_Separate_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (C3_28, Next_Token, Replacement & "(", "C3 28 as a separate token");
   end Test_Separate_Token;

   procedure Test_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (C3_28, Positional, Replacement & "(", "C3 28 positional");
   end Test_Positional;

   procedure Test_Well_Formed_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
      Cafe : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   begin
      Check (Cafe, Attached, Cafe, "well-formed attached");
      Check (Cafe, Positional, Cafe, "well-formed positional");
   end Test_Well_Formed_Non_ASCII;

   procedure Test_Short_Attached (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (C3_28, Short_Attached, Replacement & "(", "-oC3 28 (short option, attached value)");
      Check (E2_82, Short_Attached, Replacement, "-oE2 82 (short option, attached value)");
   end Test_Short_Attached;

   procedure Test_After_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.57
      pragma Unreferenced (T);
   begin
      Check (C3_28, After_Delimiter, Replacement & "(", "C3 28 after --");
      Check (ED_A0_80, After_Delimiter, Replacement & Replacement & Replacement, "ED A0 80 after --");
   end Test_After_Delimiter;

   --  Each occurrence of a repeated option keeps its own raw value, in order.
   procedure Test_Repeated_Occurrences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option (Long_Name => "name", Arity_In => Args.One_Plus, Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
      Third    : constant String := "plain";
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--name=" & C3_28);
      Native.Append (Argv, "--name");
      Native.Append (Argv, E2_82);
      Native.Append (Argv, "--name=" & Third);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 3, "three occurrences");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = C3_28, "first raw value");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = E2_82, "second raw value");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = Third, "third raw value");
      Assert (Occ.String_Args.Get_Value_At (Handle, 1) = Replacement & "(", "first exact text");
      Assert (Occ.String_Args.Get_Value_At (Handle, 2) = Replacement, "second exact text");
      Assert (Occ.String_Args.Get_Value_At (Handle, 3) = Third, "third text");
   end Test_Repeated_Occurrences;

   --  A passed-through argument of a shortcut expansion keeps the octets it was received with: the
   --  expansion token `--name`, then the received element `C3 28`, gives the raw value `C3 28`.
   procedure Test_Shortcut_Passthrough_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle    : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Provider  : aliased SC.Static_Shortcut_Provider := SC.Make (To_String_Type ("ingress.static"));
      Expansion : SC.Token_Vector := SC.Empty_Tokens;
      Result    : SC.Result_Type := SC.Make_Success;
      Outcome   : CO.Outcome;
      Argv      : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      SC.Append (Expansion, To_String_Type ("--name"));
      SC.Add (Provider, To_String_Type ("go"), Expansion, Result);
      Assert (SC.Is_Success (Result), "the shortcut is added");
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Provider'Unchecked_Access, Result, Outcome);
      Assert (SC.Is_Success (Result) and then CO.Is_Ok (Outcome), "the provider registers");
      Native.Append (Argv, "go");
      Native.Append (Argv, C3_28);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "the raw value is the octets received");
   end Test_Shortcut_Passthrough_Keeps_Octets;

   --  A literal token of a shortcut expansion has no received octets: its raw value is the UTF-8 of its text.
   procedure Test_Shortcut_Literal_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle    : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Provider  : aliased SC.Static_Shortcut_Provider := SC.Make (To_String_Type ("ingress.literal"));
      Expansion : SC.Token_Vector := SC.Empty_Tokens;
      Result    : SC.Result_Type := SC.Make_Success;
      Outcome   : CO.Outcome;
      Argv      : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      SC.Append (Expansion, To_String_Type ("--name=" & E_ACUTE));
      SC.Add (Provider, To_String_Type ("lit"), Expansion, Result);
      Assert (SC.Is_Success (Result), "the shortcut is added");
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Provider'Unchecked_Access, Result, Outcome);
      Assert (SC.Is_Success (Result) and then CO.Is_Ok (Outcome), "the provider registers");
      Native.Append (Argv, "lit");
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = E_ACUTE, "exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = E_ACUTE, "the raw value is the UTF-8 of the literal's text");
   end Test_Shortcut_Literal_Is_Text;

   --  The option result the handler read back from the execution context (Get_Local_Option, name "name") in
   --  the text bridge runs: the context side of the check, not the handle side.
   Bridge_Result : Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.No_Option;

   procedure Bridge_Read_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Bridge_Result := Aclida.CLI.Context.Get_Local_Option (Context, "name");
   end Bridge_Read_Handler;

   --  A shortcut expansion inserts an argv element: the value after it (C3 28) is shifted to the next element.
   --  The execution context holds the same exact text and raw octets as the handle.
   procedure Test_Shortcut_Shift_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle    : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Provider  : aliased SC.Static_Shortcut_Provider := SC.Make (To_String_Type ("ingress.shift"));
      Expansion : SC.Token_Vector := SC.Empty_Tokens;
      Result    : SC.Result_Type := SC.Make_Success;
      Outcome   : CO.Outcome;
      Argv      : Native.Vector;
   begin
      Bridge_Result := Aclida.CLI.Context.No_Option;
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Bridge_Read_Handler'Access);
      SC.Append (Expansion, To_String_Type ("--name"));
      SC.Add (Provider, To_String_Type ("go"), Expansion, Result);
      Assert (SC.Is_Success (Result), "the shortcut is added");
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Provider'Unchecked_Access, Result, Outcome);
      Assert (SC.Is_Success (Result) and then CO.Is_Ok (Outcome), "the provider registers");
      Native.Append (Argv, "go");
      Native.Append (Argv, C3_28);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "the handle: exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "the handle: raw octets");
      Assert (Aclida.CLI.Context.Has_Bound_Value (Bridge_Result), "the context holds a bound value");
      Assert (Aclida.CLI.Context.Get_Value (Bridge_Result) = Replacement & "(", "the context: exact text");
      Assert (Aclida.CLI.Context.Get_Raw_Value (Bridge_Result) = C3_28, "the context: raw octets");
   end Test_Shortcut_Shift_Context;

   --  A non-ASCII prefix before the value (the option name) does not hide the octets received.
   procedure Test_Non_ASCII_Prefix (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "n" & E_ACUTE & "me");
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--n" & E_ACUTE & "me=" & C3_28);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "the raw value is the octets after the prefix");
   end Test_Non_ASCII_Prefix;

   --  The raw value of a delimited field is the octets of its own range in the element, not the text
   --  of the field: the first field keeps C3 28, the last one is exact.
   procedure Test_Delimited_Field_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "list", Arity_In => Args.One_Plus, Delimiters => ",", Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--list=" & C3_28 & ",b");
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 2, "two fields");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = C3_28, "the first field keeps C3 28");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "b", "the last field is exact");
   end Test_Delimited_Field_Keeps_Octets;

   --  Every field of a split value, empty fields included, keeps its own octets: U+FFFD at the left edge,
   --  an empty field, U+FFFD at the right edge, and a well-formed non-ASCII field.
   procedure Test_Delimited_Each_Field (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "list", Arity_In => Args.One_Plus, Delimiters => ",", Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--list=" & C3_28 & ",b,,x" & E2_82 & "," & E_ACUTE);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 5, "five fields");
      Assert (Occ.String_Args.Get_Value_At (Handle, 1) = Replacement & "(", "field 1 text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = C3_28, "field 1 raw: C3 28");
      Assert (Occ.String_Args.Get_Value_At (Handle, 2) = "b", "field 2 text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "b", "field 2 raw");
      Assert (Occ.String_Args.Get_Value_At (Handle, 3) = "", "field 3 (empty) text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = "", "field 3 (empty) raw is empty");
      Assert (Occ.String_Args.Get_Value_At (Handle, 4) = "x" & Replacement, "field 4 text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 4) = "x" & E2_82, "field 4 raw: x then E2 82");
      Assert (Occ.String_Args.Get_Value_At (Handle, 5) = E_ACUTE, "field 5 text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 5) = E_ACUTE, "field 5 raw");
   end Test_Delimited_Each_Field;

   --  U+FFFD at the right edge of the last field: its raw value is the octets received, E2 82.
   procedure Test_Delimited_Last_Field_Edge (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => "list", Arity_In => Args.One_Plus, Delimiters => ",", Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--list=b," & E2_82);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 2, "two fields");
      Assert (Occ.String_Args.Get_Value_At (Handle, 2) = Replacement, "field 2 text");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = E2_82, "field 2 raw: E2 82");
   end Test_Delimited_Last_Field_Edge;

   --  A typed value bound from argv keeps the spelling it was received with (001) as its raw value.
   procedure Test_Typed_Spelling_From_Argv (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access := Counts.Create_Option (Long_Name => "count");
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--count=001");
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Counts.Value_Count (Handle) = 1, "one value");
      Assert (Counts.Get_Raw_Value (Handle) = "001", "the raw value keeps the spelling 001");
   end Test_Typed_Spelling_From_Argv;

   --  A multi-octet delimiter (U+00E9, C3 A9) splits by code point: the spans of the fields are scalar
   --  positions, so the octets of each field are the ones its own range spans, edge fields included.
   procedure Test_Multibyte_Delimiter_Keeps_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => "list",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.Delimiters (E_ACUTE),
           Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--list=" & C3_28 & E_ACUTE & "b");
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 2, "two fields");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = C3_28, "field 1 raw: C3 28");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "b", "field 2 raw");
   end Test_Multibyte_Delimiter_Keeps_Octets;

   --  Edge fields around a multi-octet delimiter are empty: their raw values are empty.
   procedure Test_Multibyte_Delimiter_Edge_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => "list",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.Delimiters (E_ACUTE),
           Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--list=" & E_ACUTE & "b" & E_ACUTE);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 3, "three fields");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = "", "initial empty field raw is empty");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "b", "middle field raw");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = "", "final empty field raw is empty");
   end Test_Multibyte_Delimiter_Edge_Empty;

   --  The option entries the context recorded for "list" (Get_Option_Chain), read by the handler.
   Bridge_Chain : Opt.Value_Vector (Opt.Max_Stored_Values);

   procedure Bridge_Chain_Handler (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      Bridge_Chain := Aclida.CLI.Context.Get_Option_Chain (Context, "list");
   end Bridge_Chain_Handler;

   --  The same argv as Test_Multibyte_Delimiter_Edge_Empty, read back from the context: three fields, the edge
   --  ones empty, each with its exact text. The context's public chain (Get_Option_Chain) exposes the texts only;
   --  the raw octets of these fields are checked on the handle by Test_Multibyte_Delimiter_Edge_Empty.
   procedure Test_Multibyte_Delimiter_Edge_Empty_Context (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.59
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => "list",
           Arity_In    => Args.One_Plus,
           Delimiters  => Args.Delimiters (E_ACUTE),
           Occurrences => Args.Repeatable);
      Argv     : Native.Vector;
   begin
      Bridge_Chain := Opt.Value_Vectors.Empty_Vector (Opt.Max_Stored_Values);
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Bridge_Chain_Handler'Access);
      Native.Append (Argv, "--list=" & E_ACUTE & "b" & E_ACUTE);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Natural (Opt.Value_Vectors.Length (Bridge_Chain)) = 3, "the context records three fields");
      Assert
        (Opt.Option_Values.Text (Opt.Value_Vectors.Element (Bridge_Chain, 1)) = "",
         "context field 1: exact empty text");
      Assert
        (Opt.Option_Values.Text (Opt.Value_Vectors.Element (Bridge_Chain, 2)) = "b", "context field 2: exact text");
      Assert
        (Opt.Option_Values.Text (Opt.Value_Vectors.Element (Bridge_Chain, 3)) = "",
         "context field 3: exact empty text");
   end Test_Multibyte_Delimiter_Edge_Empty_Context;

   --  The explicit overload without sinks takes native octets as the one with sinks does:
   --  the text is the substitution, the raw value the octets received.
   procedure Test_Plain_Overload_Keeps_Raw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Occ.New_App;
      Handle : constant Args.Argument_Access := Occ.String_Args.Create_Argument (Name => "name");
      Argv   : Native.Vector;
   begin
      Root.Add_Argument (App, Handle);
      Native.Append (Argv, C3_28);
      Assert (Root.Run (App, Argv) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = C3_28, "exact raw octets");
   end Test_Plain_Overload_Keeps_Raw;

   --  The explicit path rejects an oversized argument as the process path does: the real
   --  rejection, end to end through Run, with a limit of 9 octets (A-U2-5).
   procedure Test_Oversized_Rejected_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Message  : constant String := "argument value exceeds the length limit" & ASCII.LF;
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Handle   : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--name=ab");
      Native.Append (Argv, "--name=abc");
      --  The second element has 10 octets, the first has 9.
      Code := Root.Internal.Run_With_Limit (App, Argv, 9, Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Usage_Error, "an oversized argument is a usage error");
      Assert (To_UTF_8 (Term.Captured (Err_Sink)) = Message, "the U0 message, exactly, on the stderr");
      Assert (To_UTF_8 (Term.Captured (Out_Sink)) = "", "nothing on the stdout");
      Assert (Occ.String_Args.Value_Count (Handle) = 0, "the run is rejected before parsing: no value is bound");
   end Test_Oversized_Rejected_Explicit;

   --  An argument of exactly the limit is accepted.
   procedure Test_At_Limit_Accepted_Explicit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Handle   : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
   begin
      Root.Add_Option (App, Handle);
      Native.Append (Argv, "--name=ab");
      Assert (Root.Internal.Run_With_Limit (App, Argv, 9, Out_Sink, Err_Sink) = Root.Exit_Success, "9 against 9 runs");
      Assert (To_UTF_8 (Term.Captured (Err_Sink)) = "", "nothing on the stderr");
      Assert (Occ.String_Args.Get_Value (Handle) = "ab", "the value is bound");
   end Test_At_Limit_Accepted_Explicit;

   --  A positional bound from argv element Element, with an undeclared "=" at the first cluster position
   --  (the lexer consumes "-=" and emits one value token for the rest): the raw value is Expected_Raw.
   procedure Check_Short_Equals_Prefix (Element : String; Expected_Raw : String; Label : String) is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Pos_Arg  : constant Args.Argument_Access := Occ.String_Args.Create_Argument (Name => "name");
      Flag     : constant Args.Argument_Access := Occ.String_Args.Create_Option (Short_Name => 'x');
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
      Code     : Root.Exit_Code;
   begin
      Root.Add_Argument (App, Pos_Arg);
      Root.Add_Option (App, Flag);
      Native.Append (Argv, Element);
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Success,
         Label & ": the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Occ.String_Args.Get_Raw_Value (Pos_Arg) = Expected_Raw, Label & ": the raw value must be the value's octets");
      Assert
        (Occ.String_Args.Get_Value (Pos_Arg) = Aclida.UTF_8.Substitution.To_Well_Formed (Expected_Raw),
         Label & ": the text must be the substitution of the value's octets");
   end Check_Short_Equals_Prefix;

   --  argv "-=" followed by the octet 80: the lexer emits one value token for the octet 80 alone; its raw value
   --  is that octet, not the whole element.
   procedure Test_Short_Equals_Prefix_Locates_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
   begin
      Check_Short_Equals_Prefix ("-=" & Character'Val (16#80#), [1 => Character'Val (16#80#)], "-= then 80");
   end Test_Short_Equals_Prefix_Locates_Value;

   --  argv "-=" followed by "a" and the octet 80: the value token spans two scalars; its raw value is "a" & 80.
   procedure Test_Short_Equals_Prefix_Multi_Scalar_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.67
      pragma Unreferenced (T);
   begin
      Check_Short_Equals_Prefix ("-=a" & Character'Val (16#80#), "a" & Character'Val (16#80#), "-= then a 80");
   end Test_Short_Equals_Prefix_Multi_Scalar_Value;

   --  The text bridge (Lexed_Text in root_command): one run with the given argv elements; the
   --  value handed down, read back as text and as raw octets, must be exactly the expected ones,
   --  both in the handle and in the execution context.
   procedure Check_Text_Bridge
     (Short_Form : Boolean; First_Item : String; Second_Item : String; Expected : String; Raw : String; Label : String)
   is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        (if Short_Form
         then Occ.String_Args.Create_Option (Short_Name => 'o', Long_Name => "name")
         else Occ.String_Args.Create_Option (Long_Name => "name"));
      Argv     : Native.Vector;
   begin
      Bridge_Result := Aclida.CLI.Context.No_Option;
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Bridge_Read_Handler'Access);
      Native.Append (Argv, First_Item);
      if Second_Item'Length > 0 then
         Native.Append (Argv, Second_Item);
      end if;
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, Label & ": the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Expected, Label & ": the exact text");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = Raw, Label & ": the raw octets");
      --  The same value, read back from the execution context by the handler
      Assert (Aclida.CLI.Context.Has_Bound_Value (Bridge_Result), Label & ": the context holds a bound value");
      Assert (Aclida.CLI.Context.Get_Value (Bridge_Result) = Expected, Label & ": the exact text in the context");
      Assert (Aclida.CLI.Context.Get_Raw_Value (Bridge_Result) = Raw, Label & ": the raw octets in the context");
   end Check_Text_Bridge;

   --  An implicit value (declared UTF-8 text, FUNC-PARSE-029) of a bare "--name" occurrence: the text of the
   --  handle and of the execution context is exactly the declared text.
   procedure Check_Implicit_Bridge (Handle : Args.Argument_Access; Expected : Aclida.UTF_8.UTF_8_String; Label : String)
   is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
   begin
      Bridge_Result := Aclida.CLI.Context.No_Option;
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Bridge_Read_Handler'Access);
      Native.Append (Argv, "--name");
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, Label & ": the run must succeed");
      Assert (Args.Get_Implicit_Value (Handle, 1) = Expected, Label & ": the implicit text on the handle");
      Assert (Aclida.CLI.Context.Has_Bound_Value (Bridge_Result), Label & ": the context holds a bound value");
      Assert
        (Aclida.CLI.Context.Get_Value (Bridge_Result) = Expected, Label & ": the exact implicit text in the context");
   end Check_Implicit_Bridge;

   --  Test_Implicit_Bridge_Integer verifies the clause "bind the implicit values on a bare optional-value
   --  occurrence" of llr_8_parse.46, for an integer implicit value; the value source, the arity, the next
   --  word and the blocking of the lower sources are not asserted here.
   procedure Test_Implicit_Bridge_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
   begin
      Check_Implicit_Bridge
        (Counts.Create_Optional_Value_Option (Long_Name => "name", Implicit_Value => 42), "42", "integer 42");
   end Test_Implicit_Bridge_Integer;

   --  Test_Implicit_Bridge_Float verifies the clause "bind the implicit values on a bare optional-value
   --  occurrence" of llr_8_parse.46, for a float implicit value; the value source, the arity, the next
   --  word and the blocking of the lower sources are not asserted here.
   procedure Test_Implicit_Bridge_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
   begin
      Check_Implicit_Bridge
        (Ratio.Create_Optional_Value_Option (Long_Name => "name", Implicit_Value => 2.5), "2.5", "float 2.5");
   end Test_Implicit_Bridge_Float;

   --  é (C3 A9), an arrow (E2 86 92) and an emoji (F0 9F 98 80): a constrained string keeps them all.
   --  Verifies the clause "bind the implicit values on a bare optional-value occurrence" of llr_8_parse.46,
   --  for a constrained string implicit value; the value source, the arity and the next word are not asserted.
   procedure Test_Implicit_Bridge_Constrained_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
      Text : constant Aclida.UTF_8.UTF_8_String :=
        E_ACUTE
        & Character'Val (16#E2#)
        & Character'Val (16#86#)
        & Character'Val (16#92#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
   begin
      Check_Implicit_Bridge
        (Text_Args.Create_Optional_Value_Option (Long_Name => "name", Implicit_Value => Text),
         Text,
         "constrained string e-acute arrow emoji");
   end Test_Implicit_Bridge_Constrained_String;

   --  An enumeration whose representation is non-ASCII: "été" (C3 A9 74 C3 A9) is the implicit value Summer.
   --  Verifies the clause "bind the implicit values on a bare optional-value occurrence" of llr_8_parse.46,
   --  for an enumeration implicit value; the value source, the arity and the next word are not asserted.
   --  Restores the default representation configuration of Season_Args at the end.
   procedure Test_Implicit_Bridge_Enumeration_Non_Ascii (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.46
      pragma Unreferenced (T);
      Summer_Text : constant Aclida.UTF_8.UTF_8_String := E_ACUTE & "t" & E_ACUTE;
   begin
      Season_Args.Reset_Representation_Configuration;
      Season_Args.Set_Value_Representation (Summer, Summer_Text);
      Check_Implicit_Bridge
        (Season_Args.Create_Optional_Value_Option (Long_Name => "name", Implicit_Value => Summer),
         Summer_Text,
         "enumeration e-acute t e-acute");
      Season_Args.Reset_Representation_Configuration;
   end Test_Implicit_Bridge_Enumeration_Non_Ascii;

   --  Test_Text_Bridge_Long_Accent: "--name=E_ACUTE", the value follows the '=' at the end of its element.
   --  Covers only the clause of llr_8_parse.70 "received origin -> raw octets of the slice", not the whole LLR.
   procedure Test_Text_Bridge_Long_Accent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.70
      pragma Unreferenced (T);
   begin
      Check_Text_Bridge (False, "--name=" & E_ACUTE, "", E_ACUTE, E_ACUTE, "--name=E_ACUTE");
   end Test_Text_Bridge_Long_Accent;

   --  Test_Text_Bridge_Short_Empty_Attached: "-o=", the empty tranche at the end of its element.
   --  Covers only the clause of llr_8_parse.70 "received origin -> raw octets of the slice", not the whole LLR.
   procedure Test_Text_Bridge_Short_Empty_Attached (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.70
      pragma Unreferenced (T);
   begin
      Check_Text_Bridge (True, "-o=", "", "", "", "-o=");
   end Test_Text_Bridge_Short_Empty_Attached;

   --  Test_Text_Bridge_Short_Separate_Accent: "-o" then "E_ACUTE" as its own element.
   --  Covers only the clause of llr_8_parse.70 "received origin -> raw octets of the slice", not the whole LLR.
   procedure Test_Text_Bridge_Short_Separate_Accent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.70
      pragma Unreferenced (T);
   begin
      Check_Text_Bridge (True, "-o", E_ACUTE, E_ACUTE, E_ACUTE, "-o E_ACUTE");
   end Test_Text_Bridge_Short_Separate_Accent;

   --  Test_Text_Bridge_Short_Attached_Accent: "-ovE_ACUTE", the attached value after a one-octet option.
   --  Covers only the clause of llr_8_parse.70 "received origin -> raw octets of the slice", not the whole LLR.
   procedure Test_Text_Bridge_Short_Attached_Accent (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.70
      pragma Unreferenced (T);
   begin
      Check_Text_Bridge (True, "-o" & "v" & E_ACUTE, "", "v" & E_ACUTE, "v" & E_ACUTE, "-ovE_ACUTE");
   end Test_Text_Bridge_Short_Attached_Accent;

   --  Test_Text_Bridge_Invalid_Octets: "-o" then C3 28: the text is U+FFFD and "(", the raw octets are kept.
   --  Covers only the clause of llr_8_parse.70 "received origin -> raw octets of the slice", not the whole LLR.
   procedure Test_Text_Bridge_Invalid_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.70
      pragma Unreferenced (T);
   begin
      Check_Text_Bridge (True, "-o" & C3_28, "", Replacement & "(", C3_28, "-o C3 28");
   end Test_Text_Bridge_Invalid_Octets;

   --  The built-in flag as the post-parse hook sees it in the context, under Builtin_Name and under Builtin_Other.
   Builtin_Result : Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.No_Option;

   Builtin_Other_Result : Aclida.CLI.Context.Option_Result := Aclida.CLI.Context.No_Option;

   Builtin_Name : String (1 .. 7) := "help   ";

   Builtin_Name_Last : Positive := 4;

   Builtin_Other : String (1 .. 7) := "h      ";

   Builtin_Other_Last : Positive := 1;

   Builtin_Ran : Boolean := False;

   procedure Builtin_Read_Hook
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result)
   is
      pragma Unreferenced (Hook_Ctx);
   begin
      Builtin_Ran := True;
      Builtin_Result := Aclida.CLI.Context.Get_Local_Option (Context, Builtin_Name (1 .. Builtin_Name_Last));
      Builtin_Other_Result := Aclida.CLI.Context.Get_Local_Option (Context, Builtin_Other (1 .. Builtin_Other_Last));
      Result := Hks.Hook_Types.Hook_Continue;
   end Builtin_Read_Hook;

   --  A non-ASCII option value is read in the context with the state Given (the occurrence state is
   --  classified from the lexed text of the value). Verifies no named clause: covers none.
   procedure Test_Option_Value_State_Given (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none:
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => "name");
      Argv     : Native.Vector;
   begin
      Bridge_Result := Aclida.CLI.Context.No_Option;
      Root.Add_Option (App, Handle);
      Root.Set_Handler (App, Bridge_Read_Handler'Access);
      Native.Append (Argv, "--name=" & E_ACUTE);
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert
        (Aclida.CLI.Context.State (Bridge_Result) = Aclida.CLI.Value_State.Given,
         "a non-ASCII value: the occurrence state is Given");
      Assert (Aclida.CLI.Context.Get_Value (Bridge_Result) = E_ACUTE, "the exact text");
   end Test_Option_Value_State_Given;

   --  Runs "sub" Arg with the post-parse hook on "sub" (the root declares its own -h when Own_H, so help falls
   --  back to -?), then checks that the built-in flag is recorded under Name (state Given) and not under Other
   --  (the spelling it was not read as).
   procedure Check_Builtin (Own_H : Boolean; Arg, Name, Other : String) is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Sub      : constant Aclida.CLI.Command.Command_Id := Occ.Add_Sub (App, "sub", Occ.Sub_Handler'Access);
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Argv     : Native.Vector;
   begin
      Builtin_Ran := False;
      Builtin_Result := Aclida.CLI.Context.No_Option;
      Builtin_Other_Result := Aclida.CLI.Context.No_Option;
      Builtin_Name (1 .. Name'Length) := Name;
      Builtin_Name_Last := Name'Length;
      Builtin_Other (1 .. Other'Length) := Other;
      Builtin_Other_Last := Other'Length;
      if Own_H then
         Root.Add_Flag (App, Args.New_Flag (Long_Name => "host", Short_Name => 'h', Description => "Host"));
      end if;
      Root.Register_Hook (App, Hks.On_Post_Parse, Builtin_Read_Hook'Access, Sub);
      Native.Append (Argv, "sub");
      Native.Append (Argv, Arg);
      declare
         Code : constant Root.Exit_Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      begin
         Assert
           (Code = Root.Exit_Success,
            Arg & ": the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      end;
      Assert (Builtin_Ran, Arg & ": the hook ran");
      Assert
        (Aclida.CLI.Context.State (Builtin_Result) = Aclida.CLI.Value_State.Given,
         Arg & ": recorded under the name " & Name);
      Assert
        (Aclida.CLI.Context.State (Builtin_Other_Result) /= Aclida.CLI.Value_State.Given,
         Arg & ": not recorded under the name " & Other);
   end Check_Builtin;

   --  The built-in help flag is recorded in the context under the spelling read: -h under "h", --help under
   --  "help". There is no -? alias (A-U5c-14): -? is not the help flag and is not checked here (see the
   --  built-in short name tests). The version flag stops the run before any hook, so it is not observable
   --  there. Verifies no named clause: covers none.
   procedure Test_Builtin_Help_Recorded (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none:
      pragma Unreferenced (T);
   begin
      Check_Builtin (False, "-h", "h", "help");
      Check_Builtin (False, "--help", "help", "h");
   end Test_Builtin_Help_Recorded;

   type Ingress_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test);

   overriding
   function Name (T : Ingress_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Aclida_Argv_Ingress_Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ingress_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (T, (Test_C3_28'Access, AUnit.Format ("argv C3 28 gives U+FFFD 28, raw C3 28")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Result_Keeps_Octets_From_Argv'Access,
          AUnit.Format ("argv C3 28 reaches the option result of the context as raw C3 28")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Non_ASCII_Long_Name_Recorded'Access,
          AUnit.Format ("a non-ASCII long name reads back exactly and is recorded under that spelling")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Flag_Raw_Value_Is_True'Access, AUnit.Format ("a flag's raw value is the text true")));
      AUnit.Test_Cases.Add_Routine (T, (Test_E0_80_80'Access, AUnit.Format ("argv E0 80 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_F4_90_80_80'Access, AUnit.Format ("argv F4 90 80 80 gives four U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_ED_A0_80'Access, AUnit.Format ("argv ED A0 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_E2_82'Access, AUnit.Format ("argv truncated E2 82 gives one U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shortcut_Shift_Context'Access,
          AUnit.Format ("a shortcut that shifts argv keeps the context text and octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multibyte_Delimiter_Edge_Empty_Context'Access,
          AUnit.Format ("multi-octet delimiter edge fields keep their context text and octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Separate_Token'Access, AUnit.Format ("a separate value token keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Positional'Access, AUnit.Format ("a positional value keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Well_Formed_Non_ASCII'Access, AUnit.Format ("a well-formed value has raw = text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Delimited_Field_Keeps_Octets'Access, AUnit.Format ("a delimited field keeps its own octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Short_Attached'Access, AUnit.Format ("a short option's attached value keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_After_Delimiter'Access, AUnit.Format ("a positional after -- keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Repeated_Occurrences'Access,
          AUnit.Format ("each occurrence of a repeated option keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shortcut_Passthrough_Keeps_Octets'Access,
          AUnit.Format ("a shortcut passes an argument through with its received octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Plain_Overload_Keeps_Raw'Access,
          AUnit.Format ("the explicit overload without sinks keeps the raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Oversized_Rejected_Explicit'Access,
          AUnit.Format ("an oversized argument rejects the explicit run (limit 9)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_At_Limit_Accepted_Explicit'Access, AUnit.Format ("an argument at the limit runs (limit 9)")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Shortcut_Literal_Is_Text'Access, AUnit.Format ("a shortcut literal's raw value is its text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Non_ASCII_Prefix'Access, AUnit.Format ("a non-ASCII prefix keeps the octets after it")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Delimited_Each_Field'Access, AUnit.Format ("every split field keeps its own octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Delimited_Last_Field_Edge'Access, AUnit.Format ("a split last field with U+FFFD at its edge")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Typed_Spelling_From_Argv'Access, AUnit.Format ("a typed value from argv keeps its spelling 001")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Multibyte_Delimiter_Keeps_Octets'Access, AUnit.Format ("a multi-octet delimiter keeps the octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multibyte_Delimiter_Edge_Empty'Access,
          AUnit.Format ("a multi-octet delimiter's empty edges are empty")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Short_Equals_Prefix_Locates_Value'Access,
          AUnit.Format ("an undeclared '=' prefix locates the value octets of its element")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Short_Equals_Prefix_Multi_Scalar_Value'Access,
          AUnit.Format ("an undeclared '=' prefix then several scalars keeps the value's octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Text_Bridge_Long_Accent'Access, AUnit.Format ("text bridge: --name=E_ACUTE gives the text")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Text_Bridge_Short_Empty_Attached'Access, AUnit.Format ("text bridge: -o= gives the empty text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Text_Bridge_Short_Separate_Accent'Access,
          AUnit.Format ("text bridge: -o then an accented element gives that text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Text_Bridge_Short_Attached_Accent'Access,
          AUnit.Format ("text bridge: an attached accented value after -o gives that text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Text_Bridge_Invalid_Octets'Access,
          AUnit.Format ("text bridge: invalid octets give U+FFFD with the raw octets kept")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Option_Value_State_Given'Access,
          AUnit.Format ("a non-ASCII option value gives the occurrence state Given in the context")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Builtin_Help_Recorded'Access,
          AUnit.Format ("the built-in help flag is recorded under the spelling read")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Implicit_Bridge_Integer'Access, AUnit.Format ("implicit text bridge: integer 42")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Implicit_Bridge_Float'Access, AUnit.Format ("implicit text bridge: float 2.5")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Implicit_Bridge_Constrained_String'Access,
          AUnit.Format ("implicit text bridge: constrained string e-acute, arrow, emoji")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Implicit_Bridge_Enumeration_Non_Ascii'Access,
          AUnit.Format ("implicit text bridge: enumeration with a non-ASCII representation")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test));
      return Result;
   end Suite;

end Aclida_Argv_Ingress_Tests;
