-------------------------------------------------------------------------------
--  Aclida_Occurrence_Test_Support - Shared fixtures for the
--  OPTION-OCCURRENCE-POLICY suites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Environment_Variables;

with Aclida.CLI.Arity;
with Aclida.CLI.Command.Options;

with Aclida_Parse_Support;

package body Aclida_Occurrence_Test_Support is

   package Arity renames Aclida.CLI.Arity;
   package Opts renames Aclida.CLI.Command.Options;
   package AST renames Aclida.CLI.Parsing.AST;

   use type AST.AST_Node_Kind;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Spies
   ---------------------------------------------------------------------------

   procedure Reset_Spies is
   begin
      Root_Ran := False;
      Sub_Ran := False;
      Sub2_Ran := False;
      Other_Ran := False;
      Handler_Unknown_Count := Natural'Last;
      Handler_Unknown_Name := +"";
      Handler_Unknown_Value := +"";
      View_X_Found := False;
      View_X_Value := +"";
      Local_X_Found := False;
      Local_X_Value := +"";
      Root_Level_X_Found := False;
      Root_Level_X_Value := +"";
      Repeat_Calls := 0;
      Repeat_Param := +"";
      Repeat_Ctxt := +"";
      Repeat_Param_Count := 0;
      Unexpected_Calls := 0;
      Unexpected_Param := +"";
      Unknown_Option_Calls := 0;
      Unknown_Option_Param := +"";
      Unknown_Option_Ctxt := +"";
      Required_Calls := 0;
      Required_Ctxt := +"";
      Required_Param_Count := 0;
      Arity_Calls := 0;
      Arity_Msgid := +"";
      Arity_Param_Count := 0;
      Arity_Param_1 := +"";
      Arity_Param_2 := +"";
      Rewrite_Repeat := False;
      Rewrite_Required := False;
   end Reset_Spies;

   --  True when Msgid starts with Prefix (Latin-1 view; every msgid observed
   --  here is ASCII).
   function Starts (Msgid : String_Type; Prefix : String) return Boolean is
      Text : constant String := To_Latin_1 (Msgid);
   begin
      return Text'Length >= Prefix'Length and then Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix;
   end Starts;

   function Spy_Translate (Request : Aclida.CLI.I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String is
   begin
      if Aclida.CLI.I18n.Msgid (Request) = REPEAT_MSGID then
         Repeat_Calls := Repeat_Calls + 1;
         Repeat_Ctxt := To_String_Type (Aclida.CLI.I18n.Msgctxt (Request));
         Repeat_Param_Count := Aclida.CLI.I18n.Param_Count (Request);
         if Aclida.CLI.I18n.Param_Count (Request) >= 1 then
            Repeat_Param := To_String_Type (Aclida.CLI.I18n.Param (Request, 1));
         end if;
         if Rewrite_Repeat then
            return REWRITTEN_TEXT;
         end if;
      elsif Aclida.CLI.I18n.Msgid (Request) = UNEXPECTED_MSGID then
         Unexpected_Calls := Unexpected_Calls + 1;
         if Aclida.CLI.I18n.Param_Count (Request) >= 1 then
            Unexpected_Param := To_String_Type (Aclida.CLI.I18n.Param (Request, 1));
         end if;
      elsif Aclida.CLI.I18n.Msgid (Request) = UNKNOWN_OPTION_MSGID then
         Unknown_Option_Calls := Unknown_Option_Calls + 1;
         Unknown_Option_Ctxt := To_String_Type (Aclida.CLI.I18n.Msgctxt (Request));
         if Aclida.CLI.I18n.Param_Count (Request) >= 1 then
            Unknown_Option_Param := To_String_Type (Aclida.CLI.I18n.Param (Request, 1));
         end if;
      elsif Aclida.CLI.I18n.Msgid (Request) = REQUIRED_MSGID then
         Required_Calls := Required_Calls + 1;
         Required_Ctxt := To_String_Type (Aclida.CLI.I18n.Msgctxt (Request));
         Required_Param_Count := Aclida.CLI.I18n.Param_Count (Request);
         if Rewrite_Required then
            return REWRITTEN_TEXT;
         end if;
      elsif Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected exactly")
        or else Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected at least")
        or else Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected at most")
        or else Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected no value")
        or else Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected {0} to {1} values")
      then
         Arity_Calls := Arity_Calls + 1;
         Arity_Msgid := To_String_Type (Aclida.CLI.I18n.Msgid (Request));
         Arity_Param_Count := Aclida.CLI.I18n.Param_Count (Request);
         if Aclida.CLI.I18n.Param_Count (Request) >= 1 then
            Arity_Param_1 := To_String_Type (Aclida.CLI.I18n.Param (Request, 1));
         end if;
         --  Arity_Param_2 is the value count ("got {N}"): the range msgid
         --  "expected {0} to {1} values, got {2}" carries it third.
         if Starts (To_String_Type (Aclida.CLI.I18n.Msgid (Request)), "expected {0} to {1} values") then
            if Aclida.CLI.I18n.Param_Count (Request) >= 3 then
               Arity_Param_2 := To_String_Type (Aclida.CLI.I18n.Param (Request, 3));
            end if;
         elsif Aclida.CLI.I18n.Param_Count (Request) >= 2 then
            Arity_Param_2 := To_String_Type (Aclida.CLI.I18n.Param (Request, 2));
         end if;
      end if;
      --  llr_16_i18n.4: placeholder substitution happens only when the
      --  callback asks for it, so a spy that wants the composed wording
      --  delegates to Compose_Identity (a verbatim return leaves {N}).
      return Aclida.CLI.I18n.Compose_Identity (Request);
   end Spy_Translate;

   ---------------------------------------------------------------------------
   --  Handlers
   ---------------------------------------------------------------------------

   --  Record what every handler observes (unknown parameters, view of "x").
   procedure Observe (Context : Ctx.Execution_Context) is
      X    : constant Aclida.UTF_8.UTF_8_String := "x";
      View : constant Ctx.Option_Result := Ctx.Get_Option (Context, X, Opts.Local_Priority);
      Loc  : constant Ctx.Option_Result := Ctx.Get_Local_Option (Context, X);
      Top  : constant Ctx.Option_Result := Ctx.Get_Root_Option (Context, X);
   begin
      Handler_Unknown_Count := Ctx.Unknown_Parameter_Count (Context);
      if Handler_Unknown_Count >= 1 then
         declare
            First : constant AST.Unknown_Parameter := Ctx.Get_Unknown_Parameter (Context, 1);
         begin
            Handler_Unknown_Name := Aclida_Parse_Support.Name_Text (First);
            Handler_Unknown_Value := Aclida_Parse_Support.Value_Text (First);
         end;
      end if;
      View_X_Found := Ctx.On_Command_Line (View);
      if View_X_Found then
         View_X_Value := To_String_Type (Ctx.Get_Value (View));
      end if;
      Local_X_Found := Ctx.On_Command_Line (Loc);
      if Local_X_Found then
         Local_X_Value := To_String_Type (Ctx.Get_Value (Loc));
      end if;
      Root_Level_X_Found := Ctx.On_Command_Line (Top);
      if Root_Level_X_Found then
         Root_Level_X_Value := To_String_Type (Ctx.Get_Value (Top));
      end if;
   end Observe;

   procedure Root_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Root_Ran := True;
      Observe (Context);
   end Root_Handler;

   procedure Sub_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Sub_Ran := True;
      Observe (Context);
   end Sub_Handler;

   procedure Sub2_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Sub2_Ran := True;
      Observe (Context);
   end Sub2_Handler;

   procedure Other_Handler (Context : in out Ctx.Execution_Context) is
   begin
      Other_Ran := True;
      Observe (Context);
   end Other_Handler;

   function No_Handler_Ran return Boolean
   is (not Root_Ran and then not Sub_Ran and then not Sub2_Ran and then not Other_Ran);

   ---------------------------------------------------------------------------
   --  Fixtures
   ---------------------------------------------------------------------------

   function New_App return Root.Root_Command_Access is
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => "app", Description => "Occurrence fixture", Handler => Root_Handler'Access);
   begin
      Root.Set_Translation_Function (App, Spy_Translate'Access);
      return App;
   end New_App;

   function Add_Sub
     (App : Root.Root_Command_Access; Name : String; Handler : Aclida.CLI.Execution.Command_Handler := null)
      return Cmd.Command_Id
   is
      Sub : Cmd.Command := Cmd.Make_Command (Name, "sub-command");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Sub, Id, Handler);
      return Id;
   end Add_Sub;

   function Add_Nested
     (App       : Root.Root_Command_Access;
      Parent_Id : Cmd.Command_Id;
      Name      : String;
      Handler   : Aclida.CLI.Execution.Command_Handler := null) return Cmd.Command_Id
   is
      Sub : Cmd.Command := Cmd.Make_Command (Name, "nested sub-command");
      Id  : Cmd.Command_Id;
   begin
      Root.Add_Subcommand (App, Parent_Id, Sub, Id, Handler);
      return Id;
   end Add_Nested;

   function Argv (Line : String) return Native.Vector is
      V     : Native.Vector;
      First : Positive := Line'First;
   begin
      for I in Line'Range loop
         if Line (I) = ' ' then
            if I > First then
               Native.Append (V, Line (First .. I - 1));
            end if;
            First := I + 1;
         end if;
      end loop;
      if First <= Line'Last then
         Native.Append (V, Line (First .. Line'Last));
      end if;
      return V;
   end Argv;

   function Text_Argv (Line : String) return Str_Vec.Vector is
      V     : Str_Vec.Vector := Str_Vec.Empty_Vector (10);
      First : Positive := Line'First;
   begin
      for I in Line'Range loop
         if Line (I) = ' ' then
            if I > First then
               Str_Vec.Append (V, Line (First .. I - 1));
            end if;
            First := I + 1;
         end if;
      end loop;
      if First <= Line'Last then
         Str_Vec.Append (V, Line (First .. Line'Last));
      end if;
      return V;
   end Text_Argv;

   function New_Pos (Name : String) return Args.Argument_Access
   is (String_Args.Create_Argument (Name => Name, Description => "positional"));

   function New_Variadic_Pos (Name : String) return Args.Argument_Access
   is (String_Args.Create_Argument (Name => Name, Description => "variadic", Arity_In => Arity.Any_Count));

   function Values_Image (Arg : Args.Argument_Access) return String is
      Count : constant Natural := String_Args.Value_Count (Arg);
   begin
      if Count = 0 then
         return "";
      end if;
      declare
         Result : String_Type := To_String_Type (String_Args.Get_Value_At (Arg, 1));
      begin
         for I in 2 .. Count loop
            Result := Result & String'(", ") & String_Args.Get_Value_At (Arg, I);
         end loop;
         return To_Latin_1 (Result);
      end;
   end Values_Image;

   ---------------------------------------------------------------------------
   --  Parse-tree reads
   ---------------------------------------------------------------------------

   function First_Option_Value (Tree : AST.Parse_Tree; Name : String_Type) return String_Type is
   begin
      for I in AST.First_Index (Tree.Nodes) .. AST.Last_Index (Tree.Nodes) loop
         declare
            Node : constant AST.AST_Node := AST.Element (Tree.Nodes, I);
         begin
            if Node.Kind = AST.Node_Option and then Aclida_Parse_Support.Name_Text (Node.Option_Data) = Name then
               return Aclida_Parse_Support.Value_Text (Node.Option_Data);
            end if;
         end;
      end loop;
      return +"";
   end First_Option_Value;

   ---------------------------------------------------------------------------
   --  Environment helpers
   ---------------------------------------------------------------------------

   procedure Set_Env (Name : String; Value : String) is
   begin
      Ada.Environment_Variables.Set (Name, Value);
   end Set_Env;

   procedure Clear_Env (Name : String) is
   begin
      if Ada.Environment_Variables.Exists (Name) then
         Ada.Environment_Variables.Clear (Name);
      end if;
   end Clear_Env;

end Aclida_Occurrence_Test_Support;
