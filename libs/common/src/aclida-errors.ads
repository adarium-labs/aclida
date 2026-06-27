-------------------------------------------------------------------------------
--  Aclida.Errors - Error Types for Aclida Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Common error types used throughout the Aclida framework.
--
--  @description
--  This package defines error types for use with Aclida.Results. Error types
--  carry rich information about what went wrong, enabling helpful error
--  messages for end users.
--
--  The primary error type is String_Error which wraps a String_Type
--  message for simple textual error reporting.
--
--  Backend portability (ADR-0019):
--    Every public subprogram in this package speaks String_Type, never
--    Standard.String. This guarantees that the error path is identical
--    under every anystrings backend (standard, wide_string,
--    wide_wide_string, vss, uxstring) and that Unicode payloads in
--    error messages round-trip losslessly. Callers that need a
--    Standard.String at the I/O boundary should call As_UTF_8 on the
--    returned String_Type themselves.

with String_Types; use String_Types;

package Aclida.Errors
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  String_Error - Simple String-Based Error
   ---------------------------------------------------------------------------

   --  A simple error type containing just an error message.
   --  Use this for basic error reporting where a message is sufficient.
   type String_Error is record
      Message : String_Type;
   end record;

   --  Creates a String_Error from a String_Type message.
   function Make_Error (Message : String_Type) return String_Error
   with Inline;

   --  Returns the error message.
   function Get_Message (Error : String_Error) return String_Type
   with Inline;

   --  Appends context to an existing error (for error chaining).
   --  The resulting message is "<Context>: <previous message>".
   function With_Context
     (Error : String_Error; Context : String_Type) return String_Error
   with Inline;

end Aclida.Errors;
