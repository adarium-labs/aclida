-------------------------------------------------------------------------------
--  Aclida.CLI.Prerequisites - Declarative Command Prerequisites
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Prerequisites
--
--  Purpose: Define declarative prerequisite checks attached to commands and
--  evaluated before handler execution.
--
--  Responsibilities:
--    * Define prerequisite kinds and bounded prerequisite storage.
--    * Provide builder functions for metadata, filesystem, environment, and
--      predicate-based checks.
--    * Evaluate registered prerequisites in order with short-circuit failure
--      semantics.
--
--  Design Notes:
--    This package owns the prerequisite data model and evaluation entry point.
--    Filesystem and environment probing is implemented behind a trusted host
--    boundary in the body.
--
--    The text of a prerequisite and of an evaluation outcome is stored as
--    Aclida.UTF_8_Storage.Stored_String (ADR-0045 A9): both records are private, and
--    the text crosses the interface as Aclida.UTF_8.UTF_8_String through the builders,
--    the field accessors and the outcome accessors. An accessor is defined only for
--    the kinds that carry its field, and its precondition states that kind.
--
--  External Effects: Filesystem and environment reads during evaluation.
--  Thread Safety:    Not thread-safe; intended for single-command execution.
--  SPARK Status:     Compatible surface; host-boundary helpers are trusted.

with Aclida_Cli_Config;
with Aclida.CLI.Predicate_Handle;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;

package Aclida.CLI.Prerequisites
  with SPARK_Mode
is

   use type Aclida.CLI.Predicate_Handle.Handle;

   --  Maximum prerequisites per command — canonical declaration is in
   --  Aclida_Cli_Config so the bound is centralised.
   Max_Prerequisites_Per_Command : constant := Aclida_Cli_Config.Max_Prerequisites_Per_Command;

   type Prerequisite_Kind is
     (Metadata_Key_Present,
      Metadata_Key_Equals,
      File_Exists,
      Directory_Exists,
      Environment_Variable_Present,
      Environment_Variable_Equals,
      Custom_Predicate);

   type Evaluation_Mode is (Evaluate_Normally, Bypass_All);

   --  A prerequisite is built with the Require_* functions below and read with the
   --  accessors that follow. Its Kind is visible; its text is not (ADR-0045 A9).
   --  Custom predicates are passed as Foo'Access (Predicate_Handle.Callbacks.
   --  Predicate_Function); the record stores the opaque Predicate_Handle value,
   --  whose full view is outside the proof (ADR-0042).
   type Prerequisite_Definition (Kind : Prerequisite_Kind := Metadata_Key_Present) is private;

   --  The vector instance is Aclida.CLI.Prerequisites.Vectors: it needs the full view of
   --  Prerequisite_Definition, which is declared in the private part of this package.

   --  The message shown when the prerequisite fails; empty when none was given.
   function Failure_Message_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Post => Failure_Message_Of'Result'First = 1;

   --  The field accessors. Each one reads the field of the kind named in its precondition.
   function Metadata_Presence_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Metadata_Key_Present, Post => Metadata_Presence_Key_Of'Result'First = 1;

   function Metadata_Equals_Key_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Metadata_Key_Equals, Post => Metadata_Equals_Key_Of'Result'First = 1;

   function Metadata_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Metadata_Key_Equals, Post => Metadata_Equals_Value_Of'Result'First = 1;

   function Path_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = File_Exists or else Item.Kind = Directory_Exists, Post => Path_Of'Result'First = 1;

   function Environment_Presence_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Environment_Variable_Present, Post => Environment_Presence_Name_Of'Result'First = 1;

   function Environment_Equals_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Environment_Variable_Equals, Post => Environment_Equals_Name_Of'Result'First = 1;

   function Environment_Equals_Value_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Environment_Variable_Equals, Post => Environment_Equals_Value_Of'Result'First = 1;

   function Predicate_Of (Item : Prerequisite_Definition) return Aclida.CLI.Predicate_Handle.Handle
   with Pre => Item.Kind = Custom_Predicate;

   function Predicate_Name_Of (Item : Prerequisite_Definition) return Aclida.UTF_8.UTF_8_String
   with Pre => Item.Kind = Custom_Predicate, Post => Predicate_Name_Of'Result'First = 1;

   function Spark_Compatible_Of (Item : Prerequisite_Definition) return Boolean
   with Pre => Item.Kind = Custom_Predicate;

   --  Full-payload equality (Track 2 A7 N6 / opus:F24): two prerequisites are equal only when their kind, failure
   --  message and every field of the active variant agree, so the formal vector's "=" (and thus ``Contains`` /
   --  ``Find``) distinguishes two file prerequisites that carry different paths. It is built from the accessors,
   --  which are visible here, so that the proof sees an equivalence (the record components are private).
   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean
   is (Left.Kind = Right.Kind
       and then Failure_Message_Of (Left) = Failure_Message_Of (Right)
       and then (case Left.Kind is
                   when Metadata_Key_Present           =>
                     Metadata_Presence_Key_Of (Left) = Metadata_Presence_Key_Of (Right),

                   when Metadata_Key_Equals            =>
                     Metadata_Equals_Key_Of (Left) = Metadata_Equals_Key_Of (Right)
                     and then Metadata_Equals_Value_Of (Left) = Metadata_Equals_Value_Of (Right),

                   when File_Exists | Directory_Exists => Path_Of (Left) = Path_Of (Right),

                   when Environment_Variable_Present   =>
                     Environment_Presence_Name_Of (Left) = Environment_Presence_Name_Of (Right),

                   when Environment_Variable_Equals    =>
                     Environment_Equals_Name_Of (Left) = Environment_Equals_Name_Of (Right)
                     and then Environment_Equals_Value_Of (Left) = Environment_Equals_Value_Of (Right),

                   when Custom_Predicate               =>
                     Predicate_Of (Left) = Predicate_Of (Right)
                     and then Predicate_Name_Of (Left) = Predicate_Name_Of (Right)
                     and then Spark_Compatible_Of (Left) = Spark_Compatible_Of (Right)));

   --  The predefined equality is replaced by the full-payload one, so every instance over the type uses it.
   overriding
   function "=" (Left, Right : Prerequisite_Definition) return Boolean
   is (Prerequisites_Equal (Left, Right));

   --  Discriminated evaluation outcome (ADR-0030 amendment, Track 2 A7 N1 /
   --  opus:F19): the failure fields exist only when the chain did not succeed,
   --  so a caller can no longer read a stale index or message on success.  The
   --  defaulted discriminant keeps the object mutable.
   --  A failed chain is either a prerequisite that does not hold (Callback_Raised
   --  False) or a custom predicate that raised (Callback_Raised True, with the
   --  exception name). The second is an internal error, not a failed
   --  prerequisite (ADR-0042); callers must report it as one.
   type Evaluation_Result (Satisfied : Boolean := True) is private;

   --  The outcome predicate; the failure-only accessors below must not be used on a satisfied evaluation.
   function Is_Satisfied (Result : Evaluation_Result) return Boolean
   is (Result.Satisfied);

   --  True when the failure came from a custom predicate that raised.
   function Is_Callback_Raised (Result : Evaluation_Result) return Boolean;

   --  The outcome constructors: a satisfied evaluation, a prerequisite that does not hold, and a custom
   --  predicate that raised.
   function Satisfied_Evaluation return Evaluation_Result
   with Post => Is_Satisfied (Satisfied_Evaluation'Result);

   function Failed_Evaluation
     (Failed_Index : Natural; Error_Message : Aclida.UTF_8.UTF_8_String) return Evaluation_Result
   with Post => not Is_Satisfied (Failed_Evaluation'Result) and then not Is_Callback_Raised (Failed_Evaluation'Result);

   function Raised_Evaluation
     (Failed_Index : Natural; Error_Message : Aclida.UTF_8.UTF_8_String; Exception_Name : Aclida.UTF_8.UTF_8_String)
      return Evaluation_Result
   with Post => not Is_Satisfied (Raised_Evaluation'Result) and then Is_Callback_Raised (Raised_Evaluation'Result);

   --  The failure-only accessors; a caller must not read a failure field of a satisfied evaluation.
   function Failed_Index_Of (Result : Evaluation_Result) return Natural
   with Pre => not Is_Satisfied (Result);

   function Error_Message_Of (Result : Evaluation_Result) return Aclida.UTF_8.UTF_8_String
   with Pre => not Is_Satisfied (Result), Post => Error_Message_Of'Result'First = 1;

   --  The name of the exception a raising predicate propagated.
   function Exception_Name_Of (Result : Evaluation_Result) return Aclida.UTF_8.UTF_8_String
   with Pre => Is_Callback_Raised (Result), Post => Exception_Name_Of'Result'First = 1;

   --  The builders: one per Kind. Each one stores a copy of its arguments.
   function Require_Metadata
     (Key : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   with
     Post =>
       Require_Metadata'Result.Kind = Metadata_Key_Present
       and then Metadata_Presence_Key_Of (Require_Metadata'Result) = Key
       and then Failure_Message_Of (Require_Metadata'Result) = Message;

   function Require_Metadata_Value
     (Key            : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   with
     Post =>
       Require_Metadata_Value'Result.Kind = Metadata_Key_Equals
       and then Metadata_Equals_Key_Of (Require_Metadata_Value'Result) = Key
       and then Metadata_Equals_Value_Of (Require_Metadata_Value'Result) = Expected_Value
       and then Failure_Message_Of (Require_Metadata_Value'Result) = Message;

   function Require_File
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   with
     Post =>
       Require_File'Result.Kind = File_Exists
       and then Path_Of (Require_File'Result) = Path
       and then Failure_Message_Of (Require_File'Result) = Message;

   function Require_Directory
     (Path : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   with
     Post =>
       Require_Directory'Result.Kind = Directory_Exists
       and then Path_Of (Require_Directory'Result) = Path
       and then Failure_Message_Of (Require_Directory'Result) = Message;

   function Require_Environment
     (Variable_Name : Aclida.UTF_8.UTF_8_String; Message : Aclida.UTF_8.UTF_8_String := "")
      return Prerequisite_Definition
   with
     Post =>
       Require_Environment'Result.Kind = Environment_Variable_Present
       and then Environment_Presence_Name_Of (Require_Environment'Result) = Variable_Name
       and then Failure_Message_Of (Require_Environment'Result) = Message;

   function Require_Environment_Value
     (Variable_Name  : Aclida.UTF_8.UTF_8_String;
      Expected_Value : Aclida.UTF_8.UTF_8_String;
      Message        : Aclida.UTF_8.UTF_8_String := "") return Prerequisite_Definition
   with
     Post =>
       Require_Environment_Value'Result.Kind = Environment_Variable_Equals
       and then Environment_Equals_Name_Of (Require_Environment_Value'Result) = Variable_Name
       and then Environment_Equals_Value_Of (Require_Environment_Value'Result) = Expected_Value
       and then Failure_Message_Of (Require_Environment_Value'Result) = Message;

private

   type Prerequisite_Definition (Kind : Prerequisite_Kind := Metadata_Key_Present) is record
      Failure_Message : Aclida.UTF_8_Storage.Stored_String;

      case Kind is
         when Metadata_Key_Present =>
            Metadata_Presence_Key : Aclida.UTF_8_Storage.Stored_String;

         when Metadata_Key_Equals =>
            Metadata_Equals_Key   : Aclida.UTF_8_Storage.Stored_String;
            Metadata_Equals_Value : Aclida.UTF_8_Storage.Stored_String;

         when File_Exists | Directory_Exists =>
            Path : Aclida.UTF_8_Storage.Stored_String;

         when Environment_Variable_Present =>
            Environment_Presence_Name : Aclida.UTF_8_Storage.Stored_String;

         when Environment_Variable_Equals =>
            Environment_Equals_Name  : Aclida.UTF_8_Storage.Stored_String;
            Environment_Equals_Value : Aclida.UTF_8_Storage.Stored_String;

         when Custom_Predicate =>
            Predicate        : Aclida.CLI.Predicate_Handle.Handle := Aclida.CLI.Predicate_Handle.No_Handle;
            Predicate_Name   : Aclida.UTF_8_Storage.Stored_String;
            Spark_Compatible : Boolean := False;
      end case;
   end record;

   type Evaluation_Result (Satisfied : Boolean := True) is record
      case Satisfied is
         when False =>
            Failed_Index    : Natural;
            Error_Message   : Aclida.UTF_8_Storage.Stored_String;
            Callback_Raised : Boolean;
            Exception_Name  : Aclida.UTF_8_Storage.Stored_String;

         when True =>
            null;
      end case;
   end record;

end Aclida.CLI.Prerequisites;
