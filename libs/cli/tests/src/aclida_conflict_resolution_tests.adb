-------------------------------------------------------------------------------
--  Aclida_Conflict_Resolution_Tests - Unit Tests for Conflict Resolution
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-PARSE-005)

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Value_State;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package body Aclida_Conflict_Resolution_Tests is

   use AUnit.Assertions;

   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Ctx renames Aclida.CLI.Context;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   use type Opt.Conflict_Strategy;

   ---------------------------------------------------------------------------
   --  Helper: Create a root command for tests
   ---------------------------------------------------------------------------

   function Make_Test_App return Root.Root_Command_Access is
   begin
      return
        Root.New_Root_Command (Name => To_String_Type ("testapp"), Description => To_String_Type ("Test application"));
   end Make_Test_App;

   ---------------------------------------------------------------------------
   --  Helper: Create a root command with a subcommand, returning both IDs
   ---------------------------------------------------------------------------

   procedure Make_App_With_Sub (App : out Root.Root_Command_Access; Child_Id : out Cmd.Command_Id) is
      Sub_Cmd : Cmd.Command :=
        Cmd.Make_Command (Name => To_String_Type ("sub"), Description => To_String_Type ("A subcommand"));
   begin
      App := Make_Test_App;
      Root.Add_Subcommand (App, Sub_Cmd, Child_Id);
   end Make_App_With_Sub;

   ---------------------------------------------------------------------------
   --  Helper: Build a 3-level hierarchy (root -> parent -> leaf)
   ---------------------------------------------------------------------------

   procedure Make_Three_Level_Hierarchy
     (App       : out Root.Root_Command_Access;
      Root_Id   : out Cmd.Command_Id;
      Parent_Id : out Cmd.Command_Id;
      Leaf_Id   : out Cmd.Command_Id)
   is
      Parent_Cmd : Cmd.Command :=
        Cmd.Make_Command (Name => To_String_Type ("parent"), Description => To_String_Type ("Parent command"));
      Leaf_Cmd   : Cmd.Command :=
        Cmd.Make_Command (Name => To_String_Type ("leaf"), Description => To_String_Type ("Leaf command"));
   begin
      App := Make_Test_App;
      Root_Id := Root.Get_Command_Id (App);
      Root.Add_Subcommand (App, Parent_Cmd, Parent_Id);
      Root.Add_Subcommand (App, Parent_Id, Leaf_Cmd, Leaf_Id);
   end Make_Three_Level_Hierarchy;

   ---------------------------------------------------------------------------
   --  Helper: Build a context with a command path and add options with origins
   ---------------------------------------------------------------------------

   function Build_Context_With_Path (Path_Ids : Cmd.Command_Path) return Ctx.Execution_Context is
      Leaf : constant Cmd.Command_Id := Cmd.Path_Leaf (Path_Ids);
   begin
      return Ctx.Create_Context (Command_Id => Leaf, Path => Path_Ids);
   end Build_Context_With_Path;

   ---------------------------------------------------------------------------
   --  Helper: Create an Extended_Option with a given origin and name/value
   ---------------------------------------------------------------------------

   procedure Record_Option
     (Context : in out Ctx.Execution_Context; Name : String; Value : String; Origin_Id : Cmd.Command_Id_Extended)
   is
      Added : Boolean;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.No_Short,
         Long             => To_String_Type (Name),
         Origin_Id        => Origin_Id,
         Is_Flag_Node     => False,
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => True,
         Value            => To_String_Type (Value),
         Raw              => Value,
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded occurrence fits the context");
   end Record_Option;

   ---------------------------------------------------------------------------
   --  Group 1: Strategy Configuration Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Default_Strategy_Is_Local_Priority (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_App;
   begin
      Assert
        (Root.Get_Conflict_Strategy (App) = Opt.Local_Priority, "Default conflict strategy should be Local_Priority");
   end Test_Default_Strategy_Is_Local_Priority;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Set_Strategy_Global_Priority (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_App;
   begin
      Root.Set_Conflict_Strategy (App, Opt.Global_Priority);
      Assert
        (Root.Get_Conflict_Strategy (App) = Opt.Global_Priority,
         "Conflict strategy should be Global_Priority after setting");
   end Test_Set_Strategy_Global_Priority;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Set_Strategy_Strict_Error (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_App;
   begin
      Root.Set_Conflict_Strategy (App, Opt.Strict_Error);
      Assert
        (Root.Get_Conflict_Strategy (App) = Opt.Strict_Error, "Conflict strategy should be Strict_Error after setting");
   end Test_Set_Strategy_Strict_Error;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Set_Strategy_Merge_Values (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Make_Test_App;
   begin
      Root.Set_Conflict_Strategy (App, Opt.Merge_Values);
      Assert
        (Root.Get_Conflict_Strategy (App) = Opt.Merge_Values, "Conflict strategy should be Merge_Values after setting");
   end Test_Set_Strategy_Merge_Values;

   ---------------------------------------------------------------------------
   --  Group 2: Per-Command Option Registration Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Add_Flag_To_Subcommand (T : in out Conflict_Test) is
      --@covers none: per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6
      pragma Unreferenced (T);
      App      : Root.Root_Command_Access;
      Child_Id : Cmd.Command_Id;
      Verbose  : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"));
   begin
      Make_App_With_Sub (App, Child_Id);
      Root.Add_Flag (App, Child_Id, Verbose);
      --  If we reach here without exception, the per-command Add_Flag compiled
      --  and executed successfully.
      Assert (True, "Add_Flag with Command_Id should succeed");
   end Test_Add_Flag_To_Subcommand;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Add_Option_To_Subcommand (T : in out Conflict_Test) is
      --@covers none: per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6
      pragma Unreferenced (T);
      App      : Root.Root_Command_Access;
      Child_Id : Cmd.Command_Id;
      Output   : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("output"), Short_Name => 'o', Description => To_String_Type ("Output file"));
   begin
      Make_App_With_Sub (App, Child_Id);
      Root.Add_Option (App, Child_Id, Output);
      Assert (True, "Add_Option with Command_Id should succeed");
   end Test_Add_Option_To_Subcommand;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Add_Typed_Option_To_Subcommand (T : in out Conflict_Test) is
      --@covers none: per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6
      pragma Unreferenced (T);
      App      : Root.Root_Command_Access;
      Child_Id : Cmd.Command_Id;
      --  Use a plain option as Argument_Access (typed constrained options also
      --  return Argument_Access from their Create_Option factories, so the API
      --  is the same). This verifies the per-command Add_Option accepts any
      --  Argument_Access.
      Port     : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Server port"));
   begin
      Make_App_With_Sub (App, Child_Id);
      Root.Add_Option (App, Child_Id, Port);
      Assert (True, "Add_Option with Argument_Access on subcommand should succeed");
   end Test_Add_Typed_Option_To_Subcommand;

   ---------------------------------------------------------------------------
   --  Group 3: Origin Tracking Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Extended_Option_Default_Origin (T : in out Conflict_Test) is
      --@covers none: origin bookkeeping is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Ext : constant Opt.Extended_Option :=
        Opt.Make_Flag (Short => 'v', Long => To_String_Type ("verbose"), Description => To_String_Type ("Verbose"));
   begin
      Assert (Ext.Origin_Command_Id = Cmd.No_Command, "Default Origin_Command_Id should be No_Command");
   end Test_Extended_Option_Default_Origin;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Extended_Option_Set_Origin (T : in out Conflict_Test) is
      --@covers none: origin bookkeeping is not a behaviour stated by a test-verified LLR
      pragma Unreferenced (T);
      Ext : Opt.Extended_Option :=
        Opt.Make_Flag (Short => 'v', Long => To_String_Type ("verbose"), Description => To_String_Type ("Verbose"));
   begin
      Ext.Origin_Command_Id := 5;
      Assert (Ext.Origin_Command_Id = 5, "Origin_Command_Id should be 5 after assignment");
   end Test_Extended_Option_Set_Origin;

   ---------------------------------------------------------------------------
   --  Group 4: Context Level-Aware Accessor Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Get_Local_Option (T : in out Conflict_Test) is
      --@covers none: the level accessors verify llr_8_parse.10, whose verification is review
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      --  Build command path: root -> parent -> leaf
      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Add option at root level
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));

      --  Add option at leaf level
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Get_Local_Option should return the leaf value only
      Result := Ctx.Get_Local_Option (Context, To_String_Type ("output"));
      Assert (Ctx.On_Command_Line (Result), "Get_Local_Option should find the local option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("leaf-value"),
         String'("Get_Local_Option should return leaf command's value, got: ") & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Context_Get_Local_Option;

   --  The raw value of an Option_Result is the octets the value was received as (ADR-0045 section 4):
   --  the text is the replacement of C3 28, the raw value is C3 28 itself.
   procedure Test_Context_Get_Raw_Value_Of_Received_Octets (T : in out Conflict_Test) is
      --@covers llr_8_parse.65
      pragma Unreferenced (T);
      Text     : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "(";
      Received : constant String := Character'Val (16#C3#) & Character'Val (16#28#);
      Added    : Boolean;
      Context  : Ctx.Execution_Context;
      Result   : Ctx.Option_Result;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.No_Short,
         Long             => To_String_Type ("name"),
         Origin_Id        => Cmd.No_Command,
         Is_Flag_Node     => False,
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => True,
         Value            => To_String_Type (Text),
         Raw              => Received,
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded occurrence fits the context");

      Result := Ctx.Get_Local_Option (Context, To_String_Type ("name"));
      Assert (Ctx.On_Command_Line (Result), "the option is on the command line");
      Assert (Ctx.Get_Value (Result) = To_String_Type (Text), "the text is the replacement of the octets");
      Assert (Ctx.Get_Raw_Value (Result) = Received, "the raw value is the octets received, C3 28");
   end Test_Context_Get_Raw_Value_Of_Received_Octets;

   --  A flag has the raw value "true" or "false", the octets of its text.
   procedure Test_Context_Get_Raw_Value_Of_Flag (T : in out Conflict_Test) is
      --@covers llr_8_parse.66
      pragma Unreferenced (T);
      Added   : Boolean;
      Context : Ctx.Execution_Context;
      Result  : Ctx.Option_Result;
   begin
      Ctx.Record_Occurrence
        (Context,
         Short            => Opt.No_Short,
         Long             => To_String_Type ("verbose"),
         Origin_Id        => Cmd.No_Command,
         Is_Flag_Node     => True,
         Occurrence_State => Aclida.CLI.Value_State.Given,
         Has_Value        => False,
         Value            => Empty_String,
         Raw              => "",
         Is_Continuation  => False,
         Is_Negated       => False,
         Added            => Added);
      Assert (Added, "the recorded flag fits the context");

      Result := Ctx.Get_Local_Option (Context, To_String_Type ("verbose"));
      Assert (Ctx.Has_Bound_Value (Result), "a flag always has a bound value");
      Assert (Ctx.Get_Raw_Value (Result) = "true", "the raw value of a flag is the octets of ""true""");
   end Test_Context_Get_Raw_Value_Of_Flag;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Get_Root_Option (T : in out Conflict_Test) is
      --@covers none: the level accessors verify llr_8_parse.10, whose verification is review
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Add option at root level
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));

      --  Add option at leaf level
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Get_Root_Option should return the root value only
      Result := Ctx.Get_Root_Option (Context, To_String_Type ("output"));
      Assert (Ctx.On_Command_Line (Result), "Get_Root_Option should find the root option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("root-value"),
         String'("Get_Root_Option should return root command's value, got: ") & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Context_Get_Root_Option;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Get_Parent_Option (T : in out Conflict_Test) is
      --@covers none: the level accessors verify llr_8_parse.10, whose verification is review
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Add option at parent level
      Record_Option (Context, "output", "parent-value", Cmd.Command_Id_Extended (Parent_Id));

      --  Add option at leaf level
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Get_Parent_Option should return the parent value only
      Result := Ctx.Get_Parent_Option (Context, To_String_Type ("output"));
      Assert (Ctx.On_Command_Line (Result), "Get_Parent_Option should find the parent option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("parent-value"),
         String'("Get_Parent_Option should return parent command's value, got: ")
         & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Context_Get_Parent_Option;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Context_Get_Option_Chain (T : in out Conflict_Test) is
      --@covers none: the level accessors verify llr_8_parse.10, whose verification is review
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Chain     : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Insert the two origins in reverse level order (leaf first, root
      --  second): the chain result must still be ordered root to leaf.
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));

      --  Get_Option_Chain should return exactly the two values, root to leaf
      Chain := Ctx.Get_Option_Chain (Context, To_String_Type ("output"));
      Assert
        (Natural (Opt.Value_Vectors.Length (Chain)) = 2,
         "Get_Option_Chain should return exactly 2 values, got: "
         & Natural'Image (Natural (Opt.Value_Vectors.Length (Chain))));
      Assert
        (Opt.Value_Vectors.Element (Chain, 1) = To_String_Type ("root-value"),
         String'("chain[1] must be the root value (root-to-leaf order), got: ")
         & To_Latin_1 (Opt.Value_Vectors.Element (Chain, 1)));
      Assert
        (Opt.Value_Vectors.Element (Chain, 2) = To_String_Type ("leaf-value"),
         String'("chain[2] must be the leaf value (root-to-leaf order), got: ")
         & To_Latin_1 (Opt.Value_Vectors.Element (Chain, 2)));
   end Test_Context_Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Group 5: Strategy Resolution Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Local_Priority_Returns_Leaf (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Add same option at root and leaf
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Local_Priority should return the leaf value
      Result := Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Local_Priority);
      Assert (Ctx.On_Command_Line (Result), "Local_Priority should find option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("leaf-value"),
         String'("Local_Priority should return leaf value, got: ") & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Local_Priority_Returns_Leaf;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Global_Priority_Returns_Root (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Global_Priority should return the root value
      Result := Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Global_Priority);
      Assert (Ctx.On_Command_Line (Result), "Global_Priority should find option");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("root-value"),
         String'("Global_Priority should return root value, got: ") & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Global_Priority_Returns_Root;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Strict_Error_Single_Level_OK (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Add option at only one level (leaf)
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      --  Strict_Error with no conflict should return the value
      Result := Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Strict_Error);
      Assert (Ctx.On_Command_Line (Result), "Strict_Error should find option when no conflict");
      Assert
        (Ctx.Get_Value (Result) = To_String_Type ("leaf-value"),
         String'("Strict_Error should return the only value, got: ") & To_Latin_1 (Ctx.Get_Value (Result)));
   end Test_Strict_Error_Single_Level_OK;

   --  Two origins for the same option name are a conflict under Strict_Error:
   --  the resolution must return no value rather than silently picking one.
   --  @relation(FUNC-PARSE-005)
   procedure Test_Strict_Error_Multi_Level_Conflict (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Result    : Ctx.Option_Result;
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);

      --  Same option at two distinct origins: a strict-error conflict.
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));

      Result := Ctx.Get_Option (Context, To_String_Type ("output"), Opt.Strict_Error);
      Assert
        (not Ctx.On_Command_Line (Result), "Strict_Error must return no value when the same option has two origins");
   end Test_Strict_Error_Multi_Level_Conflict;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Merge_Values_Combines (T : in out Conflict_Test) is
      --@covers llr_8_parse.6
      pragma Unreferenced (T);
      App       : Root.Root_Command_Access;
      Root_Id   : Cmd.Command_Id;
      Parent_Id : Cmd.Command_Id;
      Leaf_Id   : Cmd.Command_Id;
      Path      : Cmd.Command_Path (Cmd.Max_Path_Depth);
      Context   : Ctx.Execution_Context;
      Chain     : Opt.Value_Vector (Opt.Max_Stored_Values);
   begin
      Make_Three_Level_Hierarchy (App, Root_Id, Parent_Id, Leaf_Id);

      Cmd.Path_Vectors.Append (Path, Root_Id);
      Cmd.Path_Vectors.Append (Path, Parent_Id);
      Cmd.Path_Vectors.Append (Path, Leaf_Id);

      Context := Build_Context_With_Path (Path);
      Context.Conflict_Strategy := Opt.Merge_Values;

      --  Insert in reverse level order (leaf first, root second): a merge
      --  must still yield every value, ordered root to leaf.
      Record_Option (Context, "output", "leaf-value", Cmd.Command_Id_Extended (Leaf_Id));
      Record_Option (Context, "output", "root-value", Cmd.Command_Id_Extended (Root_Id));

      --  Merge_Values: Get_Option_Chain should contain exactly the two values
      Chain := Ctx.Get_Option_Chain (Context, To_String_Type ("output"));
      Assert
        (Natural (Opt.Value_Vectors.Length (Chain)) = 2,
         "Merge_Values chain should contain exactly 2 values, got: "
         & Natural'Image (Natural (Opt.Value_Vectors.Length (Chain))));
      Assert
        (Opt.Value_Vectors.Element (Chain, 1) = To_String_Type ("root-value"),
         String'("Merge_Values chain[1] must be the root value, got: ")
         & To_Latin_1 (Opt.Value_Vectors.Element (Chain, 1)));
      Assert
        (Opt.Value_Vectors.Element (Chain, 2) = To_String_Type ("leaf-value"),
         String'("Merge_Values chain[2] must be the leaf value, got: ")
         & To_Latin_1 (Opt.Value_Vectors.Element (Chain, 2)));
   end Test_Merge_Values_Combines;

   ---------------------------------------------------------------------------
   --  Group 6: Backward Compatibility Tests
   ---------------------------------------------------------------------------

   --  @relation(FUNC-PARSE-005)
   procedure Test_Root_Only_Flag_Still_Works (T : in out Conflict_Test) is
      --@covers none: registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6
      pragma Unreferenced (T);
      App     : constant Root.Root_Command_Access := Make_Test_App;
      Verbose : constant Args.Flag_Access :=
        Args.New_Flag
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"));
   begin
      --  Existing API: Add_Flag(Root, Flag) without Command_Id
      Root.Add_Flag (App, Verbose);
      Assert (True, "Existing Add_Flag(Root, Flag) API should still work");
   end Test_Root_Only_Flag_Still_Works;

   --  @relation(FUNC-PARSE-005)
   procedure Test_Root_Only_Option_Still_Works (T : in out Conflict_Test) is
      --@covers none: registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6
      pragma Unreferenced (T);
      App    : constant Root.Root_Command_Access := Make_Test_App;
      Output : constant Args.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("output"), Short_Name => 'o', Description => To_String_Type ("Output file"));
   begin
      --  Existing API: Add_Option(Root, Opt) without Command_Id
      Root.Add_Option (App, Output);
      Assert (True, "Existing Add_Option(Root, Opt) API should still work");
   end Test_Root_Only_Option_Still_Works;

   ---------------------------------------------------------------------------
   --  Suite Registration
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Conflict_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Group 1: Strategy Configuration Tests
      S.Add_Test
        (Caller.Create ("Test_Default_Strategy_Is_Local_Priority", Test_Default_Strategy_Is_Local_Priority'Access));
      S.Add_Test (Caller.Create ("Test_Set_Strategy_Global_Priority", Test_Set_Strategy_Global_Priority'Access));
      S.Add_Test (Caller.Create ("Test_Set_Strategy_Strict_Error", Test_Set_Strategy_Strict_Error'Access));
      S.Add_Test (Caller.Create ("Test_Set_Strategy_Merge_Values", Test_Set_Strategy_Merge_Values'Access));

      --  Group 2: Per-Command Option Registration Tests
      S.Add_Test (Caller.Create ("Test_Add_Flag_To_Subcommand", Test_Add_Flag_To_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Add_Option_To_Subcommand", Test_Add_Option_To_Subcommand'Access));
      S.Add_Test (Caller.Create ("Test_Add_Typed_Option_To_Subcommand", Test_Add_Typed_Option_To_Subcommand'Access));

      --  Group 3: Origin Tracking Tests
      S.Add_Test (Caller.Create ("Test_Extended_Option_Default_Origin", Test_Extended_Option_Default_Origin'Access));
      S.Add_Test (Caller.Create ("Test_Extended_Option_Set_Origin", Test_Extended_Option_Set_Origin'Access));

      --  Group 4: Context Level-Aware Accessor Tests
      S.Add_Test (Caller.Create ("Test_Context_Get_Local_Option", Test_Context_Get_Local_Option'Access));
      S.Add_Test (Caller.Create ("Test_Context_Get_Root_Option", Test_Context_Get_Root_Option'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Context_Get_Raw_Value_Of_Received_Octets", Test_Context_Get_Raw_Value_Of_Received_Octets'Access));
      S.Add_Test (Caller.Create ("Test_Context_Get_Raw_Value_Of_Flag", Test_Context_Get_Raw_Value_Of_Flag'Access));
      S.Add_Test (Caller.Create ("Test_Context_Get_Parent_Option", Test_Context_Get_Parent_Option'Access));
      S.Add_Test (Caller.Create ("Test_Context_Get_Option_Chain", Test_Context_Get_Option_Chain'Access));

      --  Group 5: Strategy Resolution Tests
      S.Add_Test (Caller.Create ("Test_Local_Priority_Returns_Leaf", Test_Local_Priority_Returns_Leaf'Access));
      S.Add_Test (Caller.Create ("Test_Global_Priority_Returns_Root", Test_Global_Priority_Returns_Root'Access));
      S.Add_Test (Caller.Create ("Test_Strict_Error_Single_Level_OK", Test_Strict_Error_Single_Level_OK'Access));
      S.Add_Test
        (Caller.Create ("Test_Strict_Error_Multi_Level_Conflict", Test_Strict_Error_Multi_Level_Conflict'Access));
      S.Add_Test (Caller.Create ("Test_Merge_Values_Combines", Test_Merge_Values_Combines'Access));

      --  Group 6: Backward Compatibility Tests
      S.Add_Test (Caller.Create ("Test_Root_Only_Flag_Still_Works", Test_Root_Only_Flag_Still_Works'Access));
      S.Add_Test (Caller.Create ("Test_Root_Only_Option_Still_Works", Test_Root_Only_Option_Still_Works'Access));

      return S;
   end Suite;

end Aclida_Conflict_Resolution_Tests;
