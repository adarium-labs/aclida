-------------------------------------------------------------------------------
--  Aclida.CLI.Command.Options - Extended Option and Flag Support (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;

package body Aclida.CLI.Command.Options with SPARK_Mode is

   use type Ops.Unbounded_String;

   ---------------------------------------------------------------------------
   --  Helper Functions
   ---------------------------------------------------------------------------

   --  Case-insensitive string comparison
   function Equal_Case_Insensitive (Left, Right : String) return Boolean is
   begin
      if Left'Length /= Right'Length then
         return False;
      end if;

      for I in Left'Range loop
         if Ada.Characters.Handling.To_Lower (Left (I)) /=
            Ada.Characters.Handling.To_Lower
              (Right (Right'First + (I - Left'First)))
         then
            return False;
         end if;
      end loop;

      return True;
   end Equal_Case_Insensitive;

   --  Check if string starts with prefix (case-insensitive)
   function Starts_With (S : String; Prefix : String) return Boolean is
   begin
      if S'Length < Prefix'Length then
         return False;
      end if;
      return Equal_Case_Insensitive
        (S (S'First .. S'First + Prefix'Length - 1), Prefix);
   end Starts_With;

   --  Create empty option with defaults
   function Empty_Option return Extended_Option is
   begin
      return
        (Short_Name     => No_Short,
         Long_Name      => Ops.Null_Unbounded_String,
         Short_Aliases  => Alias_Vectors.Empty_Vector (Max_Option_Aliases),
         Long_Aliases   => Option_Alias_Vectors.Empty_Vector (Max_Option_Aliases),
         Kind           => Flag_Standard,
         Visibility     => Visible,
         Scope          => Scope_Local,
         Value_Arity    => Arity.Optional,
         Default_Value  => Ops.Null_Unbounded_String,
         Description    => Ops.Null_Unbounded_String,
         Deprecated_Msg => Ops.Null_Unbounded_String,
         Is_Present     => False,
         Is_Negated     => False,
         Values         => Value_Vectors.Empty_Vector (Max_Stored_Values));
   end Empty_Option;

   ---------------------------------------------------------------------------
   --  Extended Option Constructors
   ---------------------------------------------------------------------------

   function Make_Flag
     (Short       : Character;
      Long        : String;
      Description : String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name  := Short;
      Opt.Long_Name   := Ops.To_Unbounded_String (Long);
      Opt.Kind        := Flag_Standard;
      Opt.Visibility  := Visibility;
      Opt.Scope       := Scope;
      Opt.Description := Ops.To_Unbounded_String (Description);
      Opt.Value_Arity := Arity.At_Most (0);  --  Flags take no values
      return Opt;
   end Make_Flag;

   function Make_Negatable_Flag
     (Short       : Character;
      Long        : String;
      Description : String := "";
      Default     : Boolean := False;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name  := Short;
      Opt.Long_Name   := Ops.To_Unbounded_String (Long);
      Opt.Kind        := Flag_Negatable;
      Opt.Visibility  := Visibility;
      Opt.Scope       := Scope;
      Opt.Description := Ops.To_Unbounded_String (Description);
      Opt.Value_Arity := Arity.At_Most (0);
      --  Store default as "true" or "false"
      if Default then
         Opt.Default_Value := Ops.To_Unbounded_String ("true");
      else
         Opt.Default_Value := Ops.To_Unbounded_String ("false");
      end if;
      return Opt;
   end Make_Negatable_Flag;

   function Make_Version_Flag
     (Short       : Character := 'V';
      Long        : String := "version";
      Description : String := "Display version information") return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name  := Short;
      Opt.Long_Name   := Ops.To_Unbounded_String (Long);
      Opt.Kind        := Flag_Version;
      Opt.Visibility  := Visible;
      Opt.Scope       := Scope_Global;  --  Version is always global
      Opt.Description := Ops.To_Unbounded_String (Description);
      Opt.Value_Arity := Arity.At_Most (0);
      return Opt;
   end Make_Version_Flag;

   function Make_Help_Flag
     (Short       : Character := 'h';
      Long        : String := "help";
      Description : String := "Display help information") return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name  := Short;
      Opt.Long_Name   := Ops.To_Unbounded_String (Long);
      Opt.Kind        := Flag_Help;
      Opt.Visibility  := Visible;
      Opt.Scope       := Scope_Global;  --  Help is always global
      Opt.Description := Ops.To_Unbounded_String (Description);
      Opt.Value_Arity := Arity.At_Most (0);
      return Opt;
   end Make_Help_Flag;

   function Make_Option
     (Short       : Character;
      Long        : String;
      Description : String := "";
      Default     : String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name    := Short;
      Opt.Long_Name     := Ops.To_Unbounded_String (Long);
      Opt.Kind          := Option_Single;
      Opt.Visibility    := Visibility;
      Opt.Scope         := Scope;
      Opt.Description   := Ops.To_Unbounded_String (Description);
      Opt.Default_Value := Ops.To_Unbounded_String (Default);
      Opt.Value_Arity   := Arity.Required;  --  Single required value
      return Opt;
   end Make_Option;

   function Make_Long_Option
     (Long        : String;
      Description : String := "";
      Default     : String := "";
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name    := No_Short;
      Opt.Long_Name     := Ops.To_Unbounded_String (Long);
      Opt.Kind          := Option_Single;
      Opt.Visibility    := Visibility;
      Opt.Scope         := Scope;
      Opt.Description   := Ops.To_Unbounded_String (Description);
      Opt.Default_Value := Ops.To_Unbounded_String (Default);
      Opt.Value_Arity   := Arity.Required;
      return Opt;
   end Make_Long_Option;

   function Make_Multi_Option
     (Short       : Character;
      Long        : String;
      Description : String := "";
      Value_Arity : Arity.Arity := Arity.One_Plus;
      Scope       : Option_Scope := Scope_Local;
      Visibility  : Option_Visibility := Visible) return Extended_Option
   is
      Opt : Extended_Option := Empty_Option;
   begin
      Opt.Short_Name  := Short;
      Opt.Long_Name   := Ops.To_Unbounded_String (Long);
      Opt.Kind        := Option_Multiple;
      Opt.Visibility  := Visibility;
      Opt.Scope       := Scope;
      Opt.Description := Ops.To_Unbounded_String (Description);
      Opt.Value_Arity := Value_Arity;
      return Opt;
   end Make_Multi_Option;

   ---------------------------------------------------------------------------
   --  Option Modification
   ---------------------------------------------------------------------------

   procedure Add_Long_Alias
     (Opt   : in out Extended_Option;
      Alias : String)
   is
   begin
      Option_Alias_Vectors.Append
        (Opt.Long_Aliases, Ops.To_Unbounded_String (Alias));
   end Add_Long_Alias;

   procedure Add_Short_Alias
     (Opt   : in out Extended_Option;
      Alias : Character)
   is
   begin
      --  Store as single-character string in Alias_Vector
      Alias_Vectors.Append
        (Opt.Short_Aliases, Ops.To_Unbounded_String ((1 => Alias)));
   end Add_Short_Alias;

   procedure Set_Deprecated
     (Opt     : in out Extended_Option;
      Message : String)
   is
   begin
      Opt.Visibility := Deprecated;
      Opt.Deprecated_Msg := Ops.To_Unbounded_String (Message);
   end Set_Deprecated;

   procedure Set_Visibility
     (Opt        : in out Extended_Option;
      Visibility : Option_Visibility)
   is
   begin
      Opt.Visibility := Visibility;
   end Set_Visibility;

   procedure Set_Scope
     (Opt   : in out Extended_Option;
      Scope : Option_Scope)
   is
   begin
      Opt.Scope := Scope;
   end Set_Scope;

   ---------------------------------------------------------------------------
   --  Option Name Matching
   ---------------------------------------------------------------------------

   function Matches_Short (Opt : Extended_Option; Name : Character) return Boolean
   is
   begin
      --  Check primary short name
      if Opt.Short_Name = Name then
         return True;
      end if;

      --  Check short aliases
      for I in 1 .. Natural (Alias_Vectors.Length (Opt.Short_Aliases)) loop
         declare
            Alias_Str : constant String :=
              Ops.To_String (Alias_Vectors.Element (Opt.Short_Aliases, I));
         begin
            if Alias_Str'Length > 0 and then Alias_Str (Alias_Str'First) = Name then
               return True;
            end if;
         end;
      end loop;

      return False;
   end Matches_Short;

   function Matches_Long (Opt : Extended_Option; Name : String) return Boolean
   is
   begin
      --  Check primary long name
      if Equal_Case_Insensitive (Ops.To_String (Opt.Long_Name), Name) then
         return True;
      end if;

      --  Check long aliases
      for I in 1 .. Natural (Option_Alias_Vectors.Length (Opt.Long_Aliases)) loop
         if Equal_Case_Insensitive
              (Ops.To_String (Option_Alias_Vectors.Element (Opt.Long_Aliases, I)),
               Name)
         then
            return True;
         end if;
      end loop;

      return False;
   end Matches_Long;

   function Matches_Negated (Opt : Extended_Option; Name : String) return Boolean
   is
   begin
      --  Only negatable flags have negated form
      if Opt.Kind /= Flag_Negatable then
         return False;
      end if;

      --  Check if name is "no-" + long name
      if Starts_With (Name, "no-") and then Name'Length > 3 then
         declare
            Base_Name : constant String :=
              Name (Name'First + 3 .. Name'Last);
         begin
            return Matches_Long (Opt, Base_Name);
         end;
      end if;

      return False;
   end Matches_Negated;

   function Matches_Any
     (Opt  : Extended_Option;
      Name : String) return Boolean
   is
   begin
      --  Check single-character as short option
      if Name'Length = 1 then
         return Matches_Short (Opt, Name (Name'First));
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
            return Ops.To_String (Opt.Default_Value) = "true";
         end if;
      else
         --  Standard flag: present = true
         return Opt.Is_Present;
      end if;
   end Get_Flag_Value;

   function Get_Value (Opt : Extended_Option) return String is
   begin
      if Value_Vectors.Length (Opt.Values) > 0 then
         return Ops.To_String (Value_Vectors.Element (Opt.Values, 1));
      else
         return Ops.To_String (Opt.Default_Value);
      end if;
   end Get_Value;

   function Get_Value_At
     (Opt : Extended_Option; Index : Positive) return String
   is
   begin
      return Ops.To_String (Value_Vectors.Element (Opt.Values, Index));
   end Get_Value_At;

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

   procedure Add_Value
     (Opt   : in out Extended_Option;
      Value : String)
   is
   begin
      Opt.Is_Present := True;
      Value_Vectors.Append (Opt.Values, Ops.To_Unbounded_String (Value));
   end Add_Value;

   procedure Clear_State (Opt : in out Extended_Option) is
   begin
      Opt.Is_Present := False;
      Opt.Is_Negated := False;
      Opt.Values := Value_Vectors.Empty_Vector (Max_Stored_Values);
   end Clear_State;

   ---------------------------------------------------------------------------
   --  Extended Option Equality
   ---------------------------------------------------------------------------

   function Extended_Options_Equal
     (Left, Right : Extended_Option) return Boolean
   is
   begin
      return Left.Long_Name = Right.Long_Name;
   end Extended_Options_Equal;

   ---------------------------------------------------------------------------
   --  Option Collection Operations
   ---------------------------------------------------------------------------

   function Find_By_Short
     (Opts : Extended_Option_Vector;
      Name : Character) return Natural
   is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Short (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Short;

   function Find_By_Long
     (Opts : Extended_Option_Vector;
      Name : String) return Natural
   is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Long (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Long;

   function Find_By_Name
     (Opts : Extended_Option_Vector;
      Name : String) return Natural
   is
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         if Matches_Any (Extended_Option_Vectors.Element (Opts, I), Name) then
            return I;
         end if;
      end loop;
      return 0;
   end Find_By_Name;

   function Get_Global_Options
     (Opts : Extended_Option_Vector) return Extended_Option_Vector
   is
      Result : Extended_Option_Vector (Max_Extended_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         declare
            Opt : constant Extended_Option :=
              Extended_Option_Vectors.Element (Opts, I);
         begin
            if Opt.Scope = Scope_Global then
               Extended_Option_Vectors.Append (Result, Opt);
            end if;
         end;
      end loop;
      return Result;
   end Get_Global_Options;

   function Get_Visible_Options
     (Opts : Extended_Option_Vector) return Extended_Option_Vector
   is
      Result : Extended_Option_Vector (Max_Extended_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         declare
            Opt : constant Extended_Option :=
              Extended_Option_Vectors.Element (Opts, I);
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

   function Get_Local_Option
     (Options : Extended_Option_Vector;
      Name    : String) return Option_Lookup_Result
   is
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
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : String;
      Options  : Extended_Option_Vector) return Option_Lookup_Result
   is
      pragma Unreferenced (Registry, Cmd_Id);
      --  For now, just check local options
      --  Full hierarchical search would require per-command option storage
   begin
      return Get_Local_Option (Options, Name);
   end Get_Option;

   function Get_Parent_Option
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : String;
      Options  : Extended_Option_Vector) return Option_Lookup_Result
   is
      pragma Unreferenced (Registry, Cmd_Id, Name, Options);
   begin
      --  Would require per-command option storage to implement fully
      return No_Option_Found;
   end Get_Parent_Option;

   function Get_Root_Option
     (Registry : Command_Registry;
      Name     : String;
      Options  : Extended_Option_Vector) return Option_Lookup_Result
   is
      pragma Unreferenced (Registry);
   begin
      --  For now, just search the provided options vector
      return Get_Local_Option (Options, Name);
   end Get_Root_Option;

   function Get_Option_Chain
     (Registry : Command_Registry;
      Cmd_Id   : Command_Id;
      Name     : String;
      Options  : Extended_Option_Vector) return Value_Vector
   is
      pragma Unreferenced (Registry, Cmd_Id);
      Result : Value_Vector (Max_Stored_Values);
      Index  : constant Natural := Find_By_Name (Options, Name);
   begin
      if Index > 0 then
         declare
            Opt : constant Extended_Option :=
              Extended_Option_Vectors.Element (Options, Index);
         begin
            --  Copy all values from the option
            for I in 1 .. Value_Count (Opt) loop
               Value_Vectors.Append
                 (Result, Value_Vectors.Element (Opt.Values, I));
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
      return Par.Def_Option
        (Short          => Opt.Short_Name,
         Long           => Ops.To_String (Opt.Long_Name),
         Requires_Value => not Is_Flag (Opt),
         Description    => Ops.To_String (Opt.Description));
   end To_Basic_Option;

   function To_Basic_Options
     (Opts : Extended_Option_Vector) return Par.Option_Vector
   is
      Result : Par.Option_Vector (Par.Max_Options);
   begin
      for I in 1 .. Natural (Extended_Option_Vectors.Length (Opts)) loop
         Par.Option_Vectors.Append
           (Result,
            To_Basic_Option (Extended_Option_Vectors.Element (Opts, I)));
      end loop;
      return Result;
   end To_Basic_Options;

end Aclida.CLI.Command.Options;
