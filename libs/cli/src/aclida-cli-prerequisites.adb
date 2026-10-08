-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Command;
with Aclida.CLI.Context;
with Aclida.CLI.I18n.Call_Sites;
with String_Types.Directories;
use type String_Types.Directories.File_Kind;
with String_Types.Environment;

package body Aclida.CLI.Prerequisites
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean is
   begin
      return Left.Kind = Right.Kind and then Left.Failure_Message = Right.Failure_Message;
   end Prerequisites_Equal;

   function Require_Metadata (Key : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Metadata_Key_Present, Failure_Message => Message, Metadata_Presence_Key => Key);
   end Require_Metadata;

   function Require_Metadata_Value
     (Key : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                  => Metadata_Key_Equals,
         Failure_Message       => Message,
         Metadata_Equals_Key   => Key,
         Metadata_Equals_Value => Expected_Value);
   end Require_Metadata_Value;

   function Require_File (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return (Kind => File_Exists, Failure_Message => Message, Path => Path);
   end Require_File;

   function Require_Directory (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition
   is
   begin
      return (Kind => Directory_Exists, Failure_Message => Message, Path => Path);
   end Require_Directory;

   function Require_Environment
     (Variable_Name : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition is
   begin
      return
        (Kind => Environment_Variable_Present, Failure_Message => Message, Environment_Presence_Name => Variable_Name);
   end Require_Environment;

   function Require_Environment_Value
     (Variable_Name : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition is
   begin
      return
        (Kind                     => Environment_Variable_Equals,
         Failure_Message          => Message,
         Environment_Equals_Name  => Variable_Name,
         Environment_Equals_Value => Expected_Value);
   end Require_Environment_Value;

   function Require_Predicate
     (Predicate        : not null Predicate_Function;
      Predicate_Name   : String_Type := Empty_String;
      Message          : String_Type := Empty_String;
      Spark_Compatible : Boolean := False) return Prerequisite_Definition is
   begin
      return
        (Kind             => Custom_Predicate,
         Failure_Message  => Message,
         Predicate        => Predicate,
         Predicate_Name   => Predicate_Name,
         Spark_Compatible => Spark_Compatible);
   end Require_Predicate;

   function Path_Matches (Path : String_Type; Expect_Directory : Boolean) return Boolean is
   begin
      if not String_Types.Directories.Exists (Path) then
         return False;
      end if;

      if Expect_Directory then
         return String_Types.Directories.Kind (Path) = String_Types.Directories.Directory;
      end if;

      return String_Types.Directories.Kind (Path) = String_Types.Directories.Ordinary_File;
   exception
      when others =>
         return False;
   end Path_Matches;

   function Environment_Present (Variable_Name : String_Type) return Boolean is
   begin
      return String_Types.Environment.Env_Exists (Variable_Name);
   exception
      when others =>
         return False;
   end Environment_Present;

   function Environment_Equals (Variable_Name, Expected_Value : String_Type) return Boolean is
   begin
      return
        String_Types.Environment.Env_Exists (Variable_Name)
        and then String_Types.Environment.Get_Env (Variable_Name) = Expected_Value;
   exception
      when others =>
         return False;
   end Environment_Equals;

   function Default_Message (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return String_Type is
      Command_Name : constant String_Type := Cmd.Get_Name (Command_Definition);

      --  I18N-LOCALIZATION (§4.6.O, D4): the requirement templates travel
      --  (command name, requirement) in that fixed order; the structural
      --  "command " prefix stays OUTSIDE the template slots (untranslated
      --  structural text, like identifiers).  The value-comparing kinds
      --  carry the expected value as a third slot -- a translator must be
      --  able to see (and tell apart) both the checked requirement and the
      --  value it is compared against.  With no callback the Default
      --  composition below is returned byte-identical (FUNC-I18N-003).
      --  The literal msgid is written at each seam call (FUNC-I18N-006:
      --  static, source-extractable).
   begin
      case Item.Kind is
         when Metadata_Key_Present         =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the metadata key '{1}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Metadata_Presence_Key],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the metadata key '")
                   & Item.Metadata_Presence_Key
                   & To_String_Type ("'"));

         when Metadata_Key_Equals          =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the metadata '{1}' = '{2}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Metadata_Equals_Key, Item.Metadata_Equals_Value],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the metadata '")
                   & Item.Metadata_Equals_Key
                   & To_String_Type ("' = '")
                   & Item.Metadata_Equals_Value
                   & To_String_Type ("'"));

         when File_Exists                  =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the file '{1}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Path],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the file '")
                   & Item.Path
                   & To_String_Type ("'"));

         when Directory_Exists             =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the directory '{1}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Path],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the directory '")
                   & Item.Path
                   & To_String_Type ("'"));

         when Environment_Variable_Present =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the environment variable '{1}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Environment_Presence_Name],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the environment variable '")
                   & Item.Environment_Presence_Name
                   & To_String_Type ("'"));

         when Environment_Variable_Equals  =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' requires the environment variable '{1}' = '{2}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Environment_Equals_Name, Item.Environment_Equals_Value],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' requires the environment variable '")
                   & Item.Environment_Equals_Name
                   & To_String_Type ("' = '")
                   & Item.Environment_Equals_Value
                   & To_String_Type ("'"));

         when Custom_Predicate             =>
            return
              I18n_Calls.Tr_Template
                (Msgid   => "the command '{0}' failed the prerequisite '{1}'",
                 Ctxt    => "error",
                 Params  => [Command_Name, Item.Predicate_Name],
                 Default =>
                   To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' failed the prerequisite '")
                   & Item.Predicate_Name
                   & To_String_Type ("'"));
      end case;
   end Default_Message;

   function Failure_Message (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return String_Type is
   begin
      if Is_Empty (Item.Failure_Message) then
         return Default_Message (Command_Definition, Item);
      end if;

      return Item.Failure_Message;
   end Failure_Message;

   function Is_Satisfied (Item : Prerequisite_Definition; Context : Ctx.Execution_Context) return Boolean is
   begin
      case Item.Kind is
         when Metadata_Key_Present         =>
            return Ctx.Has_Metadata (Context, Item.Metadata_Presence_Key);

         when Metadata_Key_Equals          =>
            return
              Ctx.Has_Metadata (Context, Item.Metadata_Equals_Key)
              and then Ctx.Get_Metadata (Context, Item.Metadata_Equals_Key) = Item.Metadata_Equals_Value;

         when File_Exists                  =>
            return Path_Matches (Item.Path, Expect_Directory => False);

         when Directory_Exists             =>
            return Path_Matches (Item.Path, Expect_Directory => True);

         when Environment_Variable_Present =>
            return Environment_Present (Item.Environment_Presence_Name);

         when Environment_Variable_Equals  =>
            return Environment_Equals (Item.Environment_Equals_Name, Item.Environment_Equals_Value);

         when Custom_Predicate             =>
            return Item.Predicate /= null and then Item.Predicate (Context);
      end case;
   end Is_Satisfied;

   function Evaluate_All (Command_Definition : Cmd.Command; Context : Ctx.Execution_Context) return Evaluation_Result is
      Count : constant Natural := Cmd.Prerequisite_Count (Command_Definition);
   begin
      if Context.Prerequisites.Mode = Bypass_All or else Count = 0 then
         return (Satisfied => True, Failed_Index => 0, Error_Message => Empty_String);
      end if;

      for Index in 1 .. Count loop
         declare
            Item : constant Prerequisite_Definition := Cmd.Get_Prerequisite (Command_Definition, Index);
         begin
            if not Is_Satisfied (Item, Context) then
               return
                 (Satisfied     => False,
                  Failed_Index  => Index,
                  Error_Message => Failure_Message (Command_Definition, Item));
            end if;
         end;
      end loop;

      return (Satisfied => True, Failed_Index => 0, Error_Message => Empty_String);
   end Evaluate_All;

end Aclida.CLI.Prerequisites;
