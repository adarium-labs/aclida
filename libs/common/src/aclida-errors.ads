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
--  The primary error type is String_Error, which carries a UTF-8 message
--  (ADR-0045). The message is stored as Aclida.UTF_8_Storage.Stored_String,
--  so its octets are well-formed UTF-8 by the type invariant; Message returns
--  it as Aclida.UTF_8.UTF_8_String. Callers that need a Standard.String at
--  the I/O boundary use the message as it is: it is already UTF-8 octets.

with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;

package Aclida.Errors
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  String_Error - Simple Text-Based Error
   ---------------------------------------------------------------------------

   --  A simple error type containing just an error message.
   --  Use this for basic error reporting where a message is sufficient.
   type String_Error is private;

   --  Returns the error message, with lower bound 1.
   function Message (Error : String_Error) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Message'Result'First = 1;

   --  Creates a String_Error from a UTF-8 message: Message returns that text (A-U5b-50).
   function Make_Error (Message : Aclida.UTF_8.UTF_8_String) return String_Error
   with Global => null, Post => Aclida.Errors.Message (Make_Error'Result) = Message;

   --  Returns the error message (the same text as Message).
   function Get_Message (Error : String_Error) return Aclida.UTF_8.UTF_8_String
   with Global => null, Post => Get_Message'Result'First = 1 and then Get_Message'Result = Message (Error);

   --  Appends context to an existing error (for error chaining).
   --  The resulting message is "<Context>: <previous message>".
   function With_Context (Error : String_Error; Context : Aclida.UTF_8.UTF_8_String) return String_Error
   with Global => null, Pre => Context'First = 1 and then Context'Length <= Natural'Last - 2 - Message (Error)'Length;

private

   type String_Error is record
      Text : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  An expression function of the private part: the proof of Make_Error sees the definition of Message.
   function Message (Error : String_Error) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Error.Text));

end Aclida.Errors;
