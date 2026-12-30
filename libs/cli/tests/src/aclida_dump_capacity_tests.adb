-------------------------------------------------------------------------------
--  Aclida_Dump_Capacity_Tests - Capacity of the public dump feeds (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Hooks;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Value_Providers;
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;
with Aclida_Integration_Support;
with Aclida_Occurrence_Test_Support;
with Aclida_Registry_Test_Support;

package body Aclida_Dump_Capacity_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Hks renames Aclida.CLI.Hooks;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Ser renames Aclida.CLI.Command.Serialization;
   package SC renames Aclida.CLI.Shortcuts;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package VP renames Aclida.CLI.Value_Providers;
   package Strs is new Aclida.CLI.Types.Constrained.Strings;

   use type Root.Exit_Code;

   --  A value provider that finds nothing: the dump reads only its name.
   type Quiet_Value_Provider is new VP.Value_Provider with null record;

   overriding
   function Name (Self : Quiet_Value_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Quiet_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Quiet_Value_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "quiet";
   end Name;

   overriding
   function Lookup
     (Self : Quiet_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   function Number (Value : Positive) return String
   is (Ada.Strings.Fixed.Trim (Integer'Image (Value), Ada.Strings.Left));

   --  How many times Pattern occurs in Text.
   function Count_Of (Text, Pattern : String) return Natural is
      Result : Natural := 0;
      From   : Positive := Text'First;
      Found  : Natural;
   begin
      loop
         Found := Ada.Strings.Fixed.Index (Text, Pattern, From);
         exit when Found = 0;
         Result := Result + 1;
         From := Found + Pattern'Length;
      end loop;
      return Result;
   end Count_Of;

   --  Number padded with zeros to Width digits (no padding when Width is 0).
   function Padded (Value : Positive; Width : Natural) return String
   is (if Width = 0 then Number (Value) else Ada.Strings.Fixed.Tail (Number (Value), Width, '0'));

   --  True when Text holds Prefix & Padded (I, Width) & Suffix for each I in 1 .. Count, in that order.
   function In_Order (Text, Prefix, Suffix : String; Count : Natural; Width : Natural := 0) return Boolean is
      From  : Positive := Text'First;
      Found : Natural;
   begin
      for I in 1 .. Count loop
         Found := Ada.Strings.Fixed.Index (Text, Prefix & Padded (I, Width) & Suffix, From);
         if Found = 0 then
            return False;
         end if;
         From := Found + 1;
      end loop;
      return True;
   end In_Order;

   --  The JSON object of the command Name: from its "name" member up to the
   --  brace that closes the object.  Nested objects and arrays, and strings
   --  (with their escapes), are skipped.  Empty when Name is absent.
   function Object_Of (Text : String; Name : String) return String is
      Key       : constant String := """name"": """ & Name & """";
      Start     : constant Natural := Ada.Strings.Fixed.Index (Text, Key);
      Depth     : Natural := 0;
      In_String : Boolean := False;
      Escaped   : Boolean := False;
   begin
      if Start = 0 then
         return "";
      end if;
      for Pos in Start + Key'Length .. Text'Last loop
         if In_String then
            if Escaped then
               Escaped := False;
            elsif Text (Pos) = '\' then
               Escaped := True;
            elsif Text (Pos) = '"' then
               In_String := False;
            end if;
         elsif Text (Pos) = '"' then
            In_String := True;
         elsif Text (Pos) = '{' or else Text (Pos) = '[' then
            Depth := Depth + 1;
         elsif Text (Pos) = '}' or else Text (Pos) = ']' then
            if Depth = 0 then
               return Text (Start .. Pos);
            end if;
            Depth := Depth - 1;
         end if;
      end loop;
      return Text (Start .. Text'Last);
   end Object_Of;

   --  The position in Node (an Object_Of result) of its direct member Key: the key at the depth of the
   --  object itself, outside nested objects, arrays and strings.  0 when Node has no such member.
   function Direct_Member (Node : String; Key : String) return Natural is
      Pattern   : constant String := """" & Key & """:";
      Depth     : Natural := 0;
      In_String : Boolean := False;
      Escaped   : Boolean := False;
   begin
      for Pos in Node'Range loop
         if In_String then
            if Escaped then
               Escaped := False;
            elsif Node (Pos) = '\' then
               Escaped := True;
            elsif Node (Pos) = '"' then
               In_String := False;
            end if;
         elsif Node (Pos) = '"' then
            if Depth = 0
              and then Pos + Pattern'Length - 1 <= Node'Last
              and then Node (Pos .. Pos + Pattern'Length - 1) = Pattern
            then
               return Pos;
            end if;
            In_String := True;
         elsif Node (Pos) = '{' or else Node (Pos) = '[' then
            Depth := Depth + 1;
         elsif (Node (Pos) = '}' or else Node (Pos) = ']') and then Depth > 0 then
            Depth := Depth - 1;
         end if;
      end loop;
      return 0;
   end Direct_Member;

   --  A value provider named after its slot, so that every serialized entry is distinct.
   type Indexed_Value_Provider is new VP.Value_Provider with record
      Slot : Positive := 1;
   end record;

   overriding
   function Name (Self : Indexed_Value_Provider) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Lookup
     (Self : Indexed_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result;

   overriding
   function Name (Self : Indexed_Value_Provider) return Aclida.UTF_8.UTF_8_String is
   begin
      return "capacity-value-" & Number (Self.Slot);
   end Name;

   overriding
   function Lookup
     (Self : Indexed_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path)
      return VP.Lookup_Result
   is
      pragma Unreferenced (Self, Long_Name, Path);
   begin
      return VP.Make_Absent;
   end Lookup;

   --  One value provider per slot of the feed, each under its own name.
   Value_Providers : array (1 .. Root.Max_Value_Providers) of aliased Indexed_Value_Provider;

   --  One static shortcut provider per slot of the feed, each under its own name.  The provider type
   --  is limited, so the slots hold heap objects.
   type Shortcut_Access is access all SC.Static_Shortcut_Provider;
   Shortcut_Providers : array (1 .. Root.Max_Shortcut_Providers) of Shortcut_Access;

   Quiet : aliased Quiet_Value_Provider;
   Fixed : aliased SC.Static_Shortcut_Provider := SC.Make ("capacity.static");

   Left  : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "left-x", Description => "L");
   Right : constant Args.Argument_Access := Strs.Create_Option (Long_Name => "right-x", Description => "R");

   Environment_Item : constant Ser.Environment_Entry := (Texts => <>, others => <>);

   function Words (Count : Positive) return Aclida.Containers.String_Vectors.Vector is
      Result : Aclida.Containers.String_Vectors.Vector :=
        Aclida.Containers.String_Vectors.Empty_Vector (Aclida.Containers.String_Vectors.Capacity_Range (Count));
   begin
      for I in 1 .. Count loop
         Aclida.Containers.String_Vectors.Append (Result, "author");
      end loop;
      return Result;
   end Words;

   --  A request over a one-command registry.
   procedure Fill_Registry (Reg : out Cmd.Command_Registry; Root_Id : out Cmd.Command_Id) is
   begin
      Cmd.Initialize_Root (Reg, Cmd.Make_Root_Command ("app", "Capacity fixture"), Root_Id);
   end Fill_Registry;

   --  Feed Input with every feed of the dump at its bound.  With Check, each call is checked against the count it
   --  leaves (llr_21_command_ir_json_dump.36, .37 and .39): one entry more for each Add_* call, one more for a
   --  success of Add_Dump_Arg or Add_Dump_Hook and none for a failure, the number given for each Set_* call.
   procedure Fill_Every_Feed (Input : in out Ser.Dump_Input; Root_Id : Cmd.Command_Id; Check : Boolean := False) is
      Status  : Ser.Feed_Result;
      Outside : constant Cmd.Command_Id := 99;  --  not a command of the one-command registry

      procedure Expect (Count : Natural; Expected : Natural; Name : String) is
      begin
         if Check then
            Assert (Count = Expected, Name & ": the feed count is" & Count'Image & ", expected" & Expected'Image);
         end if;
      end Expect;

      procedure Expect_Ok (Name : String; Ok : Boolean) is
      begin
         if Check then
            Assert (Ok, Name);
         end if;
      end Expect_Ok;
   begin
      Ser.Add_Dump_Arg (Input, Outside, Left, Status);
      Expect_Ok ("an argument owned outside the tree is a failure", not Ser.Feed_Results.Is_Ok (Status));
      Expect (Ser.Arg_Count (Input), 0, "a failed Add_Dump_Arg adds nothing");
      for I in 1 .. Ser.Max_Registry_Args loop
         Ser.Add_Dump_Arg (Input, Cmd.No_Command, Strs.Create_Option (Long_Name => "opt", Description => "O"), Status);
         Expect_Ok ("a root-scoped argument is a success", Ser.Feed_Results.Is_Ok (Status));
         Expect (Ser.Arg_Count (Input), I, "a successful Add_Dump_Arg adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Examples loop
         Ser.Add_Dump_Example (Input, Root_Id, "app run", "Run");
         Expect (Ser.Example_Count (Input), I, "Add_Dump_Example adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Metadata loop
         Ser.Add_Dump_Metadata (Input, "key" & Integer'Image (I), "value");
         Expect (Ser.Metadata_Count (Input), I, "Add_Dump_Metadata adds one entry");
      end loop;
      Ser.Add_Dump_Hook (Input, Hks.On_Pre_Handler, 0, Outside, Status);
      Expect_Ok ("a hook owned outside the tree is a failure", not Ser.Feed_Results.Is_Ok (Status));
      Expect (Ser.Hook_Count (Input), 0, "a failed Add_Dump_Hook adds nothing");
      for I in 1 .. Ser.Max_Dump_Hooks loop
         Ser.Add_Dump_Hook (Input, Hks.On_Pre_Handler, I, Cmd.No_Command, Status);
         Expect_Ok ("a global hook is a success", Ser.Feed_Results.Is_Ok (Status));
         Expect (Ser.Hook_Count (Input), I, "a successful Add_Dump_Hook adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Value_Providers loop
         Ser.Add_Dump_Value_Provider (Input, Quiet'Access);
         Expect (Ser.Value_Provider_Count (Input), I, "Add_Dump_Value_Provider adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Shortcut_Providers loop
         Ser.Add_Dump_Shortcut_Provider (Input, Fixed'Access);
         Expect (Ser.Shortcut_Provider_Count (Input), I, "Add_Dump_Shortcut_Provider adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Constraints loop
         Ser.Add_Dump_Constraint (Input, TR.Requires (Left, Right));
         Expect (Ser.Constraint_Count (Input), I, "Add_Dump_Constraint adds one entry");
      end loop;
      for I in 1 .. Ser.Max_Dump_Doc_Facts loop
         Ser.Add_Doc_Fact (Input, (Command_Id => Root_Id, Kind => Ser.Fact_File, Texts => <>, Section => 0));
         Expect (Ser.Doc_Fact_Count (Input), I, "Add_Doc_Fact adds one entry");
      end loop;
      Ser.Set_Authors (Input, Words (2));
      Expect (Ser.Author_Count (Input), 2, "Set_Authors holds the authors given");
      Ser.Set_Authors (Input, Words (Ser.Max_Authors));
      Expect (Ser.Author_Count (Input), Ser.Max_Authors, "Set_Authors replaces the feed whatever its count before");
      Ser.Add_Environment_Entity (Input, Environment_Item);
      Expect (Ser.Environment_Entity_Count (Input), 1, "Add_Environment_Entity adds one entry");
      Ser.Set_Environment_Entities (Input, [1 .. 2 => Environment_Item]);
      Expect (Ser.Environment_Entity_Count (Input), 2, "Set_Environment_Entities replaces the feed by the given ones");
      for I in 3 .. Ser.Max_Dump_Environment_Entities loop
         Ser.Add_Environment_Entity (Input, Environment_Item);
         Expect (Ser.Environment_Entity_Count (Input), I, "Add_Environment_Entity adds one entry");
      end loop;
   end Fill_Every_Feed;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Capacity_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Capacity_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Capacity_Test);

   overriding
   function Name (T : Capacity_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Capacity of the public dump feeds");
   end Name;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   procedure Test_Feeds_Refuse_At_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.30, llr_21_command_ir_json_dump.36, llr_21_command_ir_json_dump.37
      --@covers llr_21_command_ir_json_dump.38, llr_21_command_ir_json_dump.39
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Status     : Ser.Feed_Result;

      Extra_Authors : constant Aclida.Containers.String_Vectors.Vector := Words (Ser.Max_Authors + 1);
      Too_Many_Envs : constant Ser.Environment_Array (1 .. Ser.Max_Dump_Environment_Entities + 1) :=
        [others => Environment_Item];
   begin
      Fill_Registry (Reg, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);
      Fill_Every_Feed (Input, Root_Id, Check => True);

      --  Arguments
      Assert (Ser.Arg_Count (Input) = Ser.Max_Registry_Args, "the argument feed is full");
      begin
         Ser.Add_Dump_Arg (Input, Cmd.No_Command, Left, Status);
         Assert (False, "Add_Dump_Arg at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Arg_Count (Input) = Ser.Max_Registry_Args, "a refused argument changes no count");

      --  Examples
      Assert (Ser.Example_Count (Input) = Ser.Max_Dump_Examples, "the example feed is full");
      begin
         Ser.Add_Dump_Example (Input, Root_Id, "app", "Run");
         Assert (False, "Add_Dump_Example at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Example_Count (Input) = Ser.Max_Dump_Examples, "a refused example changes no count");

      --  Metadata
      Assert (Ser.Metadata_Count (Input) = Ser.Max_Dump_Metadata, "the metadata feed is full");
      begin
         Ser.Add_Dump_Metadata (Input, "one more", "value");
         Assert (False, "Add_Dump_Metadata at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Metadata_Count (Input) = Ser.Max_Dump_Metadata, "a refused metadata pair changes no count");

      --  Hooks
      Assert (Ser.Hook_Count (Input) = Ser.Max_Dump_Hooks, "the hook feed is full");
      begin
         Ser.Add_Dump_Hook (Input, Hks.On_Pre_Handler, 0, Cmd.No_Command, Status);
         Assert (False, "Add_Dump_Hook at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Hook_Count (Input) = Ser.Max_Dump_Hooks, "a refused hook changes no count");

      --  Value providers
      Assert (Ser.Value_Provider_Count (Input) = Ser.Max_Dump_Value_Providers, "the value provider feed is full");
      begin
         Ser.Add_Dump_Value_Provider (Input, Quiet'Access);
         Assert (False, "Add_Dump_Value_Provider at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Value_Provider_Count (Input) = Ser.Max_Dump_Value_Providers, "a refused value provider changes no count");

      --  Shortcut providers
      Assert
        (Ser.Shortcut_Provider_Count (Input) = Ser.Max_Dump_Shortcut_Providers, "the shortcut provider feed is full");
      begin
         Ser.Add_Dump_Shortcut_Provider (Input, Fixed'Access);
         Assert (False, "Add_Dump_Shortcut_Provider at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Shortcut_Provider_Count (Input) = Ser.Max_Dump_Shortcut_Providers,
         "a refused shortcut provider changes no count");

      --  Constraints
      Assert (Ser.Constraint_Count (Input) = Ser.Max_Dump_Constraints, "the constraint feed is full");
      begin
         Ser.Add_Dump_Constraint (Input, TR.Requires (Left, Right));
         Assert (False, "Add_Dump_Constraint at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Constraint_Count (Input) = Ser.Max_Dump_Constraints, "a refused constraint changes no count");

      --  Documentation facts
      Assert (Ser.Doc_Fact_Count (Input) = Ser.Max_Dump_Doc_Facts, "the documentation fact feed is full");
      begin
         Ser.Add_Doc_Fact (Input, (Command_Id => Root_Id, Kind => Ser.Fact_File, Texts => <>, Section => 0));
         Assert (False, "Add_Doc_Fact at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Doc_Fact_Count (Input) = Ser.Max_Dump_Doc_Facts, "a refused fact changes no count");

      --  Environment entities: Add at the bound, then Set past it
      Assert (Ser.Environment_Entity_Count (Input) = Ser.Max_Dump_Environment_Entities, "the environment feed is full");
      begin
         Ser.Add_Environment_Entity (Input, Environment_Item);
         Assert (False, "Add_Environment_Entity at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Environment_Entity_Count (Input) = Ser.Max_Dump_Environment_Entities,
         "a refused environment entity changes no count");
      begin
         Ser.Set_Environment_Entities (Input, Too_Many_Envs);
         Assert (False, "Set_Environment_Entities past the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Environment_Entity_Count (Input) = Ser.Max_Dump_Environment_Entities,
         "a refused environment set changes no count");

      --  Authors
      Assert (Ser.Author_Count (Input) = Ser.Max_Authors, "the author feed is full");
      begin
         Ser.Set_Authors (Input, Extra_Authors);
         Assert (False, "Set_Authors past the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Ser.Author_Count (Input) = Ser.Max_Authors, "a refused author set changes no count");
   end Test_Feeds_Refuse_At_Capacity;

   procedure Test_Hook_Options_Refuse_Past_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.31, llr_21_command_ir_json_dump.40
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : Cmd.Command_Id;
      Options    : Ser.Dump_Options;
      Input      : Ser.Dump_Input;
   begin
      Fill_Registry (Reg, Root_Id);
      for I in 1 .. Ser.Max_Dump_Hooks loop
         Options.Hooks.Append (Ser.Hook_Feed_Entry'(Point => Hks.On_Pre_Handler, Priority => I, Command_Id => 0));
      end loop;
      Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
      Assert (Ser.Hook_Count (Input) = Ser.Max_Dump_Hooks, "the options at the bound are copied whole");

      Options.Hooks.Append (Ser.Hook_Feed_Entry'(Point => Hks.On_Pre_Handler, Priority => 0, Command_Id => 0));
      Assert (Natural (Options.Hooks.Length) > Ser.Max_Dump_Hooks, "the options now hold one hook too many");
      begin
         Input := Ser.Make_Dump_Input (Reg, Root_Id, Options);
         Assert (False, "Make_Dump_Input past the hook bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
   end Test_Hook_Options_Refuse_Past_Capacity;

   procedure Test_Full_Dump_Serializes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.43
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
      Doc        : Ser.Dump_Document;
      Outcome    : CO.Outcome;
   begin
      Fill_Registry (Reg, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id, (Shortcuts_Enabled => True, others => <>));
      Fill_Every_Feed (Input, Root_Id);
      Ser.Serialize_To_JSON (Input, Doc, Outcome);
      Assert (CO.Is_Ok (Outcome), "a dump with every feed at its bound serializes");
      Assert (Ser.Value (Doc)'Length > 0, "the full dump has a document");
   end Test_Full_Dump_Serializes;

   procedure Test_Root_At_Metadata_Bound_Dumps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.33
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Aclida_Occurrence_Test_Support.New_App;
   begin
      for I in 1 .. Root.Max_Metadata loop
         Root.Set_Metadata (App, "key" & Integer'Image (I), "value");
      end loop;
      Assert (Root.Metadata_Count (App) = Root.Max_Metadata, "the root holds its bound of metadata pairs");
      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
      begin
         Assert (Run.Code = Root.Exit_Success, "__dump-registry exits 0 at the metadata bound: " & Run.Stderr);
         Assert
           (Ada.Strings.Fixed.Index (Run.Stdout, """key 1024""") > 0, "the last metadata pair reaches the document");
      end;
   end Test_Root_At_Metadata_Bound_Dumps;

   procedure Test_Root_Every_Feed_Full_Dumps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.33
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Aclida_Occurrence_Test_Support.New_App;
      Result : Aclida.CLI.Shortcuts.Result_Type := Aclida.CLI.Shortcuts.Make_Success;
      Report : Aclida.CLI.Callback_Outcome.Outcome;

      Free_Examples : constant Natural :=
        Aclida.CLI.Help.Max_Examples - Root.Example_Count (App, Root.Get_Command_Id (App));

      --  A second command, so that the examples of the dump come from more than one command.
      Extra    : Cmd.Command := Cmd.Make_Command ("extra", "Extra");
      Extra_Id : Cmd.Command_Id;

      function Present (Text : String; Run : Aclida_Integration_Support.Captured_Run) return Boolean
      is (Ada.Strings.Fixed.Index (Run.Stdout, Text) > 0);
   begin
      --  Zero-padded keys: the key order of the metadata map is the order of the numbers.
      for I in 1 .. Root.Max_Metadata loop
         Root.Set_Metadata (App, "key " & Padded (I, 4), "value");
      end loop;
      for I in 1 .. Free_Examples loop
         Root.Add_Example (App, Aclida.CLI.Help.Make_Example ("capacity example " & Number (I), "app run"));
      end loop;
      Root.Add_Subcommand (App, Extra, Extra_Id);
      for I in 1 .. Aclida.CLI.Help.Max_Examples loop
         Root.Add_Example
           (App, Extra_Id, Aclida.CLI.Help.Make_Example ("capacity sub example " & Number (I), "app extra run"));
      end loop;
      for I in 1 .. Root.Max_Value_Providers loop
         Value_Providers (I).Slot := I;
         Root.Register_Value_Provider (App, Value_Providers (I)'Access);
      end loop;
      Root.Enable_Shortcuts (App);
      for I in 1 .. Root.Max_Shortcut_Providers loop
         Shortcut_Providers (I) := new SC.Static_Shortcut_Provider'(SC.Make ("capacity.shortcut." & Number (I)));
         Root.Register_Shortcut_Provider (App, Shortcut_Providers (I).all'Access, Result, Report);
         Assert (Aclida.CLI.Shortcuts.Is_Success (Result), "a shortcut provider below the bound is accepted");
      end loop;
      for I in 1 .. Root.Max_Constraints loop
         Root.Add_Constraint (App, TR.Requires (Left, Right));
      end loop;
      for I in 1 .. Root.Max_Environment_Variables loop
         Root.Add_Environment_Variable (App, Strs.Create_Environment_Variable (Name => "CAPACITY_ENV_" & Number (I)));
      end loop;
      for I in 1 .. Root.Max_Authors loop
         Root.Add_Author (App, "capacity author " & Number (I));
      end loop;
      Assert (Root.Metadata_Count (App) = Root.Max_Metadata, "the metadata feed is full");
      Assert (Root.Value_Provider_Count (App) = Root.Max_Value_Providers, "the value provider feed is full");
      Assert (Root.Shortcut_Provider_Count (App) = Root.Max_Shortcut_Providers, "the shortcut provider feed is full");
      Assert (Root.Constraint_Count (App) = Root.Max_Constraints, "the constraint feed is full");
      Assert (Root.Get_Env_Entity_Count (App) = Root.Max_Environment_Variables, "the environment feed is full");
      Assert (Root.Author_Count (App) = Root.Max_Authors, "the author feed is full");

      declare
         Run : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
      begin
         Assert (Run.Code = Root.Exit_Success, "__dump-registry exits 0 with every feed full: " & Run.Stderr);
         --  Each feed: its last entry reaches the document (the constraints are
         --  all alike, so every one is counted).
         Assert
           (Present ("""key " & Number (Root.Max_Metadata) & """", Run), "the last metadata pair reaches the document");
         Assert (Present ("capacity example " & Number (Free_Examples), Run), "the last example reaches the document");
         Assert
           (Present ("""capacity-value-" & Number (Root.Max_Value_Providers) & """", Run),
            "the last value provider reaches the document");
         Assert
           (Present ("""name"": ""capacity.shortcut." & Number (Root.Max_Shortcut_Providers) & """", Run),
            "the last shortcut provider reaches the document");
         Assert
           (Count_Of (Run.Stdout, """kind"": ""requires""") = Root.Max_Constraints,
            "every constraint of the feed is serialized");
         Assert
           (Present ("CAPACITY_ENV_" & Number (Root.Max_Environment_Variables), Run),
            "the last environment entity reaches the document");
         Assert
           (Present ("""capacity author " & Number (Root.Max_Authors) & """", Run),
            "the last author reaches the document");
         --  Each feed: as many entries as the root holds, every one of them, in order.
         Assert
           (Count_Of (Run.Stdout, """name"": ""key ") = Root.Max_Metadata
            and then In_Order (Run.Stdout, """name"": ""key ", """", Root.Max_Metadata, Width => 4),
            "every metadata pair reaches the document");
         Assert
           (Count_Of (Run.Stdout, """capacity example ") = Free_Examples
            and then In_Order (Run.Stdout, """capacity example ", """", Free_Examples),
            "every example of the root reaches the document");
         Assert
           (Count_Of (Run.Stdout, """capacity sub example ") = Aclida.CLI.Help.Max_Examples
            and then In_Order (Run.Stdout, """capacity sub example ", """", Aclida.CLI.Help.Max_Examples),
            "every example of the second command reaches the document");
         Assert
           (Count_Of (Run.Stdout, """capacity-value-") = Root.Max_Value_Providers
            and then In_Order (Run.Stdout, """capacity-value-", """", Root.Max_Value_Providers),
            "every value provider reaches the document");
         Assert
           (Count_Of (Run.Stdout, """name"": ""capacity.shortcut.") = Root.Max_Shortcut_Providers
            and then In_Order (Run.Stdout, """name"": ""capacity.shortcut.", """", Root.Max_Shortcut_Providers),
            "every shortcut provider reaches the document");
         Assert
           (Count_Of (Run.Stdout, """name"": ""CAPACITY_ENV_") = Root.Max_Environment_Variables
            and then In_Order (Run.Stdout, """name"": ""CAPACITY_ENV_", """", Root.Max_Environment_Variables),
            "every environment entity reaches the document");
         Assert
           (Count_Of (Run.Stdout, """capacity author ") = Root.Max_Authors
            and then In_Order (Run.Stdout, """capacity author ", """", Root.Max_Authors),
            "every author reaches the document");
      end;
   end Test_Root_Every_Feed_Full_Dumps;

   procedure Test_Builtin_Feed_Refuses_At_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.32, llr_21_command_ir_json_dump.41, llr_21_command_ir_json_dump.42
      --@covers llr_21_command_ir_json_dump.51
      pragma Unreferenced (T);
      Reg_Holder : Aclida_Registry_Test_Support.Scoped_Registry;
      Reg        : Cmd.Command_Registry renames Reg_Holder.Ref.all;
      Root_Id    : Cmd.Command_Id;
      Input      : Ser.Dump_Input;
   begin
      Fill_Registry (Reg, Root_Id);
      Input := Ser.Make_Dump_Input (Reg, Root_Id);

      --  Roles full, commands below their bound
      for I in 1 .. Ser.Max_Builtin_Roles loop
         Ser.Add_Builtin_Command (Input, Root_Id, Ser.Role_Help);
      end loop;
      Assert (Ser.Builtin_Role_Count (Input) = Ser.Max_Builtin_Roles, "the role feed is full");
      Assert (Ser.Builtin_Command_Count (Input) = Ser.Max_Builtin_Roles, "each role call added one command");
      begin
         Ser.Add_Builtin_Command (Input, Root_Id, Ser.Role_Version);
         Assert (False, "a role past Max_Builtin_Roles must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Builtin_Command_Count (Input) = Ser.Max_Builtin_Roles
         and then Ser.Builtin_Role_Count (Input) = Ser.Max_Builtin_Roles,
         "a refused role changes no count");
      Ser.Add_Builtin_Command (Input, Root_Id);
      Assert
        (Ser.Builtin_Command_Count (Input) = Ser.Max_Builtin_Roles + 1
         and then Ser.Builtin_Role_Count (Input) = Ser.Max_Builtin_Roles,
         "a command without role adds a command and no role");

      --  Commands full
      for I in Ser.Builtin_Command_Count (Input) + 1 .. Ser.Max_Builtin_Commands loop
         Ser.Add_Builtin_Command (Input, Root_Id);
      end loop;
      Assert (Ser.Builtin_Command_Count (Input) = Ser.Max_Builtin_Commands, "the built-in command feed is full");
      begin
         Ser.Add_Builtin_Command (Input, Root_Id);
         Assert (False, "Add_Builtin_Command at the bound must fail its precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert
        (Ser.Builtin_Command_Count (Input) = Ser.Max_Builtin_Commands
         and then Ser.Builtin_Role_Count (Input) = Ser.Max_Builtin_Roles,
         "a refused built-in command changes no count");
   end Test_Builtin_Feed_Refuses_At_Capacity;

   procedure Test_Root_Dump_Marks_Builtins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_21_command_ir_json_dump.23, llr_21_command_ir_json_dump.49, llr_21_command_ir_json_dump.50
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Aclida_Occurrence_Test_Support.New_App;

      Install        : Cmd.Command := Cmd.Make_Command ("install", "Install");
      Builtin_Marker : constant String := """x-aclida-builtin"": true";

      --  The command object Name is built-in, and carries the entry-point Role when Role is not empty.
      procedure Assert_Builtin (Text : String; Name : String; Role : String) is
         Node   : constant String := Object_Of (Text, Name);
         Marker : constant Natural := Direct_Member (Node, "x-aclida-builtin");
      begin
         Assert (Ada.Strings.Fixed.Index (Node, Builtin_Marker) > 0, "the command " & Name & " is built-in: " & Node);
         Assert
           (Marker > 0 and then Ada.Strings.Fixed.Index (Node (Marker .. Node'Last), Builtin_Marker) = Marker,
            "the marker is a direct member of the command " & Name & ": " & Node);
         if Role'Length > 0 then
            Assert
              (Ada.Strings.Fixed.Index (Node, """x-aclida-builtin-role"": """ & Role & """") > 0,
               "the command " & Name & " has the " & Role & " role: " & Node);
            declare
               Role_Member : constant String := """x-aclida-builtin-role"": """ & Role & """";
               Role_At     : constant Natural := Direct_Member (Node, "x-aclida-builtin-role");
            begin
               Assert
                 (Role_At > 0 and then Ada.Strings.Fixed.Index (Node (Role_At .. Node'Last), Role_Member) = Role_At,
                  "the role " & Role & " is a direct member of the command " & Name & ": " & Node);
               Assert (Role_At > Marker, "the role of the command " & Name & " follows its marker: " & Node);
            end;
         else
            Assert
              (Ada.Strings.Fixed.Index (Node, "x-aclida-builtin-role") = 0,
               "the command " & Name & " carries no role: " & Node);
         end if;
      end Assert_Builtin;
   begin
      Root.Add_Subcommand (App, Install);
      Root.Enable_Shortcuts (App);
      Root.Register_Builtin_Shortcut_Command (App, Fixed'Access);
      declare
         Run  : constant Aclida_Integration_Support.Captured_Run :=
           Aclida_Integration_Support.Run_Captured (App, "__dump-registry");
         Text : String renames Run.Stdout;
      begin
         Assert (Run.Code = Root.Exit_Success, "__dump-registry exits 0 with the shortcut built-ins: " & Run.Stderr);
         Assert_Builtin (Text, "help", "help");
         Assert_Builtin (Text, "version", "version");
         Assert_Builtin (Text, "completion", "completion");
         Assert_Builtin (Text, "__complete", "complete");
         Assert_Builtin (Text, "shortcut", "shortcut");
         --  The sub-commands of the shortcut command carry the marker, not a role.
         Assert_Builtin (Text, "add", "");
         Assert_Builtin (Text, "remove", "");
         Assert_Builtin (Text, "list", "");
         Assert (Object_Of (Text, "install")'Length > 0, "the application command install is in the document");
         Assert
           (Ada.Strings.Fixed.Index (Object_Of (Text, "install"), Builtin_Marker) = 0,
            "the application command install is not built-in");
      end;
   end Test_Root_Dump_Marks_Builtins;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Capacity_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_Feeds_Refuse_At_Capacity'Access, AUnit.Format ("every feed refuses a call at its bound")));
      Add_Routine
        (T,
         (Test_Hook_Options_Refuse_Past_Capacity'Access,
          AUnit.Format ("Make_Dump_Input refuses hooks past the bound")));
      Add_Routine (T, (Test_Full_Dump_Serializes'Access, AUnit.Format ("a dump with every feed full serializes")));
      Add_Routine
        (T, (Test_Root_At_Metadata_Bound_Dumps'Access, AUnit.Format ("__dump-registry at the metadata bound")));
      Add_Routine
        (T,
         (Test_Root_Every_Feed_Full_Dumps'Access, AUnit.Format ("__dump-registry with every root feed at its bound")));
      Add_Routine
        (T,
         (Test_Builtin_Feed_Refuses_At_Capacity'Access,
          AUnit.Format ("the built-in feed refuses a call at its bound")));
      Add_Routine
        (T, (Test_Root_Dump_Marks_Builtins'Access, AUnit.Format ("__dump-registry marks the shortcut built-ins")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Capacity_Test));
      return Result;
   end Suite;

end Aclida_Dump_Capacity_Tests;
