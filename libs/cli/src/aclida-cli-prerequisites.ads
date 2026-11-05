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
--  External Effects: Filesystem and environment reads during evaluation.
--  Thread Safety:    Not thread-safe; intended for single-command execution.
--  SPARK Status:     Compatible surface; host-boundary helpers are trusted.

with Aclida_Cli_Config;
with Ada.Containers;
with Aclida.CLI.Predicate_Handle;
with SPARK.Containers.Formal.Vectors;
with String_Types; use String_Types;

package Aclida.CLI.Prerequisites
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;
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

   --  Custom predicates are passed as Foo'Access (Predicate_Handle.Callbacks.
   --  Predicate_Function); the records below store the opaque Predicate_Handle
   --  value, whose full view is outside the proof (ADR-0042).
   type Prerequisite_Definition (Kind : Prerequisite_Kind := Metadata_Key_Present) is record
      Failure_Message : String_Type := Empty_String;

      case Kind is
         when Metadata_Key_Present =>
            Metadata_Presence_Key : String_Type;

         when Metadata_Key_Equals =>
            Metadata_Equals_Key   : String_Type;
            Metadata_Equals_Value : String_Type;

         when File_Exists | Directory_Exists =>
            Path : String_Type;

         when Environment_Variable_Present =>
            Environment_Presence_Name : String_Type;

         when Environment_Variable_Equals =>
            Environment_Equals_Name  : String_Type;
            Environment_Equals_Value : String_Type;

         when Custom_Predicate =>
            Predicate        : Aclida.CLI.Predicate_Handle.Handle := Aclida.CLI.Predicate_Handle.No_Handle;
            Predicate_Name   : String_Type;
            Spark_Compatible : Boolean := False;
      end case;
   end record;

   --  Full-payload equality (Track 2 A7 N6 / opus:F24): two prerequisites are
   --  equal only when their kind, failure message and every field of the
   --  active variant agree, so the formal vector's "=" (and thus
   --  ``Contains`` / ``Find``) distinguishes two file prerequisites that
   --  carry different paths.
   function Prerequisites_Equal (Left, Right : Prerequisite_Definition) return Boolean
   is (Left.Kind = Right.Kind
       and then Left.Failure_Message = Right.Failure_Message
       and then (case Left.Kind is
                   when Metadata_Key_Present           => Left.Metadata_Presence_Key = Right.Metadata_Presence_Key,

                   when Metadata_Key_Equals            =>
                     Left.Metadata_Equals_Key = Right.Metadata_Equals_Key
                     and then Left.Metadata_Equals_Value = Right.Metadata_Equals_Value,

                   when File_Exists | Directory_Exists => Left.Path = Right.Path,

                   when Environment_Variable_Present   =>
                     Left.Environment_Presence_Name = Right.Environment_Presence_Name,

                   when Environment_Variable_Equals    =>
                     Left.Environment_Equals_Name = Right.Environment_Equals_Name
                     and then Left.Environment_Equals_Value = Right.Environment_Equals_Value,

                   when Custom_Predicate               =>
                     Left.Predicate = Right.Predicate
                     and then Left.Predicate_Name = Right.Predicate_Name
                     and then Left.Spark_Compatible = Right.Spark_Compatible));

   package Prerequisite_Vectors is new
     SPARK.Containers.Formal.Vectors
       (Index_Type   => Positive,
        Element_Type => Prerequisite_Definition,
        "="          => Prerequisites_Equal);

   subtype Prerequisite_Vector is Prerequisite_Vectors.Vector;

   --  Discriminated evaluation outcome (ADR-0030 amendment, Track 2 A7 N1 /
   --  opus:F19): the failure fields exist only when the chain did not succeed,
   --  so a caller can no longer read a stale index or message on success.  The
   --  defaulted discriminant keeps the object mutable.
   --  A failed chain is either a prerequisite that does not hold (Callback_Raised
   --  False) or a custom predicate that raised (Callback_Raised True, with the
   --  exception name). The second is an internal error, not a failed
   --  prerequisite (ADR-0042); callers must report it as one.
   type Evaluation_Result (Satisfied : Boolean := True) is record
      case Satisfied is
         when False =>
            Failed_Index    : Natural;
            Error_Message   : String_Type;
            Callback_Raised : Boolean;
            Exception_Name  : String_Type;

         when True =>
            null;
      end case;
   end record;

   --  The outcome predicate and the failure-only accessors; a caller must not
   --  read a failure field of a satisfied evaluation.
   function Is_Satisfied (Result : Evaluation_Result) return Boolean
   is (Result.Satisfied);

   function Failed_Index_Of (Result : Evaluation_Result) return Natural
   with Pre => not Is_Satisfied (Result);

   function Error_Message_Of (Result : Evaluation_Result) return String_Type
   with Pre => not Is_Satisfied (Result);

   --  True when the failure came from a custom predicate that raised.
   function Is_Callback_Raised (Result : Evaluation_Result) return Boolean
   is (not Result.Satisfied and then Result.Callback_Raised);

   --  The name of the exception a raising predicate propagated.
   function Exception_Name_Of (Result : Evaluation_Result) return String_Type
   with Pre => Is_Callback_Raised (Result);

   function Require_Metadata (Key : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition;

   function Require_Metadata_Value
     (Key : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition;

   function Require_File (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition;

   function Require_Directory
     (Path : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition;

   function Require_Environment
     (Variable_Name : String_Type; Message : String_Type := Empty_String) return Prerequisite_Definition;

   function Require_Environment_Value
     (Variable_Name : String_Type; Expected_Value : String_Type; Message : String_Type := Empty_String)
      return Prerequisite_Definition;
end Aclida.CLI.Prerequisites;
