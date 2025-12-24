-------------------------------------------------------------------------------
--  Aclida.Errors - Error Types for Aclida Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Common error types used throughout the Aclida framework.
--
--  @description
--  This package defines error types for use with Aclida.Results. Error types
--  carry rich information about what went wrong, enabling helpful error
--  messages for end users.
--
--  The primary error type is String_Error which wraps an Unbounded_String
--  message for simple textual error reporting.

with Aclida.Standard_String_Operations;

package Aclida.Errors with SPARK_Mode is

   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  String_Error - Simple String-Based Error
   ---------------------------------------------------------------------------

   --  A simple error type containing just an error message.
   --  Use this for basic error reporting where a message is sufficient.
   type String_Error is record
      Message : Ops.Unbounded_String;
   end record;

   --  Creates a String_Error from a message
   function Make_Error (Message : String) return String_Error
   with Inline;

   --  Creates a String_Error from an Unbounded_String message
   function Make_Error (Message : Ops.Unbounded_String) return String_Error
   with Inline;

   --  Returns the error message as a String
   function Get_Message (Error : String_Error) return String
   with Inline;

   --  Returns the error message as an Unbounded_String
   function Get_Message_Unbounded (Error : String_Error) return Ops.Unbounded_String
   with Inline;

   --  Appends context to an existing error (for error chaining)
   function With_Context
     (Error   : String_Error;
      Context : String) return String_Error
   with Inline;

end Aclida.Errors;
