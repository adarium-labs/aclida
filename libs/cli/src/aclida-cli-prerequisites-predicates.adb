-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Predicates - Custom predicate prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;
with String_Types.Directories;
use type String_Types.Directories.File_Kind;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.CLI.Ingress;

package body Aclida.CLI.Prerequisites.Predicates
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;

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
   --  The anystrings wrappers are total: Exists answers False for a path the file system
   --  refuses (malformed name, unreadable entry), Kind answers Special_File. No exception
   --  reaches this point, so a defect propagates (ADR-0041).
   end Path_Matches;

   --  Q-U3-3 (A3): a set variable is present whatever its length; an oversized value
   --  is never equal to an expected value (the equals predicate is then false).
   --  One read of the variable for each predicate (Q-U3-3, answer A3): a set variable is present
   --  whatever its length; an oversized value is never equal to an expected value.
   --  An OS failure of the read (Windows only) is read as "absent": the predicate has no error channel,
   --  so the variable counts as not set (Aclida.CLI.Env_Text.Is_Present_Outcome, A-U3w-10).
   function Environment_Present (Variable_Name : String_Type) return Boolean is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (String_Types.To_UTF_8 (Variable_Name), Outcome);
      return Aclida.CLI.Env_Text.Is_Present_Outcome (Outcome);
   end Environment_Present;

   --  An OS failure of the read is read as "absent", so the value is never equal to the expected one
   --  (Aclida.CLI.Env_Text.Equals_Outcome, A-U3w-10).
   function Environment_Equals (Variable_Name, Expected_Value : String_Type) return Boolean is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (String_Types.To_UTF_8 (Variable_Name), Outcome);
      return
        Aclida.CLI.Env_Text.Equals_Outcome
          (Outcome, String_Types.To_UTF_8 (Expected_Value), Aclida.CLI.Ingress.Argv_Limit);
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
      Status : Aclida.CLI.Predicate_Handle.Predicate_Status;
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
               when Aclida.CLI.Predicate_Handle.Holds     =>
                  Outcome := Passed;

               when Aclida.CLI.Predicate_Handle.Not_Holds =>
                  Outcome := Failed;

               when Aclida.CLI.Predicate_Handle.Raised    =>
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
           Params  =>
             [Command_Name, Item.Predicate_Name, Exception_Name, Aclida.CLI.I18n.Call_Sites.Opaque (Exception_Message)],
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

   procedure Evaluate_Predicate
     (Command_Definition : Cmd.Command;
      Context            : Ctx.Execution_Context;
      Index              : Positive;
      Evaluation         : out Evaluation_Result)
   is
      Item              : constant Prerequisite_Definition := Cmd.Get_Prerequisite (Command_Definition, Index);
      Outcome           : Check_Outcome;
      Exception_Name    : String_Type;
      Exception_Message : String_Type;
   begin
      if Context.Prerequisites.Mode = Bypass_All then
         Evaluation := (Satisfied => True);
         return;
      end if;

      Check (Item, Context, Outcome, Exception_Name, Exception_Message);

      case Outcome is
         when Passed =>
            Evaluation := (Satisfied => True);

         when Failed =>
            Evaluation :=
              (Satisfied       => False,
               Failed_Index    => Index,
               Error_Message   => Failure_Message (Command_Definition, Item),
               Callback_Raised => False,
               Exception_Name  => Empty_String);

         when Raised =>
            Evaluation :=
              (Satisfied       => False,
               Failed_Index    => Index,
               Error_Message   => Callback_Message (Command_Definition, Item, Exception_Name, Exception_Message),
               Callback_Raised => True,
               Exception_Name  => Exception_Name);
      end case;
   end Evaluate_Predicate;

end Aclida.CLI.Prerequisites.Predicates;
