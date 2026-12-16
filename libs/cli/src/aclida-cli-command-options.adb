-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Options - Extended Option and Flag Support (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-CMD-002)
--    @relation(FUNC-CMD-010)
--    @relation(FUNC-PARSE-003)
--    @relation(FUNC-PARSE-008)
--    @relation(FUNC-PARSE-009)
--    @relation(FUNC-PARSE-011)
--    @relation(FUNC-PARSE-012)
--    @relation(FUNC-PARSE-013)

package body Aclida.CLI.Command.Options
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive prefix check: does Name start with Prefix (case-insensitively)?
   function Starts_With_CI (Name : String_Type; Prefix : String_Type) return Boolean is
   begin
      return Starts_With (Simple_To_Lower (Name), Simple_To_Lower (Prefix));
   end Starts_With_CI;

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String_Type) return Boolean is
   begin
      return Simple_To_Lower (Left) = Simple_To_Lower (Right);
   end Equal_Case_Insensitive;

   --  The octets of a text, with lower bound 1
   function Text_Octets (Text : String_Type) return String
   with Post => Text_Octets'Result'First = 1 and then Text_Octets'Result = To_UTF_8 (Text)
   is
   begin
      return To_UTF_8 (Text);
   end Text_Octets;

   package body Option_Values is

      function Text (Item : Stored_Value) return Aclida.UTF_8.UTF_8_String
      is (Aclida.UTF_8_Storage.Value (Item.Text_Value));

      function Raw (Item : Stored_Value) return String
      is (Text_Octets (Item.Raw_Value));

      function Make (Value : Aclida.UTF_8.UTF_8_String; Octets : String) return Stored_Value
      is (Stored_Value'(Text_Value => Aclida.UTF_8_Storage.To_Stored (Value), Raw_Value => To_String_Type (Octets)));

      function Equal (Left, Right : Stored_Value) return Boolean
      is (Text (Left) = Text (Right) and then Raw (Left) = Raw (Right));

   end Option_Values;

   --  Create empty option with defaults
   function Empty_Option return Extended_Option
   with Post => Stored_Value_Vectors.Length (Empty_Option'Result.Values) = 0
   is
   begin
      return
        (Short_Name        => No_Short,
         Long_Name         => Empty_String,
         Short_Aliases     => Alias_Vectors.Empty_Vector (Max_Option_Aliases),
         Long_Aliases      => Option_Alias_Vectors.Empty_Vector (Max_Option_Aliases),
         Kind              => Flag_Standard,
         Visibility        => Visible,
         Scope             => Scope_Local,
         Value_Arity       => Arity.Optional,
         Default_Value     => Empty_String,
         Description       => Empty_String,
         Deprecated_Msg    => Empty_String,
         Is_Present        => False,
         Is_Negated        => False,
         Values            => Stored_Value_Vectors.Empty_Vector (Max_Stored_Values),
         Origin_Command_Id => No_Command,
         Occurrence        => Vs.Absent,
         Is_Continuation   => False);
   end Empty_Option;

   ---------------------------------------------------------------------------
   --  Extended Option Constructors
   ---------------------------------------------------------------------------

   function Make_Flag
     (Short       : Character_Type;
      Long        : String_Type := Empty_String;
      Description : String_Type := Empty_String;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Kind := Flag_Standard;
      Opt.Visibility := Visibility;
      Opt.Scope := Scope;
      Opt.Description := Description;
      Opt.Value_Arity := Arity.At_Most (0);  --  Flags take no values
      return Opt;
   end Make_Flag;

   function Make_Negatable_Flag
     (Short       : Character_Type;
      Long        : String_Type := Empty_String;
      Description : String_Type := Empty_String;
      Default     : Boolean := False;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Visibility := Visibility;
      Opt.Scope := Scope;
      Opt.Description := Description;
      Opt.Value_Arity := Arity.At_Most (0);
      --  Store default as "true" or "false"
      if Default then
         Opt.Default_Value := To_String_Type ("true");
      else
         Opt.Default_Value := To_String_Type ("false");
      end if;
      Opt.Kind := Flag_Negatable;
      return Opt;
   end Make_Negatable_Flag;

   function Make_Version_Flag
     (Short       : Character_Type := 'V';
      Long        : String_Type := To_String_Type ("version");
      Description : String_Type := To_String_Type ("Display version information")) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Kind := Flag_Version;
      Opt.Visibility := Visible;
      Opt.Scope := Scope_Global;  --  Version is always global
      Opt.Description := Description;
      Opt.Value_Arity := Arity.At_Most (0);
      return Opt;
   end Make_Version_Flag;

   function Make_Help_Flag
     (Short       : Character_Type := 'h';
      Long        : String_Type := To_String_Type ("help");
      Description : String_Type := To_String_Type ("Display help information")) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Kind := Flag_Help;
      Opt.Visibility := Visible;
      Opt.Scope := Scope_Global;  --  Help is always global
      Opt.Description := Description;
      Opt.Value_Arity := Arity.At_Most (0);
      return Opt;
   end Make_Help_Flag;

   function Make_Option
     (Short       : Character_Type;
      Long        : String_Type := Empty_String;
      Description : String_Type := Empty_String;
      Default     : String_Type := Empty_String;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Kind := Option_Single;
      Opt.Visibility := Visibility;
      Opt.Scope := Scope;
      Opt.Description := Description;
      Opt.Default_Value := Default;
      Opt.Value_Arity := Arity.Required;  --  Single required value
      return Opt;
   end Make_Option;

   function Make_Long_Option
     (Long        : String_Type;
      Description : String_Type := Empty_String;
      Default     : String_Type := Empty_String;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := No_Short;
      Opt.Long_Name := Long;
      Opt.Kind := Option_Single;
      Opt.Visibility := Visibility;
      Opt.Scope := Scope;
      Opt.Description := Description;
      Opt.Default_Value := Default;
      Opt.Value_Arity := Arity.Required;
      return Opt;
   end Make_Long_Option;

   function Make_Multi_Option
     (Short       : Character_Type;
      Long        : String_Type := Empty_String;
      Description : String_Type := Empty_String;
      Value_Arity : Arity.Option_Arity := Arity.One_Plus;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name := Short;
      Opt.Long_Name := Long;
      Opt.Kind := Option_Multiple;
      Opt.Visibility := Visibility;
      Opt.Scope := Scope;
      Opt.Description := Description;
      Opt.Value_Arity := Arity.Arity (Value_Arity);
      return Opt;
   end Make_Multi_Option;

   ---------------------------------------------------------------------------
   --  Option Modification
   ---------------------------------------------------------------------------

   procedure Add_Long_Alias (Opt : in out Extended_Option; Alias : String_Type) is
   begin
      Option_Alias_Vectors.Append (Opt.Long_Aliases, Alias);
   end Add_Long_Alias;

   procedure Add_Short_Alias (Opt : in out Extended_Option; Alias : Character_Type) is
   begin
      --  Store as single-character string in Alias_Vector
      Alias_Vectors.Append (Opt.Short_Aliases, From_Character (Alias));
   end Add_Short_Alias;

   procedure Set_Deprecated (Opt : in out Extended_Option; Message : String_Type) is
   begin
      Opt.Visibility := Deprecated;
      Opt.Deprecated_Msg := Message;
   end Set_Deprecated;

   procedure Set_Visibility (Opt : in out Extended_Option; Visibility : Option_Visibility) is
   begin
      Opt.Visibility := Visibility;
   end Set_Visibility;

   procedure Set_Scope (Opt : in out Extended_Option; Scope : Option_Scope) is
   begin
      Opt.Scope := Scope;
   end Set_Scope;

   ---------------------------------------------------------------------------
   --  Option Name Matching
   ---------------------------------------------------------------------------

   function Matches_Short (Opt : Extended_Option; Name : Character_Type) return Boolean is
   begin
      --  Check primary short name
      if Opt.Short_Name = Name then
         return True;
      end if;

      --  Check short aliases
      for I in 1 .. Natural (Alias_Vectors.Length (Opt.Short_Aliases)) loop
         declare
            Alias_Str : constant String_Type := Alias_Vectors.Element (Opt.Short_Aliases, I);
         begin
            if Length (Alias_Str) > 0 and then Element (Alias_Str, 1) = Name then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Matches_Short;

   function Matches_Long (Opt : Extended_Option; Name : String_Type) return Boolean is
   begin
      --  Short-only option never matches a long name
      if Is_Empty (Opt.Long_Name) then
         return False;
      end if;

      --  Check primary long name
      if Equal_Case_Insensitive (Opt.Long_Name, Name) then
         return True;
      end if;

      --  Check long aliases
      for I in 1 .. Natural (Option_Alias_Vectors.Length (Opt.Long_Aliases)) loop
         if Equal_Case_Insensitive (Option_Alias_Vectors.Element (Opt.Long_Aliases, I), Name) then
            return True;
         end if;
      end loop;

      return False;
   end Matches_Long;

   function Matches_Negated (Opt : Extended_Option; Name : String_Type) return Boolean is
   begin
      --  Only negatable flags have negated form
      if Opt.Kind /= Flag_Negatable then
         return False;
      end if;

      --  Check if name is "no-" + long name
      if Starts_With_CI (Name, To_String_Type ("no-")) and then Length (Name) > 3 then
         declare
            Base_Name : constant String_Type := Slice (Name, 4, Length (Name));
         begin
            return Matches_Long (Opt, Base_Name);
         end;
      end if;

      return False;
   end Matches_Negated;

   function Matches_Any (Opt : Extended_Option; Name : String_Type) return Boolean is
   begin
      --  Check single-character as short option, or as a one-character long
      --  name ("--x", FUNC-PARSE-027 AC9)
      if Length (Name) = 1 then
         return Matches_Short (Opt, Element (Name, 1)) or else Matches_Long (Opt, Name);
      end if;

      --  Check long option or negated form
      return Matches_Long (Opt, Name) or else Matches_Negated (Opt, Name);
   end Matches_Any;

   ---------------------------------------------------------------------------
   --  Option Value State
   ---------------------------------------------------------------------------

   function Get_Flag_Value (Opt : Extended_Option) return Boolean is
   begin
      if Opt.Kind = Flag_Negatable then
         if Opt.Is_Present then
            return not Opt.Is_Negated;
         else
            --  Return default value
            return Opt.Default_Value = To_String_Type ("true");
         end if;
      else
         --  Standard flag: present = true
         return Opt.Is_Present;
      end if;
   end Get_Flag_Value;

   function Get_Value (Opt : Extended_Option) return String_Type is
   begin
      if Value_Count (Opt) > 0 then
         return Get_Value_At (Opt, 1);
      else
         return Opt.Default_Value;
      end if;
   end Get_Value;

   function Get_Raw_Value (Opt : Extended_Option) return String is
   begin
      if Value_Count (Opt) > 0 then
         return Get_Raw_Value_At (Opt, 1);
      else
         return Text_Octets (Opt.Default_Value);
      end if;
   end Get_Raw_Value;

   ---------------------------------------------------------------------------
   --  Option Value Modification
   ---------------------------------------------------------------------------

   procedure Set_Present (Opt : in out Extended_Option) is
   begin
      Opt.Is_Present := True;
   end Set_Present;

   procedure Set_Negated (Opt : in out Extended_Option) is
   begin
      Opt.Is_Present := True;
      Opt.Is_Negated := True;
   end Set_Negated;

   procedure Add_Value (Opt : in out Extended_Option; Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Opt.Is_Present := True;
      Stored_Value_Vectors.Append (Opt.Values, Option_Values.Make (Value, Value));
   end Add_Value;

   procedure Clear_State (Opt : in out Extended_Option) is
   begin
      Opt.Is_Present := False;
      Opt.Is_Negated := False;
      Opt.Values := Stored_Value_Vectors.Empty_Vector (Max_Stored_Values);
      Opt.Occurrence := Vs.Absent;
      Opt.Is_Continuation := False;
   end Clear_State;

   ---------------------------------------------------------------------------
   --  Recorded Occurrences (ADR-0043 D2, D13, D14)
   ---------------------------------------------------------------------------

   function Classify_Occurrence (Is_Flag_Node, Has_Token : Boolean; Token : String_Type) return Vs.Value_State is
   begin
      if Is_Flag_Node then
         return Vs.Given;
      elsif not Has_Token then
         return Vs.Bare;
      elsif Length (Token) = 0 then
         return Vs.Empty;
      else
         return Vs.Given;
      end if;
   end Classify_Occurrence;

   function Make_Occurrence
     (Short           : Character_Type;
      Long            : String_Type;
      Is_Flag_Node    : Boolean;
      State           : Vs.Value_State;
      Has_Value       : Boolean;
      Value           : Aclida.UTF_8.UTF_8_String;
      Raw             : String;
      Origin_Id       : Command_Id_Extended;
      Is_Continuation : Boolean;
      Is_Negated      : Boolean) return Recorded_Option
   is
      Negated : constant Boolean := Is_Flag_Node and then Is_Negated;
      Result  : Extended_Option :=
        (if Is_Flag_Node then Make_Flag (Short => Short, Long => Long) else Make_Option (Short => Short, Long => Long));
   begin
      if Negated then
         --  The negatable flag of Make_Negatable_Flag, built from Make_Flag so that the empty value vector
         --  its postcondition states stays known here (Recorded_Option predicate)
         Result.Kind := Flag_Negatable;
         Result.Default_Value := To_String_Type ("false");
      end if;
      Result.Is_Present := True;
      Result.Is_Negated := Negated;
      if not Is_Flag_Node and then Has_Value then
         Stored_Value_Vectors.Append (Result.Values, Option_Values.Make (Value, Raw));
      end if;
      Result.Origin_Command_Id := Origin_Id;
      Result.Occurrence := State;
      Result.Is_Continuation := Is_Continuation;
      return Result;
   end Make_Occurrence;

   ---------------------------------------------------------------------------
   --  Option Collection Operations
   ---------------------------------------------------------------------------

   function Find_By_Short (Opts : Extended_Option_Vector; Name : Character_Type) return Natural is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Short (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Short;

   function Find_By_Long (Opts : Extended_Option_Vector; Name : String_Type) return Natural is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Long (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Long;

   function Find_By_Name (Opts : Extended_Option_Vector; Name : String_Type) return Natural is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Any (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Name;

   function Get_Global_Options (Opts : Extended_Option_Vector) return Extended_Option_Vector is
      Result : Extended_Option_Vector (Max_Extended_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         declare
            Opt : constant Extended_Option := Extended_Option_Vectors.Element (Opts, I);
         begin
            if Opt.Scope = Scope_Global then
               Extended_Option_Vectors.Append (Result, Opt);
            end if;
         end;
      end loop;
      return Result;
   end Get_Global_Options;

   function Get_Visible_Options (Opts : Extended_Option_Vector) return Extended_Option_Vector is
      Result : Extended_Option_Vector (Max_Extended_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         declare
            Opt : constant Extended_Option := Extended_Option_Vectors.Element (Opts, I);
         begin
            if Opt.Visibility in Visible | Deprecated then
               Extended_Option_Vectors.Append (Result, Opt);
            end if;
         end;
      end loop;
      return Result;
   end Get_Visible_Options;

   ---------------------------------------------------------------------------
   --  Hierarchical Option Access
   ---------------------------------------------------------------------------

   function Get_Local_Option (Options : Extended_Option_Vector; Name : String_Type) return Option_Lookup_Result is
      Index : constant Natural := Find_By_Name (Options, Name);
   begin
      if Index > 0 then
         return
           (Found     => True,
            Option    => Extended_Option_Vectors.Element (Options, Index),
            Source_Id => No_Command);  --  Local lookup, no command ID

      else
         return No_Option_Found;
      end if;
   end Get_Local_Option;

   function Get_Option
     (Registry : Command_Registry; Cmd_Id : Command_Id; Name : String_Type; Options : Extended_Option_Vector)
      return Option_Lookup_Result
   is
      pragma Unreferenced (Registry, Cmd_Id);
      --  For now, just check local options
      --  Full hierarchical search would require per-command option storage
   begin
      return Get_Local_Option (Options, Name);
   end Get_Option;

   function Get_Parent_Option
     (Registry : Command_Registry; Cmd_Id : Command_Id; Name : String_Type; Options : Extended_Option_Vector)
      return Option_Lookup_Result
   is
      pragma Unreferenced (Registry, Cmd_Id, Name, Options);
   begin
      --  Would require per-command option storage to implement fully
      return No_Option_Found;
   end Get_Parent_Option;

   function Get_Root_Option
     (Registry : Command_Registry; Name : String_Type; Options : Extended_Option_Vector) return Option_Lookup_Result
   is
      pragma Unreferenced (Registry);
   begin
      --  For now, just search the provided options vector
      return Get_Local_Option (Options, Name);
   end Get_Root_Option;

   function Get_Option_Chain
     (Registry : Command_Registry; Cmd_Id : Command_Id; Name : String_Type; Options : Extended_Option_Vector)
      return Value_Vector
   is
      pragma Unreferenced (Registry, Cmd_Id);
      Result : Value_Vector (Max_Stored_Values);
      Index  : constant Natural := Find_By_Name (Options, Name);
   begin
      if Index > 0 then
         declare
            Opt : constant Extended_Option := Extended_Option_Vectors.Element (Options, Index);
         begin
            --  Copy all values from the option
            for I in 1 .. Value_Count (Opt) loop
               Value_Vectors.Append (Result, Get_Value_At (Opt, I));
            end loop;
         end;
      end if;
      return Result;
   end Get_Option_Chain;

   ---------------------------------------------------------------------------
   --  Conversion to Basic Option_Def
   ---------------------------------------------------------------------------

   function To_Basic_Option (Opt : Extended_Option) return Par.Option_Def is
   begin
      return
        Par.Def_Option
          (Short          => Opt.Short_Name,
           Long           => Opt.Long_Name,
           Requires_Value => not Is_Flag (Opt),
           Description    => Opt.Description);
   end To_Basic_Option;

   function To_Basic_Options (Opts : Extended_Option_Vector) return Par.Option_Vector is
      Result : Par.Option_Vector (Par.Max_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         Par.Option_Vectors.Append (Result, To_Basic_Option (Extended_Option_Vectors.Element (Opts, I)));
      end loop;
      return Result;
   end To_Basic_Options;

end Aclida.CLI.Command.Options;
