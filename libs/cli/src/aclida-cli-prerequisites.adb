-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.IO_Exceptions;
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
   package Cbk renames Aclida.CLI.Predicate_Handle.Callbacks;

   use type Aclida.CLI.Predicate_Handle.Handle;

   --  Full-payload equality (Track 2 A7 N6 / opus:F24).  The kind and the
   --  shared failure message are compared first; then every field of the
   --  active variant.  Two prerequisites of the same kind and message but a
   --  different payload are distinct.
   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean is
   begin
      if Left.Kind /= Right.Kind or else Left.Failure_Message /= Right.Failure_Message then
         return False;
      end if;

      case Left.Kind is
         when Metadata_Key_Present           =>
            return Left.Metadata_Presence_Key = Right.Metadata_Presence_Key;

         when Metadata_Key_Equals            =>
            return
              Left.Metadata_Equals_Key = Right.Metadata_Equals_Key
              and then Left.Metadata_Equals_Value = Right.Metadata_Equals_Value;

         when File_Exists | Directory_Exists =>
            return Left.Path = Right.Path;

         when Environment_Variable_Present   =>
            return Left.Environment_Presence_Name = Right.Environment_Presence_Name;

         when Environment_Variable_Equals    =>
            return
              Left.Environment_Equals_Name = Right.Environment_Equals_Name
              and then Left.Environment_Equals_Value = Right.Environment_Equals_Value;

         when Custom_Predicate               =>
            return
              Left.Predicate = Right.Predicate
              and then Left.Predicate_Name = Right.Predicate_Name
              and then Left.Spark_Compatible = Right.Spark_Compatible;
      end case;
   end Prerequisites_Equal;

   --  Failure-only accessors (Track 2 A7 N1 / opus:F19).  Their preconditions
   --  forbid reading a field the active variant does not carry.
   function Failed_Index_Of (Result : Evaluation_Result) return Natural
   is (Result.Failed_Index);

   function Error_Message_Of (Result : Evaluation_Result) return String_Type
   is (Result.Error_Message);

   function Exception_Name_Of (Result : Evaluation_Result) return String_Type
   is (Result.Exception_Name);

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
     (Predicate        : Aclida.CLI.Predicate_Handle.Callbacks.Predicate_Function;
      Predicate_Name   : String_Type := Empty_String;
      Message          : String_Type := Empty_String;
      Spark_Compatible : Boolean := False) return Prerequisite_Definition is
   begin
      return
        (Kind             => Custom_Predicate,
         Failure_Message  => Message,
         Predicate        => Aclida.CLI.Predicate_Handle.Callbacks.To_Handle (Predicate),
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
      --  The file system refuses the path (malformed name, unreadable
      --  entry): the prerequisite is not met.  Any other exception is a
      --  defect and propagates (ADR-0041).
      when Ada.IO_Exceptions.Name_Error | Ada.IO_Exceptions.Use_Error =>
         return False;
   end Path_Matches;

   function Environment_Present (Variable_Name : String_Type) return Boolean is
   begin
      return String_Types.Environment.Env_Exists (Variable_Name);
   end Environment_Present;

   function Environment_Equals (Variable_Name, Expected_Value : String_Type) return Boolean is
   begin
      return
        String_Types.Environment.Env_Exists (Variable_Name)
        and then String_Types.Environment.Get_Env (Variable_Name) = Expected_Value;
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

   --  Outcome of checking one prerequisite. Raised is kept apart from Failed:
   --  a custom predicate that raises is an internal error, not a prerequisite
   --  that does not hold (ADR-0042).
   type Check_Outcome is (Passed, Failed, Raised);

   --  Check one prerequisite. A record built without Require_Predicate carries
   --  No_Handle: it fails, and no predicate is called (ADR-0042). For a
   --  predicate that raises, Exception_Name and Exception_Message carry the
   --  exception; they are empty otherwise.
   procedure Check
     (Item              : Prerequisite_Definition;
      Context           : Ctx.Execution_Context;
      Outcome           : out Check_Outcome;
      Exception_Name    : out String_Type;
      Exception_Message : out String_Type)
   is
      Status : Cbk.Predicate_Status;
   begin
      Exception_Name := Empty_String;
      Exception_Message := Empty_String;
      Outcome := Failed;

      case Item.Kind is
         when Metadata_Key_Present         =>
            Outcome := (if Ctx.Has_Metadata (Context, Item.Metadata_Presence_Key) then Passed else Failed);

         when Metadata_Key_Equals          =>
            if Ctx.Has_Metadata (Context, Item.Metadata_Equals_Key)
              and then Ctx.Get_Metadata (Context, Item.Metadata_Equals_Key) = Item.Metadata_Equals_Value
            then
               Outcome := Passed;
            end if;

         when File_Exists                  =>
            Outcome := (if Path_Matches (Item.Path, Expect_Directory => False) then Passed else Failed);

         when Directory_Exists             =>
            Outcome := (if Path_Matches (Item.Path, Expect_Directory => True) then Passed else Failed);

         when Environment_Variable_Present =>
            Outcome := (if Environment_Present (Item.Environment_Presence_Name) then Passed else Failed);

         when Environment_Variable_Equals  =>
            Outcome :=
              (if Environment_Equals (Item.Environment_Equals_Name, Item.Environment_Equals_Value)
               then Passed
               else Failed);

         when Custom_Predicate             =>
            if Aclida.CLI.Predicate_Handle.Is_Null (Item.Predicate) then
               return;
            end if;

            Aclida.CLI.Predicate_Handle.Callbacks.Evaluate
              (Item.Predicate, Context, Status, Exception_Name, Exception_Message);

            case Status is
               when Aclida.CLI.Predicate_Handle.Callbacks.Holds     =>
                  Outcome := Passed;

               when Aclida.CLI.Predicate_Handle.Callbacks.Not_Holds =>
                  Outcome := Failed;

               when Aclida.CLI.Predicate_Handle.Callbacks.Raised    =>
                  Outcome := Raised;
            end case;
      end case;
   end Check;

   --  The failure message of a predicate that raised: the command, the
   --  prerequisite, and the exception name and message.
   function Callback_Message
     (Command_Definition : Cmd.Command; Item : Prerequisite_Definition; Exception_Name, Exception_Message : String_Type)
      return String_Type
   is
      Command_Name : constant String_Type := Cmd.Get_Name (Command_Definition);
   begin
      return
        I18n_Calls.Tr_Template
          (Msgid   => "the command '{0}' failed the prerequisite '{1}' with the exception '{2}': {3}",
           Ctxt    => "error",
           Params  => [Command_Name, Item.Predicate_Name, Exception_Name, Exception_Message],
           Default =>
             To_String_Type ("the command '")
             & Command_Name
             & To_String_Type ("' failed the prerequisite '")
             & Item.Predicate_Name
             & To_String_Type ("' with the exception '")
             & Exception_Name
             & To_String_Type ("': ")
             & Exception_Message);
   end Callback_Message;

   function Evaluate_All (Command_Definition : Cmd.Command; Context : Ctx.Execution_Context) return Evaluation_Result is
      Count : constant Natural := Cmd.Prerequisite_Count (Command_Definition);
   begin
      if Context.Prerequisites.Mode = Bypass_All or else Count = 0 then
         return (Satisfied => True);
      end if;

      for Index in 1 .. Count loop
         declare
            Item              : constant Prerequisite_Definition := Cmd.Get_Prerequisite (Command_Definition, Index);
            Outcome           : Check_Outcome;
            Exception_Name    : String_Type;
            Exception_Message : String_Type;
         begin
            Check (Item, Context, Outcome, Exception_Name, Exception_Message);

            case Outcome is
               when Passed =>
                  null;

               when Failed =>
                  return
                    (Satisfied       => False,
                     Failed_Index    => Index,
                     Error_Message   => Failure_Message (Command_Definition, Item),
                     Callback_Raised => False,
                     Exception_Name  => Empty_String);

               when Raised =>
                  return
                    (Satisfied       => False,
                     Failed_Index    => Index,
                     Error_Message   => Callback_Message (Command_Definition, Item, Exception_Name, Exception_Message),
                     Callback_Raised => True,
                     Exception_Name  => Exception_Name);
            end case;
         end;
      end loop;

      return (Satisfied => True);
   end Evaluate_All;

end Aclida.CLI.Prerequisites;
