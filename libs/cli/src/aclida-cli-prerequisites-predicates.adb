-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites.Predicates - Custom predicate prerequisites (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.I18n.Call_Sites;
with String_Types; use String_Types;
with String_Types.Directories;
use type String_Types.Directories.File_Kind;
with Aclida.CLI.Env_Text;
with Aclida.OS_Ingress;
with Aclida.CLI.Ingress;
with Aclida.CLI.Text_Seam;
with Aclida.UTF_8_Storage;

package body Aclida.CLI.Prerequisites.Predicates
  with SPARK_Mode => Off
is

   package Cmd renames Aclida.CLI.Command;
   package Ctx renames Aclida.CLI.Context;
   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Seam renames Aclida.CLI.Text_Seam;

   --  The stored text crosses to the String_Type interface of the context and of the I18n seam.
   function Text (Item : Aclida.UTF_8.UTF_8_String) return String_Type
   is (To_String_Type (Item));

   function Require_Predicate
     (Predicate        : Aclida.CLI.Predicate_Handle.Callbacks.Predicate_Function;
      Predicate_Name   : Aclida.UTF_8.UTF_8_String := "";
      Message          : Aclida.UTF_8.UTF_8_String := "";
      Spark_Compatible : Boolean := False) return Prerequisite_Definition is
   begin
      return
        (Kind             => Custom_Predicate,
         Failure_Message  => Aclida.UTF_8_Storage.To_Stored (Message),
         Predicate        => Aclida.CLI.Predicate_Handle.Callbacks.To_Handle (Predicate),
         First_Text       => Aclida.UTF_8_Storage.To_Stored (Predicate_Name),
         Second_Text      => Aclida.UTF_8_Storage.To_Stored (""),
         Spark_Compatible => Spark_Compatible);
   end Require_Predicate;

   function Require_Unregistered_Predicate
     (Predicate_Name : Aclida.UTF_8.UTF_8_String := ""; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition is
   begin
      return
        (Kind             => Custom_Predicate,
         Failure_Message  => Aclida.UTF_8_Storage.To_Stored (Message),
         Predicate        => Aclida.CLI.Predicate_Handle.No_Handle,
         First_Text       => Aclida.UTF_8_Storage.To_Stored (Predicate_Name),
         Second_Text      => Aclida.UTF_8_Storage.To_Stored (""),
         Spark_Compatible => False);
   end Require_Unregistered_Predicate;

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
   function Environment_Present (Variable_Name : Aclida.UTF_8.UTF_8_String) return Boolean is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Variable_Name, Outcome);
      return Aclida.CLI.Env_Text.Is_Present_Outcome (Outcome);
   end Environment_Present;

   --  An OS failure of the read is read as "absent", so the value is never equal to the expected one
   --  (Aclida.CLI.Env_Text.Equals_Outcome, A-U3w-10).
   function Environment_Equals (Variable_Name, Expected_Value : Aclida.UTF_8.UTF_8_String) return Boolean is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Variable_Name, Outcome);
      return Aclida.CLI.Env_Text.Equals_Outcome (Outcome, Expected_Value, Aclida.CLI.Ingress.Argv_Limit);
   end Environment_Equals;

   function Default_Message (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return String_Type is
      Command_Name : constant String_Type := To_String_Type (Cmd.Get_Name (Command_Definition));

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
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the metadata key '{1}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Metadata_Presence_Key_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the metadata key '")
                         & Text (Metadata_Presence_Key_Of (Item))
                         & To_String_Type ("'"))));

         when Metadata_Key_Equals          =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the metadata '{1}' = '{2}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Metadata_Equals_Key_Of (Item)))),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Metadata_Equals_Value_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the metadata '")
                         & Text (Metadata_Equals_Key_Of (Item))
                         & To_String_Type ("' = '")
                         & Text (Metadata_Equals_Value_Of (Item))
                         & To_String_Type ("'"))));

         when File_Exists                  =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the file '{1}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Path_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the file '")
                         & Text (Path_Of (Item))
                         & To_String_Type ("'"))));

         when Directory_Exists             =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the directory '{1}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Path_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the directory '")
                         & Text (Path_Of (Item))
                         & To_String_Type ("'"))));

         when Environment_Variable_Present =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the environment variable '{1}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Environment_Presence_Name_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the environment variable '")
                         & Text (Environment_Presence_Name_Of (Item))
                         & To_String_Type ("'"))));

         when Environment_Variable_Equals  =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' requires the environment variable '{1}' = '{2}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Environment_Equals_Name_Of (Item)))),
                       I18n_Calls.To_Param
                         (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Environment_Equals_Value_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' requires the environment variable '")
                         & Text (Environment_Equals_Name_Of (Item))
                         & To_String_Type ("' = '")
                         & Text (Environment_Equals_Value_Of (Item))
                         & To_String_Type ("'"))));

         when Custom_Predicate             =>
            return
              String_Types.To_String_Type
                (I18n_Calls.Tr_Template
                   (Msgid   => "the command '{0}' failed the prerequisite '{1}'",
                    Ctxt    => "error",
                    Params  =>
                      [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                       I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Predicate_Name_Of (Item))))],
                    Default =>
                      Aclida.CLI.Text_Seam.Message_Text_Of
                        (To_String_Type ("the command '")
                         & Command_Name
                         & To_String_Type ("' failed the prerequisite '")
                         & Text (Predicate_Name_Of (Item))
                         & To_String_Type ("'"))));
      end case;
   end Default_Message;

   function Failure_Message
     (Command_Definition : Cmd.Command; Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String is
   begin
      if Failure_Message_Of (Item)'Length = 0 then
         return Seam.Message_Text_Of (Default_Message (Command_Definition, Item));
      end if;

      return Failure_Message_Of (Item);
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
            Outcome := (if Ctx.Has_Metadata (Context, Metadata_Presence_Key_Of (Item)) then Passed else Failed);

         when Metadata_Key_Equals          =>
            if Ctx.Has_Metadata (Context, Metadata_Equals_Key_Of (Item))
              and then Ctx.Get_Metadata (Context, Metadata_Equals_Key_Of (Item)) = Metadata_Equals_Value_Of (Item)
            then
               Outcome := Passed;
            end if;

         when File_Exists                  =>
            Outcome := (if Path_Matches (Text (Path_Of (Item)), Expect_Directory => False) then Passed else Failed);

         when Directory_Exists             =>
            Outcome := (if Path_Matches (Text (Path_Of (Item)), Expect_Directory => True) then Passed else Failed);

         when Environment_Variable_Present =>
            Outcome := (if Environment_Present (Environment_Presence_Name_Of (Item)) then Passed else Failed);

         when Environment_Variable_Equals  =>
            Outcome :=
              (if Environment_Equals (Environment_Equals_Name_Of (Item), Environment_Equals_Value_Of (Item))
               then Passed
               else Failed);

         when Custom_Predicate             =>
            if Aclida.CLI.Predicate_Handle.Is_Null (Predicate_Of (Item)) then
               return;
            end if;

            declare
               Raw_Name    : Aclida.CLI.Predicate_Handle.Callbacks.Callback_Text;
               Raw_Message : Aclida.CLI.Predicate_Handle.Callbacks.Callback_Text;
            begin
               Aclida.CLI.Predicate_Handle.Callbacks.Evaluate
                 (Predicate_Of (Item), Context, Status, Raw_Name, Raw_Message);
               Exception_Name := String_Types.To_String_Type (Aclida.CLI.Predicate_Handle.Callbacks.Value (Raw_Name));
               Exception_Message :=
                 String_Types.To_String_Type (Aclida.CLI.Predicate_Handle.Callbacks.Value (Raw_Message));
            end;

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
      Command_Name : constant String_Type := To_String_Type (Cmd.Get_Name (Command_Definition));
   begin
      return
        String_Types.To_String_Type
          (I18n_Calls.Tr_Template
             (Msgid   => "the command '{0}' failed the prerequisite '{1}' with the exception '{2}': {3}",
              Ctxt    => "error",
              Params  =>
                [I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Command_Name)),
                 I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Text (Predicate_Name_Of (Item)))),
                 I18n_Calls.To_Param (Aclida.CLI.Text_Seam.Message_Text_Of (Exception_Name)),
                 I18n_Calls.To_Param
                   (Aclida.CLI.I18n.Call_Sites.Opaque (Aclida.CLI.Text_Seam.Message_Text_Of (Exception_Message)))],
              Default =>
                Aclida.CLI.Text_Seam.Message_Text_Of
                  (To_String_Type ("the command '")
                   & Command_Name
                   & To_String_Type ("' failed the prerequisite '")
                   & Text (Predicate_Name_Of (Item))
                   & To_String_Type ("' with the exception '")
                   & Exception_Name
                   & To_String_Type ("': ")
                   & Exception_Message)));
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
         Evaluation := Satisfied_Evaluation;
         return;
      end if;

      Check (Item, Context, Outcome, Exception_Name, Exception_Message);

      case Outcome is
         when Passed =>
            Evaluation := Satisfied_Evaluation;

         when Failed =>
            Evaluation := Failed_Evaluation (Index, Failure_Message (Command_Definition, Item));

         when Raised =>
            Evaluation :=
              Raised_Evaluation
                (Failed_Index   => Index,
                 Error_Message  =>
                   Seam.Message_Text_Of
                     (Callback_Message (Command_Definition, Item, Exception_Name, Exception_Message)),
                 Exception_Name => Seam.Message_Text_Of (Exception_Name));
      end case;
   end Evaluate_Predicate;

end Aclida.CLI.Prerequisites.Predicates;
